// ignore_for_file: implementation_imports
import 'dart:async';
import 'dart:typed_data';

import 'package:serverpod/serverpod.dart' show MessageScope, Serverpod;
import 'package:test/test.dart';
import 'package:togetherdraw_server/src/generated/protocol.dart';
import 'package:togetherdraw_server/src/rooms/room_rules.dart';
import 'package:togetherdraw_server/src/rooms/room_service.dart';
import 'package:togetherdraw_server/src/round/round_scorer.dart';
import 'package:togetherdraw_server/src/round/word_list.dart';

import '../support/test_support.dart';
import 'test_tools/serverpod_test_tools.dart';

StrokePoint _p(double x, double y) => StrokePoint(x: x, y: y);

StrokeBatchInput _batch({
  required String strokeId,
  required List<StrokePoint> points,
  StrokeTool tool = StrokeTool.pen,
  double width = 0.016,
  bool isFirst = true,
  bool isFinal = true,
}) => StrokeBatchInput(
  strokeId: strokeId,
  tool: tool,
  width: width,
  points: points,
  isFirst: isFirst,
  isFinal: isFinal,
);

class _FixedScorer implements RoundScorer {
  const _FixedScorer();

  @override
  Future<TeamScore> score({
    required String word,
    required Uint8List imagePng,
    required int width,
    required int height,
    required List<CanvasStroke> strokes,
  }) async => const TeamScore(score: 91, comment: 'Lovely moon\nfor the team');
}

void main() {
  withServerpod('Given the Mode 1 shared-canvas endpoints', (
    sessionBuilder,
    endpoints,
  ) {
    setUp(RoomService.instance.reset);
    tearDown(RoomService.instance.reset);

    Future<RoomSession> createRoom({
      String nickname = 'Host',
      int durationSeconds = 60,
    }) => endpoints.room.createRoom(
      sessionBuilder,
      nickname,
      GameMode.sharedCanvas,
      durationSeconds,
    );

    Future<RoomSession> joinRoom(
      String code, {
      String nickname = 'Guest',
      String? playerToken,
    }) => endpoints.room.joinRoom(
      sessionBuilder,
      code,
      nickname,
      playerToken: playerToken,
    );

    Future<void> startGame(String code, String token) async {
      await endpoints.room.startGame(sessionBuilder, code, token);
    }

    Future<void> submit(
      String code,
      String token,
      StrokeBatchInput batch,
    ) => endpoints.room.submitStrokeBatch(sessionBuilder, code, token, batch);

    test(
      'watchers receive the same ordered stroke batches, undo and clear events with server-assigned author and tint',
      () async {
        final host = await createRoom();
        final guest = await joinRoom(host.room.code, nickname: 'Guest');
        final code = host.room.code;
        final hostWatcher = _TestWatcher(
          endpoints.room.watchRoom(sessionBuilder, code, host.playerToken),
        );
        final guestWatcher = _TestWatcher(
          endpoints.room.watchRoom(sessionBuilder, code, guest.playerToken),
        );
        addTearDown(hostWatcher.cancel);
        addTearDown(guestWatcher.cancel);
        await hostWatcher.waitForCount(1);
        await guestWatcher.waitForCount(1);
        final first = hostWatcher.events.single as RoomSnapshot;
        expect(first.word, isNull);
        expect(first.strokes, isEmpty);
        expect(first.result, isNull);
        expect(first.room.players.map((p) => p.tintIndex), [0, 1]);

        await startGame(code, host.playerToken);
        await hostWatcher.waitForCount(2);
        await guestWatcher.waitForCount(2);
        final hostStart = hostWatcher.events[1] as GameStarted;
        final guestStart = guestWatcher.events[1] as GameStarted;
        expect(roundWords.contains(hostStart.word), isTrue);
        expect(hostStart.word, guestStart.word);
        expect(hostStart.endsAtServerTimeMs, guestStart.endsAtServerTimeMs);
        expect(hostStart.seq, 2);

        await submit(
          code,
          guest.playerToken,
          _batch(
            strokeId: 'g1',
            points: [_p(0.1, 0.2), _p(0.2, 0.3)],
            isFinal: false,
          ),
        );
        await hostWatcher.waitForCount(3);
        await guestWatcher.waitForCount(3);
        final guestBatch = hostWatcher.events[2] as StrokeBatchApplied;
        expect(guestBatch.seq, 3);
        expect(guestBatch.strokeId, 'stroke-1');
        expect(guestBatch.playerId, guest.playerId);
        expect(guestBatch.tintIndex, 1);
        expect(guestBatch.isFirst, isTrue);
        expect(guestBatch.isFinal, isFalse);
        expect(guestBatch.points, hasLength(2));
        expect(guestWatcher.events[2].seq, 3);

        await submit(
          code,
          host.playerToken,
          _batch(
            strokeId: 'h1',
            points: [_p(0.7, 0.7)],
            tool: StrokeTool.eraser,
            width: 0.032,
          ),
        );
        await hostWatcher.waitForCount(4);
        await guestWatcher.waitForCount(4);
        final hostBatch = guestWatcher.events[3] as StrokeBatchApplied;
        expect(hostBatch.seq, 4);
        expect(hostBatch.strokeId, 'stroke-2');
        expect(hostBatch.playerId, host.playerId);
        expect(hostBatch.tintIndex, 0);
        expect(hostBatch.tool, StrokeTool.eraser);
        expect(hostBatch.width, 0.032);
        expect(hostBatch.isFinal, isTrue);

        await submit(
          code,
          guest.playerToken,
          _batch(
            strokeId: 'g1',
            points: [_p(0.3, 0.4)],
            isFirst: false,
            isFinal: true,
          ),
        );
        await hostWatcher.waitForCount(5);
        await guestWatcher.waitForCount(5);
        final guestFinal = hostWatcher.events[4] as StrokeBatchApplied;
        expect(guestFinal.strokeId, 'stroke-1');
        expect(guestFinal.isFirst, isFalse);
        expect(guestFinal.isFinal, isTrue);
        expect(guestFinal.points, hasLength(1));

        final undoneId = await endpoints.room.undoStroke(
          sessionBuilder,
          code,
          guest.playerToken,
        );
        expect(undoneId, 'stroke-1');
        await hostWatcher.waitForCount(6);
        await guestWatcher.waitForCount(6);
        final undone = guestWatcher.events[5] as StrokeUndone;
        expect(undone.seq, 6);
        expect(undone.strokeId, 'stroke-1');
        expect(undone.playerId, guest.playerId);

        await expectLater(
          endpoints.room.clearCanvas(sessionBuilder, code, guest.playerToken),
          throwsRoomError(RoomErrorCode.notHost),
        );
        await endpoints.room.clearCanvas(
          sessionBuilder,
          code,
          host.playerToken,
        );
        await hostWatcher.waitForCount(7);
        await guestWatcher.waitForCount(7);
        final cleared = hostWatcher.events[6] as CanvasCleared;
        expect(cleared.seq, 7);
        expect(cleared.playerId, host.playerId);
        expect(guestWatcher.events[6].seq, 7);

        // Both watchers saw the exact same event types and seq order.
        expect(
          hostWatcher.events.map((e) => (e.runtimeType, e.seq)).toList(),
          guestWatcher.events.map((e) => (e.runtimeType, e.seq)).toList(),
        );
        expect(hostWatcher.errors, isEmpty);
        expect(guestWatcher.errors, isEmpty);

        await endpoints.room.endRoom(sessionBuilder, code, host.playerToken);
        await hostWatcher.waitForDone();
        await guestWatcher.waitForDone();
      },
    );

    test(
      'a player rejoining mid-round gets a snapshot with the word and strokes so far, and new joins are rejected',
      () async {
        final host = await createRoom();
        final guest = await joinRoom(host.room.code, nickname: 'Guest');
        final code = host.room.code;
        await startGame(code, host.playerToken);
        await submit(
          code,
          host.playerToken,
          _batch(
            strokeId: 'h',
            points: [_p(0.1, 0.1), _p(0.2, 0.2)],
            isFinal: false,
          ),
        );
        await submit(
          code,
          guest.playerToken,
          _batch(strokeId: 'g', points: [_p(0.8, 0.8)]),
        );

        final rejoined = await joinRoom(
          code,
          nickname: 'ignored',
          playerToken: guest.playerToken,
        );
        expect(rejoined.playerId, guest.playerId);
        expect(rejoined.room.players, hasLength(2));

        final watcher = _TestWatcher(
          endpoints.room.watchRoom(sessionBuilder, code, rejoined.playerToken),
        );
        addTearDown(watcher.cancel);
        await watcher.waitForCount(1);
        final snapshot = watcher.events.single as RoomSnapshot;
        expect(snapshot.word, isNotEmpty);
        expect(snapshot.result, isNull);
        expect(snapshot.room.phase, RoomPhase.playing);
        expect(snapshot.strokes.map((s) => s.strokeId), [
          'stroke-1',
          'stroke-2',
        ]);
        expect(snapshot.strokes[0].playerId, host.playerId);
        expect(snapshot.strokes[0].points, hasLength(2));
        expect(snapshot.strokes[0].tintIndex, 0);
        expect(snapshot.strokes[1].playerId, guest.playerId);
        expect(snapshot.strokes[1].tintIndex, 1);

        // Subsequent events continue from the snapshot seq without gaps.
        await submit(
          code,
          host.playerToken,
          _batch(
            strokeId: 'h',
            points: [_p(0.3, 0.3)],
            isFirst: false,
            isFinal: true,
          ),
        );
        await watcher.waitForCount(2);
        final next = watcher.events[1] as StrokeBatchApplied;
        expect(next.seq, snapshot.seq + 1);
        expect(next.strokeId, 'stroke-1');

        await expectLater(
          joinRoom(code, nickname: 'Late'),
          throwsRoomError(RoomErrorCode.gameAlreadyStarted),
        );
        await expectLater(
          joinRoom(code, nickname: 'Late', playerToken: 'forged'),
          throwsRoomError(RoomErrorCode.invalidToken),
        );
        expect(watcher.errors, isEmpty);

        await endpoints.room.endRoom(sessionBuilder, code, host.playerToken);
        await watcher.waitForDone();
      },
    );

    test(
      'when the host leaves, host migrates to the oldest remaining player and watchers receive PlayerLeft then HostChanged',
      () async {
        final host = await createRoom();
        final second = await joinRoom(host.room.code, nickname: 'Second');
        final third = await joinRoom(host.room.code, nickname: 'Third');
        final code = host.room.code;
        await startGame(code, host.playerToken);

        final hostWatcher = _TestWatcher(
          endpoints.room.watchRoom(sessionBuilder, code, host.playerToken),
        );
        final secondWatcher = _TestWatcher(
          endpoints.room.watchRoom(sessionBuilder, code, second.playerToken),
        );
        final thirdWatcher = _TestWatcher(
          endpoints.room.watchRoom(sessionBuilder, code, third.playerToken),
        );
        addTearDown(hostWatcher.cancel);
        addTearDown(secondWatcher.cancel);
        addTearDown(thirdWatcher.cancel);
        await hostWatcher.waitForCount(1);
        await secondWatcher.waitForCount(1);
        await thirdWatcher.waitForCount(1);

        await endpoints.room.leaveRoom(
          sessionBuilder,
          code,
          host.playerToken,
        );

        // The leaving host's stream ends after delivering PlayerLeft.
        await hostWatcher.waitForDone();
        expect(hostWatcher.events, hasLength(2));
        expect(hostWatcher.events[0], isA<RoomSnapshot>());
        expect(hostWatcher.events[1], isA<PlayerLeft>());
        await secondWatcher.waitForCount(3);
        await thirdWatcher.waitForCount(3);
        for (final watcher in [secondWatcher, thirdWatcher]) {
          final left = watcher.events[1] as PlayerLeft;
          final changed = watcher.events[2] as HostChanged;
          expect(left.playerId, host.playerId);
          expect(changed.hostPlayerId, second.playerId);
          expect(changed.seq, left.seq + 1);
        }

        // The migrated host's snapshot shows the new host and the old token is invalid.
        final refreshed = _TestWatcher(
          endpoints.room.watchRoom(sessionBuilder, code, second.playerToken),
        );
        addTearDown(refreshed.cancel);
        await refreshed.waitForCount(1);
        final snapshot = refreshed.events.single as RoomSnapshot;
        expect(snapshot.room.hostPlayerId, second.playerId);
        expect(
          snapshot.room.players.map((p) => (p.playerId, p.isHost)),
          [(second.playerId, true), (third.playerId, false)],
        );
        await expectLater(
          endpoints.room.leaveRoom(sessionBuilder, code, host.playerToken),
          throwsRoomError(RoomErrorCode.invalidToken),
        );
        await expectLater(
          endpoints.room.clearCanvas(sessionBuilder, code, third.playerToken),
          throwsRoomError(RoomErrorCode.notHost),
        );
        await endpoints.room.clearCanvas(
          sessionBuilder,
          code,
          second.playerToken,
        );
        await secondWatcher.waitForCount(4);
        expect(secondWatcher.events.last, isA<CanvasCleared>());
        expect(secondWatcher.errors, isEmpty);
        expect(thirdWatcher.errors, isEmpty);

        await endpoints.room.endRoom(sessionBuilder, code, second.playerToken);
        await secondWatcher.waitForDone();
        await thirdWatcher.waitForDone();
        await refreshed.waitForDone();
      },
    );

    test(
      'at the deadline the round ends, late strokes within 500 ms are accepted, after that changes are rejected and RoundScored is broadcast',
      () async {
        final original = RoomService.instance;
        final clock = FakeClock();
        final service = buildService(
          clock: clock,
          wordRandom: ScriptedRandom([5]),
          scorer: const _FixedScorer(),
          eventPublisher: (code, event) =>
              Serverpod.instance.server.messageCentral.postMessage(
                roomChannel(code),
                event,
                scope: MessageScope.local,
              ),
        );
        RoomService.instance = service;
        addTearDown(() {
          service.reset();
          RoomService.instance = original;
          original.reset();
        });

        final host = await createRoom();
        final guest = await joinRoom(host.room.code, nickname: 'Guest');
        final code = host.room.code;
        final hostWatcher = _TestWatcher(
          endpoints.room.watchRoom(sessionBuilder, code, host.playerToken),
        );
        final guestWatcher = _TestWatcher(
          endpoints.room.watchRoom(sessionBuilder, code, guest.playerToken),
        );
        addTearDown(hostWatcher.cancel);
        addTearDown(guestWatcher.cancel);
        await hostWatcher.waitForCount(1);
        await guestWatcher.waitForCount(1);

        await startGame(code, host.playerToken);
        await hostWatcher.waitForCount(2);
        await guestWatcher.waitForCount(2);
        expect((hostWatcher.events[1] as GameStarted).word, 'moon');

        await submit(
          code,
          host.playerToken,
          _batch(strokeId: 'early', points: [_p(0.2, 0.2)]),
        );
        await hostWatcher.waitForCount(3);
        await guestWatcher.waitForCount(3);

        // Reach the deadline: the next request settles the clock, emits
        // GameEnded and then accepts the still-in-grace stroke.
        clock.advance(const Duration(seconds: 60));
        await submit(
          code,
          guest.playerToken,
          _batch(
            strokeId: 'late',
            points: [_p(0.5, 0.5)],
            isFinal: false,
          ),
        );
        await hostWatcher.waitForCount(5);
        await guestWatcher.waitForCount(5);
        expect(hostWatcher.events[3], isA<GameEnded>());
        final lateFirst = hostWatcher.events[4] as StrokeBatchApplied;
        expect(lateFirst.playerId, guest.playerId);
        expect(hostWatcher.events[3].seq + 1, lateFirst.seq);

        clock.advance(const Duration(milliseconds: 499));
        await submit(
          code,
          guest.playerToken,
          _batch(
            strokeId: 'late',
            points: [_p(0.6, 0.6)],
            isFirst: false,
            isFinal: true,
          ),
        );
        await hostWatcher.waitForCount(6);
        await guestWatcher.waitForCount(6);

        // 500 ms after the deadline the canvas is frozen.
        clock.advance(const Duration(milliseconds: 1));
        await expectLater(
          submit(
            code,
            host.playerToken,
            _batch(strokeId: 'too-late', points: [_p(0.9, 0.9)]),
          ),
          throwsRoomError(RoomErrorCode.roundClosed),
        );
        await expectLater(
          endpoints.room.undoStroke(sessionBuilder, code, host.playerToken),
          throwsRoomError(RoomErrorCode.roundClosed),
        );
        await expectLater(
          endpoints.room.clearCanvas(sessionBuilder, code, host.playerToken),
          throwsRoomError(RoomErrorCode.roundClosed),
        );

        await hostWatcher.waitForCount(7);
        await guestWatcher.waitForCount(7);
        final scored = hostWatcher.events[6] as RoundScored;
        final guestScored = guestWatcher.events[6] as RoundScored;
        expect(scored.seq, 7);
        expect(guestScored.seq, 7);
        expect(scored.result.score, 91);
        expect(scored.result.comment, 'Lovely moon for the team');
        expect(scored.result.imageWidth, 512);
        expect(scored.result.imageHeight, 512);
        final png = scored.result.imagePng.buffer.asUint8List(
          scored.result.imagePng.offsetInBytes,
          scored.result.imagePng.lengthInBytes,
        );
        expect(png.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
        expect(
          guestScored.result.imagePng.lengthInBytes,
          png.length,
        );

        // Late joiners are still rejected, but rejoining players get the full
        // finished state (word, accepted strokes and result) in the snapshot.
        await expectLater(
          joinRoom(code, nickname: 'Newcomer'),
          throwsRoomError(RoomErrorCode.gameAlreadyStarted),
        );
        final rejoined = await joinRoom(
          code,
          nickname: 'Guest',
          playerToken: guest.playerToken,
        );
        final lateWatcher = _TestWatcher(
          endpoints.room.watchRoom(sessionBuilder, code, rejoined.playerToken),
        );
        addTearDown(lateWatcher.cancel);
        await lateWatcher.waitForCount(1);
        final snapshot = lateWatcher.events.single as RoomSnapshot;
        expect(snapshot.word, 'moon');
        expect(snapshot.room.phase, RoomPhase.finished);
        expect(snapshot.strokes.map((s) => s.strokeId), [
          'stroke-1',
          'stroke-2',
        ]);
        expect(snapshot.strokes[1].points, hasLength(2));
        expect(snapshot.result?.score, 91);
        expect(
          snapshot.result?.imagePng.lengthInBytes,
          scored.result.imagePng.lengthInBytes,
        );

        expect(hostWatcher.errors, isEmpty);
        expect(guestWatcher.errors, isEmpty);
        expect(lateWatcher.errors, isEmpty);

        await endpoints.room.endRoom(sessionBuilder, code, host.playerToken);
        await hostWatcher.waitForDone();
        await guestWatcher.waitForDone();
        await lateWatcher.waitForDone();
      },
    );
  });
}

class _TestWatcher {
  _TestWatcher(Stream<RoomEvent> stream) {
    _subscription = stream.listen(
      events.add,
      onError: (Object error, StackTrace stackTrace) {
        errors.add(error);
        if (!_errorCompleter.isCompleted) _errorCompleter.complete();
      },
      onDone: () {
        closed = true;
        if (!_doneCompleter.isCompleted) _doneCompleter.complete();
      },
    );
  }

  final List<RoomEvent> events = [];
  final List<Object> errors = [];
  late final StreamSubscription<RoomEvent> _subscription;
  final Completer<void> _doneCompleter = Completer<void>();
  final Completer<void> _errorCompleter = Completer<void>();
  bool closed = false;

  Future<void> waitForCount(
    int count, {
    Duration timeout = const Duration(seconds: 2),
  }) => _waitFor(
    () => events.length >= count,
    timeout: timeout,
    description: 'at least $count events (have ${events.length})',
  );

  Future<void> waitForDone({
    Duration timeout = const Duration(seconds: 2),
  }) async {
    await _doneCompleter.future.timeout(timeout);
  }

  Future<void> cancel() async {
    await _subscription.cancel();
  }
}

Future<void> _waitFor(
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 2),
  String description = 'condition',
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('Timed out waiting for $description.');
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}
