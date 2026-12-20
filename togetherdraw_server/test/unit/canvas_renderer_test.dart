import 'dart:convert';
import 'dart:io' show ZLibCodec;
import 'dart:typed_data';

import 'package:serverpod/serverpod.dart' show Uuid;
import 'package:test/test.dart';
import 'package:togetherdraw_server/src/generated/protocol.dart';
import 'package:togetherdraw_server/src/round/canvas_renderer.dart';
import 'package:togetherdraw_server/src/round/player_palette.dart';

const int _white = 0xFFFFFF;
const _pngSignature = [137, 80, 78, 71, 13, 10, 26, 10];

StrokePoint _p(double x, double y) => StrokePoint(x: x, y: y);

CanvasStroke _stroke({
  List<StrokePoint>? points,
  StrokeTool tool = StrokeTool.pen,
  int tintIndex = 0,
  double width = 0.05,
  String strokeId = 's',
}) => CanvasStroke(
  strokeId: strokeId,
  playerId: const Uuid().v4obj(),
  tintIndex: tintIndex,
  tool: tool,
  width: width,
  points: points ?? [_p(0.5, 0.5)],
);

int _rgbOfTint(int tintIndex) => playerTintArgb(tintIndex) & 0xFFFFFF;

void main() {
  group('server final artwork renderer', () {
    test(
      'renders an empty canvas as an opaque white 512x512 PNG within the byte cap',
      () {
        final art = renderFinalArtwork(const []);
        expect(art.width, 512);
        expect(art.height, 512);
        expect(art.png.length, lessThanOrEqualTo(finalArtworkMaxBytes));

        final png = _decoded(art);
        expect(png.width, 512);
        expect(png.height, 512);
        for (final (x, y) in [
          (0, 0),
          (511, 0),
          (0, 511),
          (511, 511),
          (256, 256),
        ]) {
          expect(png.rgbAt(x, y), _white, reason: 'pixel ($x, $y)');
        }
        expect(png.allPixels, everyElement(255));
      },
    );

    test(
      'paints a single-point pen stroke as a round dot in the author\'s tint',
      () {
        final art = renderFinalArtwork([
          _stroke(points: [_p(0.5, 0.5)], tintIndex: 2, width: 0.1),
        ]);
        final png = _decoded(art);
        final tint = _rgbOfTint(2);

        expect(png.rgbAt(256, 256), tint);
        // Radius = 0.1 * 512 / 2 = 25.6 px.
        expect(png.rgbAt(256 + 20, 256), tint);
        expect(png.rgbAt(256 - 20, 256), tint);
        expect(png.rgbAt(256, 256 + 20), tint);
        expect(png.rgbAt(256, 256 - 20), tint);
        // Diagonal stays inside the circle at 20 px on both axes (~28 px away
        // is past the radius plus antialias fringe).
        expect(png.rgbAt(256 + 20, 256 + 20), _white);
        expect(png.rgbAt(256 + 30, 256), _white);
        expect(png.rgbAt(10, 10), _white);
      },
    );

    test(
      'paints strokes in list order with each author\'s tint and eraser over earlier ink in white',
      () {
        final art = renderFinalArtwork([
          _stroke(
            strokeId: 'band',
            tintIndex: 0,
            width: 0.2,
            points: [_p(0, 0.5), _p(1, 0.5)],
          ),
          _stroke(
            strokeId: 'guest',
            tintIndex: 1,
            width: 0.05,
            points: [_p(0.5, 0.5)],
          ),
          _stroke(
            strokeId: 'erase',
            tintIndex: 1,
            tool: StrokeTool.eraser,
            width: 0.04,
            points: [_p(0.8, 0.5)],
          ),
        ]);
        final png = _decoded(art);
        expect(png.rgbAt(256, 256), _rgbOfTint(1));
        expect(png.rgbAt(102, 256), _rgbOfTint(0));
        expect(png.rgbAt(410, 256), _white);
        expect(png.rgbAt(384, 256), _rgbOfTint(0));
        expect(png.rgbAt(256, 100), _white);
      },
    );

    test('a stroke painted after an eraser stroke still shows its ink', () {
      final art = renderFinalArtwork([
        _stroke(
          strokeId: 'erase',
          tool: StrokeTool.eraser,
          width: 0.2,
          points: [_p(0.5, 0.5)],
        ),
        _stroke(strokeId: 'pen', tintIndex: 3, width: 0.05),
      ]);
      final png = _decoded(art);
      expect(png.rgbAt(256, 256), _rgbOfTint(3));
      expect(png.rgbAt(256 + 35, 256), _white);
    });

    test(
      'follows the same quadratic smoothing curve as the Flutter canvas',
      () {
        final art = renderFinalArtwork([
          _stroke(
            tintIndex: 0,
            width: 0.03,
            points: [_p(0.05, 0.1), _p(0.5, 0.9), _p(0.95, 0.1)],
          ),
        ]);
        final png = _decoded(art);
        final tint = _rgbOfTint(0);

        // Point on the quadratic from (0.05,0.1) to the midpoint of
        // (0.5,0.9) and (0.95,0.1), with control point (0.5,0.9), at t=0.5.
        expect(png.rgbAt(227, 307), tint);
        // The straight chord between the endpoints would pass through here.
        expect(png.rgbAt(256, 51), _white);
        // Both endpoints are inked (round caps).
        expect(png.rgbAt(26, 51), tint);
        expect(png.rgbAt(486, 51), tint);
      },
    );

    test('wider strokes cover more pixels than narrower ones', () {
      List<StrokePoint> line() => [_p(0.2, 0.5), _p(0.8, 0.5)];

      int inkPixels(double width) {
        final art = renderFinalArtwork(
          [_stroke(width: width, points: line())],
          maxDimension: 128,
        );
        final png = _decoded(art);
        var count = 0;
        for (var i = 0; i < png.rgb.length; i += 3) {
          if (png.rgb[i] != 255 ||
              png.rgb[i + 1] != 255 ||
              png.rgb[i + 2] != 255) {
            count++;
          }
        }
        return count;
      }

      final narrow = inkPixels(0.016);
      final wide = inkPixels(0.032);
      expect(narrow, greaterThan(0));
      expect(wide, greaterThan(narrow));
    });

    test('honors maxDimension and clamps it to the 512 px server ceiling', () {
      final small = renderFinalArtwork(const [], maxDimension: 64);
      expect(small.width, 64);
      expect(small.height, 64);
      final decodedSmall = _decoded(small);
      expect(decodedSmall.width, 64);
      expect(decodedSmall.height, 64);

      final capped = renderFinalArtwork(const [], maxDimension: 4096);
      expect(capped.width, 512);
      expect(_decoded(capped).width, 512);
    });

    test('scales the image down until the PNG fits a tight byte cap', () {
      final strokes = _noiseStrokes();
      final full = renderFinalArtwork(strokes);
      expect(_decoded(full).width, 512);
      expect(full.png.length, greaterThan(4000));

      final capped = renderFinalArtwork(strokes, maxBytes: 4000);
      expect(capped.width, lessThan(512));
      expect(capped.height, capped.width);
      expect(capped.png.length, lessThanOrEqualTo(4000));
      final decoded = _decoded(capped);
      expect(decoded.width, capped.width);
      expect(decoded.height, capped.height);
      // Some ink survives the downscale.
      expect(
        decoded.rgb.any((byte) => byte != 255),
        isTrue,
      );
    });

    test('is deterministic for the same strokes', () {
      final strokes = _noiseStrokes();
      final first = renderFinalArtwork(strokes);
      final second = renderFinalArtwork(strokes);
      expect(first.width, second.width);
      expect(first.png, second.png);
    });

    test('a zero-dimension request still yields a valid 1x1 white PNG', () {
      final art = renderFinalArtwork(const [], maxDimension: 0, maxBytes: 10);
      expect(art.width, 1);
      expect(art.height, 1);
      final decoded = _decoded(art);
      expect(decoded.rgbAt(0, 0), _white);
    });
  });
}

List<CanvasStroke> _noiseStrokes() {
  var seed = 987654321;
  double nextDouble() {
    seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF;
    return seed / 0x7FFFFFFF;
  }

  return [
    for (var i = 0; i < 60; i++)
      _stroke(
        strokeId: 'n$i',
        tintIndex: i % playerTintCount,
        tool: i % 9 == 0 ? StrokeTool.eraser : StrokeTool.pen,
        width: 0.02,
        points: [
          for (var j = 0; j < 4; j++)
            _p(
              nextDouble().clamp(0.0, 1.0).toDouble(),
              nextDouble().clamp(0.0, 1.0).toDouble(),
            ),
        ],
      ),
  ];
}

// ---------------------------------------------------------------------------
// Test PNG decoder: verifies signature, chunk CRCs, IHDR, inflates IDAT and
// exposes raw RGB pixels. Only supports the 8-bit truecolor non-interlaced
// output produced by the server renderer.
// ---------------------------------------------------------------------------

class _DecodedImage {
  _DecodedImage(this.width, this.height, this.rgb);

  final int width;
  final int height;
  final Uint8List rgb;

  int rgbAt(int x, int y) {
    final index = (y * width + x) * 3;
    return (rgb[index] << 16) | (rgb[index + 1] << 8) | rgb[index + 2];
  }

  Iterable<int> get allPixels => rgb;
}

_DecodedImage _decoded(RenderedArtwork art) => _decodePng(art.png);

_DecodedImage _decodePng(Uint8List bytes) {
  expect(bytes.sublist(0, 8), _pngSignature, reason: 'PNG signature');
  final data = ByteData.sublistView(bytes);
  var offset = 8;
  int? width;
  int? height;
  final idat = BytesBuilder(copy: false);
  var sawEnd = false;
  while (offset < bytes.length) {
    final length = data.getUint32(offset);
    final type = ascii.decode(bytes.sublist(offset + 4, offset + 8));
    final bodyStart = offset + 8;
    final body = bytes.sublist(bodyStart, bodyStart + length);
    final expectedCrc = data.getUint32(bodyStart + length);
    final actualCrc = _crc32(bytes.sublist(offset + 4, offset + 8), body);
    expect(actualCrc, expectedCrc, reason: 'CRC of $type chunk');
    offset = bodyStart + length + 4;

    if (type == 'IHDR') {
      final header = ByteData.sublistView(Uint8List.fromList(body));
      width = header.getUint32(0);
      height = header.getUint32(4);
      expect(header.getUint8(8), 8, reason: 'bit depth');
      expect(header.getUint8(9), 2, reason: 'color type RGB');
      expect(header.getUint8(10), 0);
      expect(header.getUint8(11), 0);
      expect(header.getUint8(12), 0);
      expect(body, hasLength(13));
    } else if (type == 'IDAT') {
      idat.add(body);
    } else if (type == 'IEND') {
      expect(body, isEmpty);
      sawEnd = true;
    } else {
      fail('Unexpected PNG chunk $type');
    }
  }
  expect(sawEnd, isTrue);
  expect(offset, bytes.length);
  expect(width, isNotNull);
  expect(height, isNotNull);

  final w = width!;
  final h = height!;
  final raw = Uint8List.fromList(ZLibCodec().decode(idat.toBytes()));
  final stride = w * 3;
  expect(raw.length, h * (stride + 1));
  final rgb = Uint8List(h * stride);
  for (var y = 0; y < h; y++) {
    final rowStart = y * (stride + 1);
    expect(raw[rowStart], 0, reason: 'filter type of row $y');
    rgb.setRange(y * stride, (y + 1) * stride, raw, rowStart + 1);
  }
  return _DecodedImage(w, h, rgb);
}

final List<int> _crcTable = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

int _crc32(List<int> a, List<int> b) {
  var crc = 0xFFFFFFFF;
  for (final byte in a) {
    crc = _crcTable[(crc ^ byte) & 0xFF] ^ (crc >> 8);
  }
  for (final byte in b) {
    crc = _crcTable[(crc ^ byte) & 0xFF] ^ (crc >> 8);
  }
  return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}
