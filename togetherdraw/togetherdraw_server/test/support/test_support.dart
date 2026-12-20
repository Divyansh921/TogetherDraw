import 'dart:math';

import 'package:test/test.dart';
import 'package:togetherdraw_server/src/generated/protocol.dart';
import 'package:togetherdraw_server/src/rooms/join_rate_limiter.dart';
import 'package:togetherdraw_server/src/rooms/room_rules.dart';
import 'package:togetherdraw_server/src/rooms/room_service.dart';
import 'package:togetherdraw_server/src/round/round_scorer.dart';

/// Controllable clock for expiry and rate-limit tests.
class FakeClock {
  DateTime current = DateTime.utc(2026, 1, 1, 12);

  DateTime now() => current;

  void advance(Duration duration) {
    current = current.add(duration);
  }
}

/// Random that returns scripted values from [nextInt] and fails loudly when
/// the script runs out.
class ScriptedRandom implements Random {
  ScriptedRandom(List<int> scriptedValues)
    : _values = List<int>.of(scriptedValues);

  final List<int> _values;
  int _index = 0;

  int get remaining => _values.length - _index;

  @override
  int nextInt(int max) {
    if (_index >= _values.length) {
      throw StateError('ScriptedRandom ran out of values.');
    }
    final value = _values[_index++];
    if (value < 0 || value >= max) {
      throw StateError('Scripted value $value is outside 0..${max - 1}.');
    }
    return value;
  }

  @override
  bool nextBool() => throw UnimplementedError();

  @override
  double nextDouble() => throw UnimplementedError();
}

/// Builds a [RoomService] with a non-colliding code sequence by default.
RoomService buildService({
  FakeClock? clock,
  Random? codeRandom,
  Random? wordRandom,
  Random? turnRandom,
  JoinRateLimiter? joinRateLimiter,
  RoomEventPublisher? eventPublisher,
  RoundScorer? scorer,
  SoloDrawingScorer? soloScorer,
  Duration inactivityTimeout = const Duration(minutes: 30),
  Duration sweepInterval = const Duration(minutes: 1),
  Duration timerSyncInterval = const Duration(seconds: 1),
  Duration gracePeriod = roundGracePeriod,
  bool enableTimers = false,
}) {
  return RoomService(
    codeRandom: codeRandom ?? ScriptedRandom(List.generate(200, (i) => i + 1)),
    wordRandom: wordRandom ?? ScriptedRandom(List.generate(200, (i) => i)),
    turnRandom: turnRandom,
    clock: clock?.now,
    joinRateLimiter: joinRateLimiter,
    eventPublisher: eventPublisher ?? (_, _) {},
    scorer: scorer,
    soloScorer: soloScorer,
    inactivityTimeout: inactivityTimeout,
    sweepInterval: sweepInterval,
    timerSyncInterval: timerSyncInterval,
    gracePeriod: gracePeriod,
    enableTimers: enableTimers,
  );
}

/// Records every event published by a [RoomService] in order.
class RecordingPublisher {
  final List<({String code, RoomEvent event})> published = [];

  List<RoomEvent> get events => [for (final entry in published) entry.event];

  void call(String code, RoomEvent event) {
    published.add((code: code, event: event));
  }
}

/// Matches a [RoomException] carrying [code].
Matcher isRoomError(RoomErrorCode code) =>
    isA<RoomException>().having((error) => error.error, 'error', code);

/// Matches a function or future that throws a [RoomException] with [code].
Matcher throwsRoomError(RoomErrorCode code) => throwsA(isRoomError(code));
