import 'dart:math' as math;
import 'dart:typed_data';

import '../generated/protocol.dart';

import 'drawing_scorer.dart';
import 'png_image.dart';

/// A team score for one finished round.
class TeamScore {
  const TeamScore({required this.score, required this.comment});

  /// Team score from 0 to 100.
  final int score;

  /// One-line comment shown with the final artwork.
  final String comment;
}

/// Scores a finished round's final artwork.
///
/// This is the seam for real (vision AI) scoring later: the server finalizes
/// every round by calling [score] with the round word, the rendered final PNG
/// and the ordered strokes, then broadcasts the returned score and comment
/// with the artwork. Until an AI provider and package are chosen, the default
/// implementation is [HeuristicRoundScorer], a deterministic local stand-in.
abstract interface class RoundScorer {
  Future<TeamScore> score({
    required String word,
    required Uint8List imagePng,
    required int width,
    required int height,
    required List<CanvasStroke> strokes,
  });
}

/// Deterministic local scorer used until a vision AI scorer is wired up.
///
/// It does not understand what was drawn: it rewards ink detail, teamwork
/// (several player tints) and the number of strokes, and never looks at the
/// word beyond quoting it in the comment.
class HeuristicRoundScorer implements RoundScorer {
  const HeuristicRoundScorer();

  @override
  Future<TeamScore> score({
    required String word,
    required Uint8List imagePng,
    required int width,
    required int height,
    required List<CanvasStroke> strokes,
  }) async => scoreStrokes(word: word, strokes: strokes);

  /// Synchronous core, also used as the fallback when a custom scorer fails.
  static TeamScore scoreStrokes({
    required String word,
    required List<CanvasStroke> strokes,
  }) {
    final penStrokes = [
      for (final stroke in strokes)
        if (stroke.tool == StrokeTool.pen && stroke.points.isNotEmpty) stroke,
    ];
    if (penStrokes.isEmpty) {
      return TeamScore(
        score: 5,
        comment: 'A blank canvas for "$word" — bold strategy, team!',
      );
    }

    final distinctTints = {for (final stroke in penStrokes) stroke.tintIndex};
    final points = penStrokes.fold<int>(
      0,
      (sum, stroke) => sum + stroke.points.length,
    );
    final detail = math.min(30, points ~/ 10);
    final teamwork = math.min(20, (distinctTints.length - 1) * 10);
    final boldness = math.min(20, penStrokes.length * 4);
    final score = (25 + detail + teamwork + boldness).clamp(0, 100);

    final comment = switch (score) {
      >= 80 =>
        'Brilliant teamwork on "$word" — bold, colorful and full of detail!',
      >= 55 => 'Nice work on "$word" — a lively team drawing!',
      >= 30 => 'A decent start on "$word" — a few more strokes would help!',
      _ => '"$word" is still a mystery — give it another shot next time!',
    };
    return TeamScore(score: score, comment: comment);
  }
}

/// Scores one player's uploaded drawing in a Mode 2 solo-canvas round.
///
/// Like [RoundScorer], this is the seam for real vision scoring later. The
/// default [HeuristicSoloDrawingScorer] is a deterministic local stand-in.
abstract interface class SoloDrawingScorer {
  Future<int> score({required String word, required Uint8List imagePng});
}

/// Deterministic local scorer for Mode 2 drawings, used until a vision AI
/// scorer is wired up. It never looks at the drawing's content: it only uses
/// the PNG byte size and dimensions as a weak detail proxy.
class HeuristicSoloDrawingScorer implements SoloDrawingScorer {
  const HeuristicSoloDrawingScorer();

  @override
  Future<int> score({
    required String word,
    required Uint8List imagePng,
  }) async => scorePng(imagePng);

  /// Synchronous core, also used as the fallback when a custom scorer fails.
  static int scorePng(Uint8List imagePng) {
    final detail = math.min(40, imagePng.length ~/ 1024 * 5);
    final sizeBonus = pngDimensionBonus(imagePng);
    return (40 + detail + sizeBonus).clamp(0, 100);
  }

  /// Up to 20 extra points when the PNG IHDR reports a reasonably large
  /// square-ish canvas. Malformed headers simply earn no bonus.
  static int pngDimensionBonus(Uint8List bytes) {
    // 8-byte signature + 4 length + 4 type + 13 data bytes minimum.
    if (bytes.length < 33) return 0;
    final data = ByteData.sublistView(bytes);
    final width = data.getUint32(16);
    final height = data.getUint32(20);
    if (width == 0 || height == 0) return 0;
    if (width > 512 || height > 512) return 5;
    if (width == height && width >= 128) return 20;
    if (width == height && width >= 32) return 10;
    return 5;
  }
}

/// Adapts the original Mode 1 [RoundScorer] seam to the drawing-scoring
/// pipeline so older integrations keep working through the same guard,
/// blank gate, caching and neutral fallback.
class LegacyRoundScorerAdapter implements DrawingScorer {
  const LegacyRoundScorerAdapter(this._scorer);

  final RoundScorer _scorer;

  @override
  Future<ScoreResult> score(Uint8List png, String targetWord) async {
    final dimensions = decodePng(png);
    final result = await _scorer.score(
      word: targetWord,
      imagePng: png,
      width: dimensions.width,
      height: dimensions.height,
      strokes: const [],
    );
    final score = result.score.clamp(0, 100);
    final comment = result.comment.trim().isEmpty
        ? 'Team scored $score out of 100 for "$targetWord".'
        : result.comment;
    return ScoreResult(
      score0to100: score,
      comment: comment,
      confidence: 0.5,
    );
  }
}

/// Adapts the original Mode 2 [SoloDrawingScorer] seam to the drawing-scoring
/// pipeline (blank gate, timeout, cache, cap and neutral fallback included).
class LegacySoloDrawingScorerAdapter implements DrawingScorer {
  const LegacySoloDrawingScorerAdapter(this._scorer);

  final SoloDrawingScorer _scorer;

  @override
  Future<ScoreResult> score(Uint8List png, String targetWord) async {
    final value = await _scorer.score(word: targetWord, imagePng: png);
    final score = value.clamp(0, 100);
    return ScoreResult(
      score0to100: score,
      comment: 'Scored $score out of 100 for "$targetWord".',
      confidence: 0.5,
    );
  }
}

/// Normalizes a scorer comment to one non-empty line.
String singleLineComment(
  String comment, {
  required String word,
  required int score,
}) {
  final cleaned = comment.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (cleaned.isNotEmpty) return cleaned;
  return 'Team scored $score out of 100 for "$word".';
}
