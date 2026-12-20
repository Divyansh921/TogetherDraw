/// Scoring formula for pick-and-guess (Mode 3), kept in this one config file.
///
/// A correct guesser earns more points the faster they guess: [maxGuessPoints]
/// at the start of the round, falling linearly to [minGuessPoints] at the
/// deadline. The drawer earns [drawerPointsPerCorrectGuess] for every player
/// who guesses correctly.
class PickAndGuessScoring {
  PickAndGuessScoring._();

  static const int maxGuessPoints = 100;
  static const int minGuessPoints = 20;

  /// Points the drawer earns for each correct guesser.
  static const int drawerPointsPerCorrectGuess = 50;

  /// Points for a correct guess made [elapsedMs] after drawing started in a
  /// round of [roundDurationMs]. Faster (smaller elapsed) is always worth more.
  static int guessPoints({
    required int elapsedMs,
    required int roundDurationMs,
  }) {
    if (roundDurationMs <= 0) return maxGuessPoints;
    final clampedElapsed = elapsedMs.clamp(0, roundDurationMs);
    final remaining = roundDurationMs - clampedElapsed;
    final span = maxGuessPoints - minGuessPoints;
    return minGuessPoints + (span * remaining / roundDurationMs).round();
  }

  /// Total drawer points for [correctGuessers] correct guessers.
  static int drawerPoints(int correctGuessers) {
    if (correctGuessers <= 0) return 0;
    return correctGuessers * drawerPointsPerCorrectGuess;
  }
}
