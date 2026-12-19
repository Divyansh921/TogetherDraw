import '../generated/protocol.dart';
import 'room_rules.dart';

/// Sliding-window rate limiter for join attempts, keyed by client IP.
///
/// Blocks code brute-forcing: once an IP has made [maxAttempts] join attempts
/// within [window], further attempts are rejected with
/// [RoomErrorCode.rateLimited] until the oldest attempt leaves the window.
class JoinRateLimiter {
  JoinRateLimiter({
    this.maxAttempts = maxJoinAttemptsPerWindow,
    this.window = joinRateLimitWindow,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final int maxAttempts;
  final Duration window;
  final DateTime Function() _clock;

  final Map<String, List<DateTime>> _attemptsByIp = {};

  /// Records one join attempt for [ip], or throws [RoomException] with
  /// [RoomErrorCode.rateLimited] when the limit is already reached.
  void checkAndRecord(String ip) {
    final now = _clock();
    final windowStart = now.subtract(window);
    final attempts = _attemptsByIp.putIfAbsent(ip, () => <DateTime>[]);
    attempts.removeWhere((at) => !at.isAfter(windowStart));

    if (attempts.length >= maxAttempts) {
      final retryAt = attempts.first.add(window);
      final retryAfterSeconds = (retryAt.difference(now).inMilliseconds / 1000)
          .ceil()
          .clamp(1, window.inSeconds)
          .toInt();
      throw RoomException(
        error: RoomErrorCode.rateLimited,
        message:
            'Too many join attempts. Try again in $retryAfterSeconds seconds.',
        retryAfterSeconds: retryAfterSeconds,
      );
    }

    attempts.add(now);
  }

  /// Forgets all recorded attempts.
  void reset() => _attemptsByIp.clear();
}
