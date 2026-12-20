import 'dart:typed_data';

/// Fit for a single drawing: an integer score and short feedback.
class ScoreResult {
  const ScoreResult({
    required this.score0to100,
    required this.comment,
    required this.confidence,
  });

  /// Score from 0 to 100. Callers should still clamp defensive values.
  final int score0to100;

  /// Short, one-line feedback shown or stored by the game.
  final String comment;

  /// Scorer confidence from 0.0 to 1.0.
  final double confidence;

  /// Alias used by game-facing adapters.
  int get score => score0to100;
}

/// Scores one PNG drawing against the round's target word.
abstract class DrawingScorer {
  Future<ScoreResult> score(Uint8List png, String targetWord);
}

/// Neutral result used when the scorer cannot judge a drawing (timeout,
/// repeated failure, call cap, invalid image, or an unavailable word).
ScoreResult drawingUnavailableResult(String targetWord) => ScoreResult(
  score0to100: 50,
  comment:
      'The judge couldn\'t judge this one for "$targetWord" - neutral score.',
  confidence: 0.0,
);
