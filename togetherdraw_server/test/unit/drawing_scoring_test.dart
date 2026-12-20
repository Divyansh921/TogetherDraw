import 'dart:async';
import 'dart:convert';
import 'dart:io' show File, ZLibCodec;
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:togetherdraw_server/src/generated/protocol.dart';
import 'package:togetherdraw_server/src/rooms/room_rules.dart';
import 'package:togetherdraw_server/src/round/drawing_scorer.dart';
import 'package:togetherdraw_server/src/round/drawing_scoring_service.dart';
import 'package:togetherdraw_server/src/round/png_image.dart';
import 'package:togetherdraw_server/src/round/quickdraw_classifier.dart';
import 'package:togetherdraw_server/src/round/quickdraw_preprocess.dart';
import 'package:togetherdraw_server/src/round/round_scorer.dart';

import '../support/test_support.dart';

// Generated with Pillow-compatible PNG encoding for each color type and one
// non-zero filter type per fixture (filter None/Sub/Up/Average/Paeth).
const String _grayNone =
    'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAAAAABX3VL4AAAADklEQVR4nGNgaGD47wAABEQBwOpq4d8AAAAASUVORK5CYII=';
const String _rgbSub =
    'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAFklEQVR4nGPkEpGTk5NjPJFiZDHbDwAPoQMYabsIrwAAAABJRU5ErkJggg==';
const String _paletteUp =
    'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAMAAABFaP0WAAAACVBMVEX/AAAA/wAAAP8tSs2KAAAAA3RSTlP/gEAJsSnoAAAADklEQVR4nGNiYGRiZAQAAB8ACDDSMAQAAAAASUVORK5CYII=';
const String _grayAlphaAverage =
    'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAQAAADYv8WvAAAAEklEQVR4nGPm+n+4kVmScSsDABK1AyNjMmbDAAAAAElFTkSuQmCC';
const String _rgbaPaeth =
    'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAYAAABytg0kAAAAG0lEQVR4nGP5//8/AyMj43+W379/K4ho2DQCAFFgCBKrpy1+AAAAAElFTkSuQmCC';

/// Real transparent single-pixel PNG (La color type, alpha zero).
const String _transparentPng =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

Uint8List _decode(String base64) => base64Decode(base64);

Uint8List _encodeRgbPng(int width, int height, Uint8List rgb) {
  final stride = width * 3;
  final raw = Uint8List((stride + 1) * height);
  for (var y = 0; y < height; y++) {
    final rowStart = y * (stride + 1);
    raw[rowStart] = 0;
    raw.setRange(rowStart + 1, rowStart + 1 + stride, rgb, y * stride);
  }
  final compressed = ZLibCodec(level: 6).encode(raw);
  final header = ByteData(13)
    ..setUint32(0, width)
    ..setUint32(4, height)
    ..setUint8(8, 8)
    ..setUint8(9, 2)
    ..setUint8(10, 0)
    ..setUint8(11, 0)
    ..setUint8(12, 0);
  final out = BytesBuilder(copy: false);
  out.add(const [137, 80, 78, 71, 13, 10, 26, 10]);
  _writeChunk(
    out,
    'IHDR',
    header.buffer.asUint8List(header.offsetInBytes, header.lengthInBytes),
  );
  _writeChunk(out, 'IDAT', compressed);
  _writeChunk(out, 'IEND', const []);
  return out.toBytes();
}

Uint8List _testPng(int width, int height, bool Function(int x, int y) isInk) {
  final rgb = Uint8List(width * height * 3)
    ..fillRange(0, width * height * 3, 255);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      if (!isInk(x, y)) continue;
      final index = (y * width + x) * 3;
      rgb[index] = 20;
      rgb[index + 1] = 40;
      rgb[index + 2] = 60;
    }
  }
  return _encodeRgbPng(width, height, rgb);
}

final List<int> _crcTable = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

int _crc32(List<int> first, List<int> second) {
  var crc = 0xFFFFFFFF;
  for (final byte in first) {
    crc = _crcTable[(crc ^ byte) & 0xFF] ^ (crc >> 8);
  }
  for (final byte in second) {
    crc = _crcTable[(crc ^ byte) & 0xFF] ^ (crc >> 8);
  }
  return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}

void _writeChunk(BytesBuilder out, String type, List<int> data) {
  final typeBytes = type.codeUnits;
  final length = ByteData(4)..setUint32(0, data.length);
  out.add(length.buffer.asUint8List());
  out.add(typeBytes);
  out.add(data);
  final crc = ByteData(4)..setUint32(0, _crc32(typeBytes, data));
  out.add(crc.buffer.asUint8List());
}

Uint8List _syntheticModelBytes({
  required List<String> labels,
  required List<int> hiddenSizes,
  required List<double> weights,
}) {
  final header = utf8.encode(
    jsonEncode({
      'version': 1,
      'inputSize': 784,
      'hiddenSizes': hiddenSizes,
      'labels': labels,
    }),
  );
  final out = BytesBuilder(copy: false);
  out.add(const [0x51, 0x44, 0x4D, 0x31]); // QDM1
  final headerLength = ByteData(4)..setUint32(0, header.length, Endian.little);
  out.add(headerLength.buffer.asUint8List());
  out.add(header);
  final weightData = ByteData(weights.length * 4);
  for (var i = 0; i < weights.length; i++) {
    weightData.setFloat32(i * 4, weights[i], Endian.little);
  }
  out.add(weightData.buffer.asUint8List());
  return out.toBytes();
}

/// A 2-label, 2-layer [1, 1] model where pixel 0 drives "banana" over "apple".
QuickDrawModel _bananaModel() {
  final weights = <double>[
    ...List<double>.filled(784, 0.0)..[0] = 1.0, // w1: 784 x 1
    0.0, // b1
    1.0, // w2: 1 x 1
    0.0, // b2
    0.0, 2.0, // w3: 1 x 2 (apple, banana)
    0.0, 0.0, // b3
  ];
  return QuickDrawModel.fromBytes(
    _syntheticModelBytes(
      labels: const ['apple', 'banana'],
      hiddenSizes: const [1, 1],
      weights: weights,
    ),
  );
}

class _LegacyRoundScorer implements RoundScorer {
  _LegacyRoundScorer(this.result);

  final TeamScore result;
  int calls = 0;
  int? lastWidth;
  int? lastHeight;

  @override
  Future<TeamScore> score({
    required String word,
    required Uint8List imagePng,
    required int width,
    required int height,
    required List<CanvasStroke> strokes,
  }) async {
    calls++;
    lastWidth = width;
    lastHeight = height;
    return result;
  }
}

class _LegacySoloScorer implements SoloDrawingScorer {
  _LegacySoloScorer(this.value);

  final int value;
  int calls = 0;

  @override
  Future<int> score({required String word, required Uint8List imagePng}) async {
    calls++;
    return value;
  }
}

class _FakeScorer implements DrawingScorer {
  _FakeScorer(this.responder);

  final Future<ScoreResult> Function(Uint8List png, String targetWord, int call)
  responder;
  int calls = 0;
  final List<({Uint8List png, String targetWord})> callsLog = [];

  @override
  Future<ScoreResult> score(Uint8List png, String targetWord) {
    final call = ++calls;
    callsLog.add((png: Uint8List.fromList(png), targetWord: targetWord));
    return responder(png, targetWord, call);
  }
}

void main() {
  group('PNG decoding and ink detection', () {
    test('decodes grayscale, RGB, palette, gray+alpha and RGBA PNGs', () {
      final gray = decodePng(_decode(_grayNone));
      expect((gray.width, gray.height), (2, 2));
      expect(
        [for (var i = 0; i < 4; i++) gray.redAt(i)],
        [0, 128, 255, 64],
      );
      expect(gray.alphaAt(0), 255);

      final rgb = decodePng(_decode(_rgbSub));
      expect(rgb.rgba, [
        10,
        20,
        30,
        255,
        40,
        50,
        60,
        255,
        200,
        100,
        50,
        255,
        0,
        255,
        128,
        255,
      ]);

      final palette = decodePng(_decode(_paletteUp));
      expect(palette.rgba, [
        255,
        0,
        0,
        255,
        0,
        255,
        0,
        128,
        0,
        255,
        0,
        128,
        0,
        0,
        255,
        64,
      ]);

      final grayAlpha = decodePng(_decode(_grayAlphaAverage));
      expect(grayAlpha.rgba, [
        10,
        10,
        10,
        255,
        200,
        200,
        200,
        0,
        30,
        30,
        30,
        128,
        40,
        40,
        40,
        64,
      ]);

      final rgba = decodePng(_decode(_rgbaPaeth));
      expect(rgba.rgba, [
        255,
        255,
        255,
        0,
        0,
        0,
        0,
        255,
        250,
        250,
        250,
        32,
        20,
        40,
        60,
        128,
      ]);
    });

    test('throws FormatException for malformed or unsupported PNG data', () {
      expect(() => decodePng(Uint8List(0)), throwsFormatException);
      expect(
        () => decodePng(Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8])),
        throwsFormatException,
      );
      final valid = Uint8List.fromList(_decode(_rgbSub));
      expect(() => decodePng(valid.sublist(0, 40)), throwsFormatException);
      final badBitDepth = Uint8List.fromList(valid)..[24] = 16;
      expect(() => decodePng(badBitDepth), throwsFormatException);
      final interlaced = Uint8List.fromList(valid)..[28] = 1;
      expect(() => decodePng(interlaced), throwsFormatException);
      final badColorType = Uint8List.fromList(valid)..[25] = 9;
      expect(() => decodePng(badColorType), throwsFormatException);
      final corruptZlib = Uint8List.fromList(valid);
      corruptZlib[45] ^= 0xFF;
      expect(() => decodePng(corruptZlib), throwsFormatException);
    });

    test('distinguishes visible ink from white and transparent pixels', () {
      final blank = decodePng(blankDrawingPng());
      expect(countVisibleInkPixels(blank), 0);

      final ink = decodePng(sampleDrawingPng(seed: 1));
      expect(countVisibleInkPixels(ink), greaterThan(0));

      final transparent = decodePng(_decode(_transparentPng));
      expect(transparent.width, 1);
      expect(transparent.alphaAt(0), 0);
      expect(countVisibleInkPixels(transparent), 0);

      // Near-white or transparent pixels are not visible ink.
      final rgba = decodePng(_decode(_rgbaPaeth));
      expect(isVisibleInkPixel(rgba, 0), isFalse); // transparent white
      expect(isVisibleInkPixel(rgba, 1), isTrue); // opaque black
      expect(isVisibleInkPixel(rgba, 2), isFalse); // near-white, low alpha
      expect(isVisibleInkPixel(rgba, 3), isTrue); // translucent dark
      expect(countVisibleInkPixels(rgba), 2);
    });
  });

  group('Quick, Draw!-style preprocessing', () {
    test('returns an empty bitmap for blank or transparent PNGs', () {
      for (final png in [blankDrawingPng(), _decode(_transparentPng)]) {
        final prepared = prepareQuickDrawBitmap(png);
        expect(prepared.hasInk, isFalse);
        expect(prepared.inkPixels, 0);
        expect(prepared.pixels, everyElement(0));
      }
    });

    test('crops ink, preserves aspect ratio and centers in 28x28', () {
      // Draw a deliberate wide-bar image (10 px wide, 2 px tall).
      final wideBar = prepareQuickDrawBitmap(
        _testPng(20, 20, (x, y) => x >= 5 && x <= 14 && y >= 9 && y <= 10),
      );
      var top = 28;
      var bottom = -1;
      var left = 28;
      var right = -1;
      for (var y = 0; y < 28; y++) {
        for (var x = 0; x < 28; x++) {
          if (wideBar.pixels[y * 28 + x] == 0) continue;
          if (y < top) top = y;
          if (y > bottom) bottom = y;
          if (x < left) left = x;
          if (x > right) right = x;
        }
      }
      expect(left, lessThanOrEqualTo(1));
      expect(right, greaterThanOrEqualTo(26));
      expect(top, greaterThan(5));
      expect(bottom, lessThan(22));
      expect((bottom - top + 1), lessThan(12));
      expect(wideBar.pixels.reduce((a, b) => a > b ? a : b), greaterThan(200));

      // Tall bar: spans full height, narrow and centered horizontally.
      final tallBar = prepareQuickDrawBitmap(
        _testPng(20, 20, (x, y) => x >= 9 && x <= 10 && y >= 3 && y <= 16),
      );
      var tallTop = 28;
      var tallBottom = -1;
      var tallLeft = 28;
      var tallRight = -1;
      for (var y = 0; y < 28; y++) {
        for (var x = 0; x < 28; x++) {
          if (tallBar.pixels[y * 28 + x] == 0) continue;
          if (y < tallTop) tallTop = y;
          if (y > tallBottom) tallBottom = y;
          if (x < tallLeft) tallLeft = x;
          if (x > tallRight) tallRight = x;
        }
      }
      expect(tallTop, lessThanOrEqualTo(1));
      expect(tallBottom, greaterThanOrEqualTo(26));
      expect(tallLeft, greaterThan(5));
      expect(tallRight, lessThan(22));
    });

    test('downscaling keeps one-pixel strokes visible', () {
      final png = _testPng(
        64,
        64,
        (x, y) => x == 32 && y >= 8 && y <= 55,
      );
      final prepared = prepareQuickDrawBitmap(png);
      expect(prepared.hasInk, isTrue);
      final lit = prepared.pixels.where((p) => p > 0).length;
      expect(lit, greaterThanOrEqualTo(20));
      // A vertical stroke stays vertical, not smeared across the canvas.
      for (var y = 0; y < 28; y++) {
        final rowLit = [
          for (var x = 0; x < 28; x++)
            if (prepared.pixels[y * 28 + x] > 0) x,
        ];
        if (rowLit.isEmpty) continue;
        expect(rowLit.last - rowLit.first, lessThanOrEqualTo(2));
      }
      expect(prepared.inkPixels, 48);
    });

    test('handles generated game artwork from the server renderer', () {
      final prepared = prepareQuickDrawBitmap(sampleDrawingPng(seed: 2));
      expect(prepared.hasInk, isTrue);
      expect(prepared.pixels, hasLength(784));
      expect(prepared.pixels.any((p) => p > 0), isTrue);
      expect(prepared.inkPixels, greaterThan(0));
    });
  });

  group('QuickDrawModel parsing and inference', () {
    test('runs forward inference with softmax probabilities', () {
      final model = _bananaModel();
      expect(model.labels, ['apple', 'banana']);
      expect(model.hiddenSizes, [1, 1]);
      expect(model.indexOfLabel(' APPLE '), 0);
      expect(model.indexOfLabel('banana'), 1);
      expect(model.indexOfLabel('cat'), isNull);

      final bitmap = Uint8List(784)..[0] = 255;
      final prediction = model.predict(bitmap);
      expect(prediction.topLabel, 'banana');
      expect(prediction.topIndex, 1);
      expect(prediction.topProbability, closeTo(0.880797, 0.0001));
      expect(prediction.probabilityOfLabel('apple'), closeTo(0.119203, 0.0001));
      expect(prediction.probabilityOfLabel('missing'), 0);
      expect(prediction.rankOfIndex(1), 0);
      expect(prediction.rankOfIndex(0), 1);
      expect(
        prediction.probabilities[0] + prediction.probabilities[1],
        closeTo(1.0, 0.0001),
      );

      // Minimizing the ReLU pre-activation yields a uniform prediction.
      final blankPrediction = model.predict(Uint8List(784));
      expect(blankPrediction.topIndex, 0);
      expect(blankPrediction.probabilities[0], closeTo(0.5, 0.0001));
      expect(blankPrediction.probabilities[1], closeTo(0.5, 0.0001));
    });

    test('rejects malformed headers and mismatched weight lengths', () {
      expect(
        () => QuickDrawModel.fromBytes(Uint8List.fromList([1, 2, 3, 4])),
        throwsFormatException,
      );
      expect(
        () => QuickDrawModel.fromBytes(
          Uint8List.fromList([0x51, 0x44, 0x4D, 0x31, 0, 0, 0, 0]),
        ),
        throwsFormatException,
      );
      final valid = _syntheticModelBytes(
        labels: const ['apple', 'banana'],
        hiddenSizes: const [1, 1],
        weights: List<double>.filled(784 + 1 + 1 + 1 + 2 + 2, 0),
      );
      expect(
        () => QuickDrawModel.fromBytes(valid.sublist(0, valid.length - 4)),
        throwsFormatException,
      );
      final badInput = utf8.encode(
        jsonEncode({
          'inputSize': 783,
          'hiddenSizes': [1, 1],
          'labels': ['apple', 'banana'],
        }),
      );
      final bytes = BytesBuilder()
        ..add(const [0x51, 0x44, 0x4D, 0x31])
        ..add(
          (ByteData(
            4,
          )..setUint32(0, badInput.length, Endian.little)).buffer.asUint8List(),
        )
        ..add(badInput);
      expect(
        () => QuickDrawModel.fromBytes(bytes.toBytes()),
        throwsFormatException,
      );
      expect(
        () => _bananaModel().predict(Uint8List(783)),
        throwsArgumentError,
      );
    });
  });

  group('scoreQuickDrawPrediction', () {
    QuickDrawPrediction prediction(List<double> values) => QuickDrawPrediction(
      labels: [for (var i = 0; i < values.length; i++) 'label-$i'],
      probabilities: Float32List.fromList(values),
    );

    test('rewards a confident top-1 match with a short safe comment', () {
      final p = prediction([0.9, 0.06, 0.04]);
      final result = scoreQuickDrawPrediction(
        prediction: p,
        labelIndex: 0,
        targetWord: 'apple',
      );
      expect(result.score0to100, 100);
      expect(result.score, 100);
      expect(result.comment, contains('apple'));
      expect(result.comment.length, lessThanOrEqualTo(80));
      expect(result.comment.contains('\n'), isFalse);
      expect(result.confidence, closeTo(0.9, 0.0001));
    });

    test('drops score by rank and relative probability, never below 1', () {
      final p = prediction([0.8, 0.4, 0.1]);
      final second = scoreQuickDrawPrediction(
        prediction: p,
        labelIndex: 1,
        targetWord: 'banana',
      );
      expect(second.score0to100, 70);
      expect(second.comment, contains('banana'));
      expect(second.confidence, closeTo(0.4, 0.0001));

      final many = prediction([
        0.9,
        ...List<double>.filled(29, 0.003),
        0.0001,
        0.00005,
      ]);
      final last = scoreQuickDrawPrediction(
        prediction: many,
        labelIndex: 30,
        targetWord: 'zebra',
      );
      expect(last.score0to100, inInclusiveRange(1, 20));
      expect(last.comment, contains('zebra'));
      expect(last.confidence, closeTo(0.0001, 0.00001));

      final top = scoreQuickDrawPrediction(
        prediction: prediction([0.12, 0.1]),
        labelIndex: 0,
        targetWord: 'apple',
      );
      expect(top.score0to100, inInclusiveRange(80, 90));
    });
  });

  group('QuickDrawDrawingScorer', () {
    test('scores blank drawings 0 without needing a model or word', () async {
      final scorer = QuickDrawDrawingScorer();
      final result = await scorer.score(blankDrawingPng(), 'not-a-word');
      expect(result.score0to100, 0);
      expect(result.score0to100, lessThan(5));
      expect(result.comment, contains('Blank'));
      expect(result.confidence, 1.0);
    });

    test('classifies a real bitmap with an injected model', () async {
      final scorer = QuickDrawDrawingScorer(_bananaModel());
      // A single dark pixel anywhere becomes a strong top-left-ish signal
      // after preprocessing; both classes share the same input, so just assert
      // the prediction is a valid score from the injected model.
      final png = sampleDrawingPng(seed: 5);
      final result = await scorer.score(png, 'banana');
      expect(result.score0to100, inInclusiveRange(1, 100));
      expect(result.comment, contains('banana'));
      expect(result.confidence, inInclusiveRange(0.0, 1.0));
    });

    test(
      'throws for a non-blank drawing whose word has no classifier label',
      () async {
        final scorer = QuickDrawDrawingScorer(_bananaModel());
        expect(
          () => scorer.score(sampleDrawingPng(seed: 6), 'kangaroo'),
          throwsStateError,
        );
      },
    );
  });

  group('bundled model and real Quick, Draw! fixture', () {
    // Validation sample 146 of Quick, Draw! "apple" from the official
    // numpy_bitmap dataset, used only as deterministic test data.
    Map<String, dynamic> fixture() =>
        jsonDecode(
              File('test/fixtures/apple_quickdraw.json').readAsStringSync(),
            )
            as Map<String, dynamic>;

    test('loads the default asset and classifies its validation apple', () {
      final model = QuickDrawModel.defaultInstance;
      expect(model.labels, hasLength(300));
      expect(model.hiddenSizes, [512, 256]);
      expect(model.indexOfLabel('apple'), 0);
      expect(model.indexOfLabel('moon'), 5);

      final data = fixture();
      final bitmap = Uint8List.fromList(
        base64Decode(data['bitmap_base64'] as String),
      );
      expect(bitmap, hasLength(784));
      final prediction = model.predict(bitmap);
      expect(prediction.topLabel, 'apple');
      expect(prediction.topProbability, greaterThan(0.95));
      expect(
        prediction.probabilities.reduce((a, b) => a + b),
        closeTo(1.0, 0.0001),
      );

      // Inference is deterministic across calls.
      final again = model.predict(bitmap);
      expect(again.topLabel, prediction.topLabel);
      expect(again.topProbability, prediction.topProbability);
    });

    test(
      'scores the fixture through the real PNG pipeline and scorer',
      () async {
        final data = fixture();
        final png = Uint8List.fromList(
          base64Decode(data['png_base64'] as String),
        );
        final prepared = prepareQuickDrawBitmap(png);
        expect(prepared.hasInk, isTrue);

        final scorer = QuickDrawDrawingScorer(QuickDrawModel.defaultInstance);
        final service = DrawingScoringService(scorer);
        final result = await service.scoreForRoom(
          roomCode: '100001',
          png: png,
          targetWord: 'apple',
        );
        // A genuine apple sketch should beat a non-matching word.
        final moon = await service.scoreForRoom(
          roomCode: '100001',
          png: png,
          targetWord: 'moon',
        );
        expect(result.score0to100, greaterThanOrEqualTo(75));
        expect(result.score0to100, greaterThan(moon.score0to100));
        expect(result.comment, contains('apple'));
        expect(result.confidence, greaterThan(0.5));

        final blank = await service.scoreForRoom(
          roomCode: '100001',
          png: blankDrawingPng(),
          targetWord: 'apple',
        );
        expect(blank.score0to100, lessThan(5));
      },
    );
  });

  group('DrawingScoringService guard', () {
    test('uses the required 10 second timeout and documented limits', () {
      expect(drawingScoringTimeout, const Duration(seconds: 10));
      expect(maxDrawingScoringCallsPerRoom, greaterThan(0));
      expect(maxDrawingScoringCacheEntriesPerRoom, greaterThan(0));
      expect(maxScoringCommentLength, 80);
    });

    test(
      'gates blank and transparent PNGs to 0 without calling the scorer',
      () async {
        final scorer = _FakeScorer(
          (png, word, call) async => const ScoreResult(
            score0to100: 99,
            comment: 'Should not happen',
            confidence: 1.0,
          ),
        );
        final service = DrawingScoringService(scorer);

        final white = await service.scoreForRoom(
          roomCode: '100001',
          png: blankDrawingPng(),
          targetWord: 'moon',
        );
        expect(white.score0to100, 0);
        expect(white.score0to100, lessThan(5));
        expect(white.comment, contains('Blank'));
        expect(white.comment.length, lessThanOrEqualTo(80));

        final transparent = await service.scoreForRoom(
          roomCode: '100001',
          png: _decode(_transparentPng),
          targetWord: 'moon',
        );
        expect(transparent.score0to100, 0);
        expect(scorer.calls, 0);
      },
    );

    test(
      'falls back to a neutral result with the required phrase for invalid bytes',
      () async {
        final scorer = _FakeScorer(
          (png, word, call) async => const ScoreResult(
            score0to100: 99,
            comment: 'Should not happen',
            confidence: 1.0,
          ),
        );
        final service = DrawingScoringService(scorer);
        final result = await service.scoreForRoom(
          roomCode: '100001',
          png: Uint8List.fromList([1, 2, 3, 4]),
          targetWord: 'moon',
        );
        expect(result.score0to100, 50);
        expect(result.comment, contains("couldn't judge this one"));
        expect(result.confidence, 0.0);
        expect(scorer.calls, 0);
      },
    );

    test(
      'keeps the legacy RoundScorer and SoloDrawingScorer seams behind the guard',
      () async {
        final png = sampleDrawingPng(seed: 1);

        final legacyRound = _LegacyRoundScorer(
          const TeamScore(score: 150, comment: ''),
        );
        final roundService = DrawingScoringService(
          LegacyRoundScorerAdapter(legacyRound),
        );
        final roundResult = await roundService.scoreForRoom(
          roomCode: '100001',
          png: png,
          targetWord: 'moon',
        );
        expect(roundResult.score0to100, 100);
        expect(
          roundResult.comment,
          'Team scored 100 out of 100 for "moon".',
        );
        expect(legacyRound.lastWidth, greaterThan(0));
        expect(legacyRound.lastHeight, greaterThan(0));

        final legacySolo = _LegacySoloScorer(150);
        final soloService = DrawingScoringService(
          LegacySoloDrawingScorerAdapter(legacySolo),
        );
        final soloResult = await soloService.scoreForRoom(
          roomCode: '100002',
          png: png,
          targetWord: 'moon',
        );
        expect(soloResult.score0to100, 100);
        expect(soloResult.comment, 'Scored 100 out of 100 for "moon".');
        expect(soloResult.confidence, 0.5);

        // The blank gate also protects legacy scorers from being called.
        final blank = await soloService.scoreForRoom(
          roomCode: '100002',
          png: blankDrawingPng(),
          targetWord: 'moon',
        );
        expect(blank.score0to100, 0);
        expect(legacyRound.calls, 1);
        expect(legacySolo.calls, 1);
      },
    );

    test('clamps score and confidence and normalizes comments', () async {
      final png = sampleDrawingPng(seed: 1);
      var reply = const ScoreResult(
        score0to100: 150,
        comment: '  Great   job\non   it  ',
        confidence: 2.5,
      );
      final service = DrawingScoringService(
        _FakeScorer((p, w, c) async => reply),
      );

      final high = await service.scoreForRoom(
        roomCode: '100001',
        png: png,
        targetWord: 'moon',
      );
      expect(high.score0to100, 100);
      expect(high.comment, 'Great job on it');
      expect(high.confidence, 1.0);

      reply = const ScoreResult(
        score0to100: -12,
        comment: '   ',
        confidence: double.nan,
      );
      final low = await service.scoreForRoom(
        roomCode: '100002',
        png: png,
        targetWord: 'moon',
      );
      expect(low.score0to100, 0);
      expect(low.comment, 'Scored 0 out of 100 for "moon".');
      expect(low.confidence, 0.0);

      reply = ScoreResult(
        score0to100: 64,
        comment: 'x' * 200,
        confidence: -1,
      );
      final long = await service.scoreForRoom(
        roomCode: '100003',
        png: png,
        targetWord: 'moon',
      );
      expect(long.comment.length, 80);
      expect(long.comment.endsWith('...'), isTrue);
      expect(long.confidence, 0.0);
    });

    test(
      'retries once on failure/slowness, then returns the neutral result',
      () async {
        final png = sampleDrawingPng(seed: 1);

        final flaky = _FakeScorer((p, w, call) async {
          if (call == 1) throw StateError('transient');
          return const ScoreResult(
            score0to100: 42,
            comment: 'Recovered',
            confidence: 0.7,
          );
        });
        final recovered = await DrawingScoringService(
          flaky,
        ).scoreForRoom(roomCode: '100001', png: png, targetWord: 'moon');
        expect(recovered.score0to100, 42);
        expect(recovered.comment, 'Recovered');
        expect(flaky.calls, 2);

        final failing = _FakeScorer((p, w, call) async {
          throw StateError('down');
        });
        final failed = await DrawingScoringService(
          failing,
        ).scoreForRoom(roomCode: '100001', png: png, targetWord: 'moon');
        expect(failed.score0to100, 50);
        expect(failed.comment, contains("couldn't judge this one"));
        expect(failed.confidence, 0.0);
        expect(failing.calls, 2);

        final hanging = _FakeScorer(
          (p, w, call) => Completer<ScoreResult>().future,
        );
        final timedOut = await DrawingScoringService(
          hanging,
          timeout: const Duration(milliseconds: 20),
        ).scoreForRoom(roomCode: '100001', png: png, targetWord: 'moon');
        expect(timedOut.score0to100, 50);
        expect(timedOut.comment, contains("couldn't judge this one"));
        expect(hanging.calls, 2);
      },
    );

    test(
      'caches by room, word and PNG bytes while keeping rooms separate',
      () async {
        final scorer = _FakeScorer(
          (p, w, call) async => ScoreResult(
            score0to100: 30 + call,
            comment: 'call $call for $w',
            confidence: 0.6,
          ),
        );
        final service = DrawingScoringService(scorer);
        final png = sampleDrawingPng(seed: 1);
        final copy = Uint8List.fromList(png);

        final first = await service.scoreForRoom(
          roomCode: '100001',
          png: png,
          targetWord: 'moon',
        );
        final cached = await service.scoreForRoom(
          roomCode: '100001',
          png: copy,
          targetWord: '  MOON ',
        );
        expect(cached.score0to100, first.score0to100);
        expect(scorer.calls, 1);

        final otherWord = await service.scoreForRoom(
          roomCode: '100001',
          png: png,
          targetWord: 'apple',
        );
        expect(otherWord.score0to100, 32);
        expect(scorer.calls, 2);

        final otherRoom = await service.scoreForRoom(
          roomCode: '100002',
          png: png,
          targetWord: 'moon',
        );
        expect(otherRoom.score0to100, 33);
        expect(scorer.calls, 3);

        final otherPng = await service.scoreForRoom(
          roomCode: '100001',
          png: sampleDrawingPng(seed: 2),
          targetWord: 'moon',
        );
        expect(otherPng.score0to100, 34);
        expect(scorer.calls, 4);

        service.forgetRoom('100001');
        await service.scoreForRoom(
          roomCode: '100001',
          png: png,
          targetWord: 'moon',
        );
        expect(scorer.calls, 5);

        service.reset();
        await service.scoreForRoom(
          roomCode: '100002',
          png: png,
          targetWord: 'moon',
        );
        expect(scorer.calls, 6);
      },
    );

    test(
      'caps calls per room, including retries, and bounds the cache',
      () async {
        final png = sampleDrawingPng(seed: 1);
        final scorer = _FakeScorer(
          (p, w, call) async => ScoreResult(
            score0to100: call,
            comment: 'call $call',
            confidence: 0.5,
          ),
        );
        final capped = DrawingScoringService(scorer, maxCallsPerRoom: 2);
        expect(
          (await capped.scoreForRoom(
            roomCode: '100001',
            png: png,
            targetWord: 'a',
          )).score0to100,
          1,
        );
        expect(
          (await capped.scoreForRoom(
            roomCode: '100001',
            png: png,
            targetWord: 'b',
          )).score0to100,
          2,
        );
        final overCap = await capped.scoreForRoom(
          roomCode: '100001',
          png: png,
          targetWord: 'c',
        );
        expect(overCap.score0to100, 50);
        expect(overCap.comment, contains("couldn't judge this one"));
        expect(scorer.calls, 2);

        // Another room gets its own call budget.
        expect(
          (await capped.scoreForRoom(
            roomCode: '100002',
            png: png,
            targetWord: 'a',
          )).score0to100,
          3,
        );
        expect(scorer.calls, 3);

        // Retries consume the call budget: a failing room ends neutral.
        final failing = _FakeScorer(
          (p, w, call) async => throw StateError('x'),
        );
        final retryCap = DrawingScoringService(failing, maxCallsPerRoom: 1);
        final retried = await retryCap.scoreForRoom(
          roomCode: '100003',
          png: png,
          targetWord: 'a',
        );
        expect(retried.score0to100, 50);
        expect(retried.comment, contains("couldn't judge this one"));
        expect(failing.calls, 1);

        final cachedScorer = _FakeScorer(
          (p, w, call) async => ScoreResult(
            score0to100: 10 + call,
            comment: 'call $call',
            confidence: 0.5,
          ),
        );
        final boundedCache = DrawingScoringService(
          cachedScorer,
          maxCacheEntriesPerRoom: 2,
        );
        for (final word in ['a', 'b', 'c']) {
          await boundedCache.scoreForRoom(
            roomCode: '100004',
            png: png,
            targetWord: word,
          );
        }
        expect(cachedScorer.calls, 3);
        // "a" was evicted when "c" entered the two-entry cache.
        final redo = await boundedCache.scoreForRoom(
          roomCode: '100004',
          png: png,
          targetWord: 'a',
        );
        expect(redo.score0to100, 14);
        expect(cachedScorer.calls, 4);
        // "c" is still cached.
        await boundedCache.scoreForRoom(
          roomCode: '100004',
          png: png,
          targetWord: 'c',
        );
        expect(cachedScorer.calls, 4);
      },
    );

    test(
      'deduplicates concurrent identical requests in the same room',
      () async {
        final completer = Completer<ScoreResult>();
        final scorer = _FakeScorer((p, w, call) => completer.future);
        final service = DrawingScoringService(scorer);
        final png = sampleDrawingPng(seed: 1);

        final first = service.scoreForRoom(
          roomCode: '100001',
          png: png,
          targetWord: 'moon',
        );
        final second = service.scoreForRoom(
          roomCode: '100001',
          png: Uint8List.fromList(png),
          targetWord: 'moon',
        );
        await Future<void>.delayed(Duration.zero);
        expect(scorer.calls, 1);

        completer.complete(
          const ScoreResult(
            score0to100: 77,
            comment: 'Concurrent hit',
            confidence: 0.8,
          ),
        );
        final results = await Future.wait([first, second]);
        expect(results.map((r) => r.score0to100), [77, 77]);
        expect(scorer.calls, 1);
      },
    );
  });
}
