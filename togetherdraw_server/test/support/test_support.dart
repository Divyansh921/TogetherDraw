import 'dart:math';
import 'dart:typed_data';

import 'package:serverpod/serverpod.dart' show Uuid;
import 'package:test/test.dart';
import 'package:togetherdraw_server/src/generated/protocol.dart';
import 'package:togetherdraw_server/src/rooms/join_rate_limiter.dart';
import 'package:togetherdraw_server/src/rooms/room_rules.dart';
import 'package:togetherdraw_server/src/rooms/room_service.dart';
import 'package:togetherdraw_server/src/round/canvas_renderer.dart';
import 'package:togetherdraw_server/src/round/drawing_scorer.dart';
import 'package:togetherdraw_server/src/round/drawing_scoring_service.dart';
import 'package:togetherdraw_server/src/round/round_scorer.dart';
import 'package:togetherdraw_server/src/round/word_list.dart';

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
  DrawingScorer? drawingScorer,
  DrawingScoringService? drawingScoringService,
  WordList? wordList,
  RoomWordPicker? wordPicker,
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
    drawingScorer: drawingScorer,
    drawingScoringService: drawingScoringService,
    wordList: wordList,
    wordPicker: wordPicker,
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

/// Real, non-blank 48x48 PNG with visible palette ink for scoring tests.
Uint8List sampleDrawingPng({int seed = 0}) {
  final artwork = renderFinalArtwork(
    [
      CanvasStroke(
        strokeId: 'sample-$seed',
        playerId: Uuid().v4obj(),
        tintIndex: seed % 12,
        tool: StrokeTool.pen,
        width: 0.04 + (seed % 3) * 0.01,
        points: [
          StrokePoint(x: 0.15 + (seed % 5) * 0.05, y: 0.2),
          StrokePoint(x: 0.75, y: 0.75 - (seed % 4) * 0.05),
        ],
      ),
    ],
    maxDimension: 48,
  );
  return artwork.png;
}

/// Real, opaque but completely blank (white) PNG for blank-canvas gate tests.
Uint8List blankDrawingPng() =>
    renderFinalArtwork(const [], maxDimension: 48).png;

/// Matches a function or future that throws a [RoomException] with [code].
Matcher throwsRoomError(RoomErrorCode code) => throwsA(isRoomError(code));
