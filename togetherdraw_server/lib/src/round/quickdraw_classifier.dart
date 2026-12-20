import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'drawing_scorer.dart';
import 'quickdraw_preprocess.dart';
import 'server_asset.dart';

/// Path of the trained Quick, Draw!-style classifier bundled with the server.
const String quickDrawModelAssetPath = 'assets/quickdraw_model.bin';

/// Classifier probabilities for one 28x28 bitmap.
class QuickDrawPrediction {
  QuickDrawPrediction({required this.labels, required this.probabilities})
    : assert(labels.length == probabilities.length),
      assert(probabilities.isNotEmpty) {
    var best = 0;
    for (var i = 1; i < probabilities.length; i++) {
      if (probabilities[i] > probabilities[best]) best = i;
    }
    topIndex = best;
  }

  final List<String> labels;
  final Float32List probabilities;
  late final int topIndex;

  int get topLabelIndex => topIndex;
  String get topLabel => labels[topIndex];
  double get topProbability => probabilities[topIndex];

  double probabilityOfLabel(String label) {
    final index = indexOfLabel(label);
    if (index == null) return 0;
    return probabilities[index];
  }

  int? indexOfLabel(String label) {
    final normalized = label.trim().toLowerCase();
    for (var i = 0; i < labels.length; i++) {
      if (labels[i].toLowerCase() == normalized) return i;
    }
    return null;
  }

  /// Zero-based descending rank of [index] (ties share the better rank).
  int rankOfIndex(int index) {
    final target = probabilities[index];
    var rank = 0;
    for (final probability in probabilities) {
      if (probability > target) rank++;
    }
    return rank;
  }
}

/// A real one-hidden-layer-per-block MLP trained from the official Quick,
/// Draw! numpy_bitmap dataset and loaded from the server's model asset.
class QuickDrawModel {
  QuickDrawModel._({
    required this.labels,
    required this.hiddenSizes,
    required this._labelIndices,
    required this._w1T,
    required this._b1,
    required this._w2T,
    required this._b2,
    required this._w3T,
    required this._b3,
  });

  factory QuickDrawModel.fromBytes(Uint8List bytes) {
    if (bytes.length < 8 ||
        bytes[0] != 0x51 ||
        bytes[1] != 0x44 ||
        bytes[2] != 0x4D ||
        bytes[3] != 0x31) {
      throw const FormatException('Invalid Quick, Draw! model header.');
    }
    final data = ByteData.sublistView(bytes);
    final headerLength = data.getUint32(4, Endian.little);
    if (headerLength > bytes.length - 8) {
      throw const FormatException('Truncated model header.');
    }
    final Object? decodedHeader;
    try {
      decodedHeader = jsonDecode(
        utf8.decode(bytes.sublist(8, 8 + headerLength)),
      );
    } on FormatException catch (error) {
      throw FormatException('Invalid model JSON: ${error.message}');
    }
    if (decodedHeader is! Map<String, dynamic>) {
      throw const FormatException('Model header must be a JSON object.');
    }
    final rawLabels = decodedHeader['labels'];
    final rawHidden = decodedHeader['hiddenSizes'];
    final inputSize = decodedHeader['inputSize'];
    if (rawLabels is! List ||
        rawHidden is! List ||
        inputSize != 784 ||
        rawLabels.isEmpty ||
        rawHidden.length != 2) {
      throw const FormatException('Unsupported model header.');
    }
    final labels = <String>[
      for (final label in rawLabels)
        if (label is String)
          label
        else
          throw const FormatException('Model labels must be strings.'),
    ];
    final hiddenSizes = <int>[
      for (final value in rawHidden)
        if (value is num)
          value.toInt()
        else
          throw const FormatException('Hidden sizes must be numbers.'),
    ];
    if (hiddenSizes.any((size) => size <= 0)) {
      throw const FormatException('Hidden sizes must be positive.');
    }
    final outputSize = labels.length;
    final h1 = hiddenSizes[0];
    final h2 = hiddenSizes[1];
    final weightCount =
        784 * h1 + h1 + h1 * h2 + h2 + h2 * outputSize + outputSize;
    final weightsStart = 8 + headerLength;
    final weightBytes = weightCount * 4;
    if (bytes.length - weightsStart != weightBytes) {
      throw const FormatException('Unexpected model weight size.');
    }
    final weightData = ByteData.sublistView(bytes, weightsStart);
    final weights = Float32List(weightCount);
    for (var i = 0; i < weightCount; i++) {
      weights[i] = weightData.getFloat32(i * 4, Endian.little);
    }

    var offset = 0;
    final w1 = weights.sublist(offset, offset + 784 * h1);
    offset += 784 * h1;
    final b1 = weights.sublist(offset, offset + h1);
    offset += h1;
    final w2 = weights.sublist(offset, offset + h1 * h2);
    offset += h1 * h2;
    final b2 = weights.sublist(offset, offset + h2);
    offset += h2;
    final w3 = weights.sublist(offset, offset + h2 * outputSize);
    offset += h2 * outputSize;
    final b3 = weights.sublist(offset, offset + outputSize);

    final labelIndices = <String, int>{
      for (var i = 0; i < labels.length; i++) labels[i].toLowerCase(): i,
    };
    return QuickDrawModel._(
      labels: List<String>.unmodifiable(labels),
      hiddenSizes: List<int>.unmodifiable(hiddenSizes),
      labelIndices: labelIndices,
      w1T: _transpose(w1, 784, h1),
      b1: b1,
      w2T: _transpose(w2, h1, h2),
      b2: b2,
      w3T: _transpose(w3, h2, outputSize),
      b3: b3,
    );
  }

  static QuickDrawModel? _defaultModel;

  /// Lazily loads the bundled model from `assets/quickdraw_model.bin`.
  static QuickDrawModel get defaultInstance =>
      _defaultModel ??= QuickDrawModel.fromBytes(
        loadServerAssetBytes(quickDrawModelAssetPath),
      );

  final List<String> labels;
  final List<int> hiddenSizes;
  final Map<String, int> _labelIndices;
  final Float32List _w1T;
  final Float32List _b1;
  final Float32List _w2T;
  final Float32List _b2;
  final Float32List _w3T;
  final Float32List _b3;

  int? indexOfLabel(String label) => _labelIndices[label.trim().toLowerCase()];

  /// Runs forward inference on a 28x28 white-on-black bitmap.
  QuickDrawPrediction predict(Uint8List bitmap) {
    if (bitmap.length != 784) {
      throw ArgumentError.value(bitmap.length, 'bitmap.length', 'Expected 784');
    }
    final h1Size = hiddenSizes[0];
    final h2Size = hiddenSizes[1];
    final outputSize = labels.length;

    final input = Float32List(784);
    for (var i = 0; i < 784; i++) {
      input[i] = bitmap[i] * (1.0 / 255.0);
    }

    final a1 = Float32List(h1Size);
    for (var j = 0; j < h1Size; j++) {
      final weightOffset = j * 784;
      var sum = _b1[j].toDouble();
      for (var i = 0; i < 784; i++) {
        sum += _w1T[weightOffset + i] * input[i];
      }
      if (sum > 0) a1[j] = sum;
    }

    final a2 = Float32List(h2Size);
    for (var j = 0; j < h2Size; j++) {
      final weightOffset = j * h1Size;
      var sum = _b2[j].toDouble();
      for (var i = 0; i < h1Size; i++) {
        sum += _w2T[weightOffset + i] * a1[i];
      }
      if (sum > 0) a2[j] = sum;
    }

    final logits = Float64List(outputSize);
    var maxLogit = double.negativeInfinity;
    for (var j = 0; j < outputSize; j++) {
      final weightOffset = j * h2Size;
      var sum = _b3[j].toDouble();
      for (var i = 0; i < h2Size; i++) {
        sum += _w3T[weightOffset + i] * a2[i];
      }
      logits[j] = sum;
      if (sum > maxLogit) maxLogit = sum;
    }

    final probabilities = Float32List(outputSize);
    var denominator = 0.0;
    for (var j = 0; j < outputSize; j++) {
      final value = math.exp(logits[j] - maxLogit);
      probabilities[j] = value;
      denominator += value;
    }
    for (var j = 0; j < outputSize; j++) {
      probabilities[j] = (probabilities[j] / denominator).toDouble();
    }
    return QuickDrawPrediction(
      labels: labels,
      probabilities: probabilities,
    );
  }

  static Float32List _transpose(Float32List source, int rows, int cols) {
    final out = Float32List(rows * cols);
    for (var r = 0; r < rows; r++) {
      final sourceOffset = r * cols;
      for (var c = 0; c < cols; c++) {
        out[c * rows + r] = source[sourceOffset + c];
      }
    }
    return out;
  }
}

/// On-device Quick, Draw!-style [DrawingScorer].
///
/// The model runs locally in Dart; drawings never leave the server and no
/// external API key is needed. Blank handling is also enforced by
/// `DrawingScoringService`, which guards every game scoring call.
class QuickDrawDrawingScorer implements DrawingScorer {
  QuickDrawDrawingScorer([this._model]);

  final QuickDrawModel? _model;

  QuickDrawModel get _classifier => _model ?? QuickDrawModel.defaultInstance;

  @override
  Future<ScoreResult> score(Uint8List png, String targetWord) async {
    final prepared = prepareQuickDrawBitmap(png);
    if (!prepared.hasInk) {
      return ScoreResult(
        score0to100: 0,
        comment: 'Blank canvas for "$targetWord" - nothing to judge yet.',
        confidence: 1.0,
      );
    }
    final model = _classifier;
    final labelIndex = model.indexOfLabel(targetWord);
    if (labelIndex == null) {
      throw StateError('No classifier label for "$targetWord".');
    }
    final prediction = model.predict(prepared.pixels);
    return scoreQuickDrawPrediction(
      prediction: prediction,
      labelIndex: labelIndex,
      targetWord: targetWord,
    );
  }
}

/// Converts classifier probabilities for [labelIndex] into a 0..100 score.
///
/// The target label's rank and probability relative to the model's top guess
/// drive the score, with low-confidence runs discounted. Non-blank drawings
/// always receive at least 1 point; blank drawings are handled earlier. The
/// result is deterministic and never depends on an LLM prompt.
ScoreResult scoreQuickDrawPrediction({
  required QuickDrawPrediction prediction,
  required int labelIndex,
  required String targetWord,
}) {
  final probability = prediction.probabilities[labelIndex];
  final topProbability = prediction.topProbability;
  final relative = topProbability > 0
      ? (probability / topProbability).clamp(0.0, 1.0).toDouble()
      : 0.0;
  final rank = prediction.rankOfIndex(labelIndex);

  final double rankWeight;
  if (rank == 0) {
    rankWeight = 1.0;
  } else if (rank == 1) {
    rankWeight = 0.85;
  } else if (rank == 2) {
    rankWeight = 0.75;
  } else if (rank <= 5) {
    rankWeight = 0.62;
  } else if (rank <= 10) {
    rankWeight = 0.48;
  } else if (rank <= 20) {
    rankWeight = 0.34;
  } else if (rank <= 50) {
    rankWeight = 0.22;
  } else {
    rankWeight = 0.12;
  }
  final rankFactor = 0.65 + 0.35 * relative;
  final confidenceFactor = 0.75 + 0.25 * math.min(1.0, topProbability * 3.0);
  final score = (rankWeight * rankFactor * confidenceFactor * 100)
      .round()
      .clamp(1, 100);

  return ScoreResult(
    score0to100: score,
    comment: _commentFor(score, targetWord),
    confidence: probability.clamp(0.0, 1.0).toDouble(),
  );
}

String _commentFor(int score, String word) {
  if (score >= 90) return 'Spot on! That really looks like "$word".';
  if (score >= 75) return 'Great drawing of "$word" - easy to recognize!';
  if (score >= 55) return 'Nice try on "$word" - the idea comes through.';
  if (score >= 35) {
    return 'Getting there on "$word" - clearer shapes would help.';
  }
  return 'The judge had a hard time finding "$word" here.';
}
