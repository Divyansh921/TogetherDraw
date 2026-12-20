import 'package:test/test.dart';
import 'package:togetherdraw_server/src/generated/protocol.dart';
import 'package:togetherdraw_server/src/rooms/join_rate_limiter.dart';

import '../support/test_support.dart';

void main() {
  group('JoinRateLimiter', () {
    late FakeClock clock;
    late JoinRateLimiter limiter;

    setUp(() {
      clock = FakeClock();
      limiter = JoinRateLimiter(
        maxAttempts: 3,
        window: const Duration(seconds: 60),
        clock: clock.now,
      );
    });

    test('allows attempts up to the limit', () {
      limiter.checkAndRecord('1.2.3.4');
      limiter.checkAndRecord('1.2.3.4');
      limiter.checkAndRecord('1.2.3.4');
    });

    test('rejects the attempt after the limit with retryAfterSeconds', () {
      limiter.checkAndRecord('1.2.3.4'); // t = 0
      clock.advance(const Duration(seconds: 10));
      limiter.checkAndRecord('1.2.3.4'); // t = 10
      clock.advance(const Duration(seconds: 10));
      limiter.checkAndRecord('1.2.3.4'); // t = 20
      clock.advance(const Duration(seconds: 10));

      expect(
        () => limiter.checkAndRecord('1.2.3.4'), // t = 30
        throwsA(
          isA<RoomException>()
              .having((e) => e.error, 'error', RoomErrorCode.rateLimited)
              .having((e) => e.retryAfterSeconds, 'retryAfterSeconds', 30),
        ),
      );
    });

    test('does not let a rejected attempt record a new attempt', () {
      limiter.checkAndRecord('1.2.3.4'); // t = 0
      limiter.checkAndRecord('1.2.3.4'); // t = 0
      limiter.checkAndRecord('1.2.3.4'); // t = 0
      expect(
        () => limiter.checkAndRecord('1.2.3.4'),
        throwsRoomError(RoomErrorCode.rateLimited),
      ); // t = 0

      clock.advance(const Duration(seconds: 60));
      limiter.checkAndRecord('1.2.3.4'); // allowed again at t = 60
    });

    test('limits each IP independently', () {
      limiter.checkAndRecord('1.2.3.4');
      limiter.checkAndRecord('1.2.3.4');
      limiter.checkAndRecord('1.2.3.4');
      expect(
        () => limiter.checkAndRecord('1.2.3.4'),
        throwsRoomError(RoomErrorCode.rateLimited),
      );

      limiter.checkAndRecord('5.6.7.8');
      limiter.checkAndRecord('5.6.7.8');
      limiter.checkAndRecord('5.6.7.8');
      expect(
        () => limiter.checkAndRecord('5.6.7.8'),
        throwsRoomError(RoomErrorCode.rateLimited),
      );
    });

    test('uses a sliding window', () {
      limiter.checkAndRecord('1.2.3.4'); // t = 0
      clock.advance(const Duration(seconds: 50));
      limiter.checkAndRecord('1.2.3.4'); // t = 50
      clock.advance(const Duration(seconds: 9));
      limiter.checkAndRecord('1.2.3.4'); // t = 59
      clock.advance(const Duration(seconds: 0));

      // At t = 59 the attempts at 0, 50, 59 are all within 60 s.
      expect(
        () => limiter.checkAndRecord('1.2.3.4'),
        throwsA(
          isA<RoomException>()
              .having((e) => e.error, 'error', RoomErrorCode.rateLimited)
              .having((e) => e.retryAfterSeconds, 'retryAfterSeconds', 1),
        ),
      );

      // At t = 60 the attempt at t = 0 leaves the window, so one slot frees up.
      clock.advance(const Duration(seconds: 1));
      limiter.checkAndRecord('1.2.3.4');
      expect(
        () => limiter.checkAndRecord('1.2.3.4'),
        throwsRoomError(RoomErrorCode.rateLimited),
      );
    });

    test('reset forgets all attempts', () {
      for (var i = 0; i < 3; i++) {
        limiter.checkAndRecord('1.2.3.4');
      }
      expect(
        () => limiter.checkAndRecord('1.2.3.4'),
        throwsRoomError(RoomErrorCode.rateLimited),
      );

      limiter.reset();
      limiter.checkAndRecord('1.2.3.4');
    });

    test('defaults match the documented policy', () {
      final defaults = JoinRateLimiter(clock: clock.now);
      expect(defaults.maxAttempts, 20);
      expect(defaults.window, const Duration(seconds: 60));
    });
  });
}
