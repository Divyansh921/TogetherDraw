import 'package:flutter_test/flutter_test.dart';
import 'package:togetherdraw/realtime/room_realtime_client.dart';
import 'package:togetherdraw_client/togetherdraw_client.dart';

import 'support/mode1_test_support.dart';

Future<void> _flush() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  test(
    'snapshot restores word, ordered strokes, result, countdown and tint for playing and finished rounds',
    () async {
      final server = Mode1FakeServer();
      server
        ..seq = 7
        ..word = 'moon'
        ..room = server.room.copyWith(
          phase: RoomPhase.playing,
          endsAtServerTimeMs: server.serverNowMs + 42000,
        )
        ..strokes = [
          canvasStroke(
            strokeId: 'stroke-1',
            playerId: hostId,
            tintIndex: 0,
            points: [point(0.1, 0.2), point(0.3, 0.4)],
          ),
          canvasStroke(
            strokeId: 'stroke-2',
            playerId: guestId,
            tintIndex: 1,
            tool: StrokeTool.eraser,
            width: 0.032,
            points: [point(0.5, 0.6)],
          ),
        ];

      final host = mode1Client(server, host: true);
      addTearDown(host.close);
      var notifications = 0;
      host.addListener(() => notifications++);
      expect(host.word, isNull);
      expect(host.strokes, isEmpty);
      expect(host.result, isNull);
      expect(host.isPlaying, isFalse);

      host.start();
      await _flush();

      expect(notifications, greaterThan(0));
      expect(host.status, RoomConnectionStatus.connected);
      expect(host.word, 'moon');
      expect(host.remainingMs, 42000);
      expect(host.endsAtServerTimeMs, server.serverNowMs + 42000);
      expect(host.isPlaying, isTrue);
      expect(host.tintIndex, 0);
      expect(host.isHost, isTrue);
      expect(host.hasOwnStroke, isTrue);
      expect(host.strokes.map((s) => s.strokeId), ['stroke-1', 'stroke-2']);
      expect(host.strokes[0].playerId, hostId);
      expect(host.strokes[0].tintIndex, 0);
      expect(host.strokes[0].points.map((p) => (p.x, p.y)), [
        (0.1, 0.2),
        (0.3, 0.4),
      ]);
      expect(host.strokes[1].tool, StrokeTool.eraser);
      expect(host.strokes[1].width, 0.032);
      expect(host.result, isNull);

      final guestServer = Mode1FakeServer();
      guestServer
        ..seq = 3
        ..word = 'moon'
        ..room = guestServer.room.copyWith(phase: RoomPhase.finished)
        ..strokes = [
          canvasStroke(strokeId: 'stroke-1', playerId: hostId, tintIndex: 0),
        ]
        ..result = RoundResult(
          score: 88,
          comment: 'Lovely moon',
          imagePng: testPngByteData(),
          imageWidth: 512,
          imageHeight: 512,
        );
      final guest = mode1Client(guestServer, host: false);
      addTearDown(guest.close);
      guest.start();
      await _flush();

      expect(guest.word, 'moon');
      expect(guest.status, RoomConnectionStatus.connected);
      expect(guest.remainingMs, 0);
      expect(guest.isPlaying, isFalse);
      expect(guest.isHost, isFalse);
      expect(guest.tintIndex, 1);
      expect(guest.hasOwnStroke, isFalse);
      expect(guest.strokes.single.strokeId, 'stroke-1');
      expect(guest.result?.score, 88);
      expect(guest.result?.comment, 'Lovely moon');
      expect(guest.result?.imageWidth, 512);
      expect(
        guest.result?.imagePng.buffer.asUint8List(
          guest.result!.imagePng.offsetInBytes,
          guest.result!.imagePng.lengthInBytes,
        ),
        testPngBytes,
      );
    },
  );

  test(
    'applies GameStarted, TimerSync, stroke batches, undo, clear, GameEnded and RoundScored strictly from events',
    () async {
      final server = Mode1FakeServer();
      final host = mode1Client(server, host: true);
      addTearDown(host.close);
      host.start();
      await _flush();
      expect(host.word, isNull);
      expect(host.strokes, isEmpty);

      server.startGame(word: 'moon');
      await _flush();
      expect(host.word, 'moon');
      expect(host.remainingMs, 60000);
      expect(host.isPlaying, isTrue);
      expect(host.strokes, isEmpty);
      expect(host.result, isNull);

      server.emitTimerSync(42000);
      await _flush();
      expect(host.remainingMs, 42000);

      server.emitStrokeBatch(
        strokeId: 'stroke-1',
        playerId: hostId,
        tintIndex: 0,
        points: [point(0.1, 0.1), point(0.2, 0.2)],
        isFinal: false,
      );
      await _flush();
      expect(host.strokes, hasLength(1));
      expect(host.strokes.single.strokeId, 'stroke-1');
      expect(host.strokes.single.playerId, hostId);
      expect(host.strokes.single.tintIndex, 0);
      expect(host.strokes.single.points, hasLength(2));
      expect(host.hasOwnStroke, isTrue);

      server.emitStrokeBatch(
        strokeId: 'stroke-2',
        playerId: guestId,
        tintIndex: 1,
        tool: StrokeTool.eraser,
        width: 0.032,
        points: [point(0.6, 0.6)],
      );
      await _flush();
      expect(host.strokes.map((s) => s.strokeId), ['stroke-1', 'stroke-2']);
      expect(host.strokes[1].playerId, guestId);
      expect(host.strokes[1].tintIndex, 1);
      expect(host.strokes[1].tool, StrokeTool.eraser);
      expect(host.strokes[1].width, 0.032);

      final beforeContinuation = host.strokes;
      server.emitStrokeBatch(
        strokeId: 'stroke-1',
        playerId: hostId,
        tintIndex: 0,
        points: [point(0.3, 0.3)],
        isFirst: false,
      );
      await _flush();
      expect(host.strokes.map((s) => s.strokeId), ['stroke-1', 'stroke-2']);
      expect(host.strokes[0].points.map((p) => (p.x, p.y)), [
        (0.1, 0.1),
        (0.2, 0.2),
        (0.3, 0.3),
      ]);
      expect(host.strokes[0].tool, StrokeTool.pen);
      expect(host.strokes[0].width, 0.016);
      expect(identical(beforeContinuation, host.strokes), isFalse);

      // An own continuation does not touch the other player's stroke.
      expect(host.strokes[1].points, hasLength(1));

      server.emitUndo('stroke-2', guestId);
      await _flush();
      expect(host.strokes.map((s) => s.strokeId), ['stroke-1']);

      server.emitClear(hostId);
      await _flush();
      expect(host.strokes, isEmpty);
      expect(host.hasOwnStroke, isFalse);

      server.emitStrokeBatch(
        strokeId: 'stroke-3',
        playerId: hostId,
        tintIndex: 0,
        points: [point(0.4, 0.4)],
      );
      await _flush();
      expect(host.strokes.single.strokeId, 'stroke-3');
      server.emitUndo('stroke-3', hostId);
      await _flush();
      expect(host.strokes, isEmpty);

      server.emitStrokeBatch(
        strokeId: 'stroke-4',
        playerId: guestId,
        tintIndex: 1,
        points: [point(0.7, 0.7)],
      );
      server.endGame();
      await _flush();
      expect(host.isPlaying, isFalse);
      expect(host.remainingMs, 0);
      expect(host.word, 'moon');
      expect(host.strokes.map((s) => s.strokeId), ['stroke-4']);
      expect(host.result, isNull);
      expect(host.hasOwnStroke, isFalse);

      server.score(score: 91, comment: 'Lovely moon for the team');
      await _flush();
      expect(host.result?.score, 91);
      expect(host.result?.comment, 'Lovely moon for the team');
      expect(host.result?.imageWidth, 512);
      expect(host.result?.imageHeight, 512);
      expect(
        host.result?.imagePng.buffer.asUint8List(
          host.result!.imagePng.offsetInBytes,
          host.result!.imagePng.lengthInBytes,
        ),
        testPngBytes,
      );
      expect(host.isPlaying, isFalse);
    },
  );

  test(
    'host migration updates isHost and hostPlayerId, and a self PlayerLeft closes the client as left',
    () async {
      final server = Mode1FakeServer();
      final guest = mode1Client(server, host: false);
      addTearDown(guest.close);
      guest.start();
      await _flush();
      expect(guest.status, RoomConnectionStatus.connected);
      expect(guest.isHost, isFalse);
      expect(guest.room?.players, hasLength(2));

      server.hostLeaves();
      await _flush();
      expect(guest.status, RoomConnectionStatus.connected);
      expect(guest.isHost, isTrue);
      expect(guest.room?.hostPlayerId, guestId);
      expect(
        guest.room?.players.map((p) => (p.playerId, p.isHost)),
        [(guestId, true)],
      );
      expect(guest.hasLeft, isFalse);
      expect(
        guest.room?.players.any((p) => p.playerId == hostId),
        isFalse,
      );

      server.emitSelfLeave(guestToken);
      await _flush();
      expect(guest.status, RoomConnectionStatus.closed);
      expect(guest.room, isNull);
      expect(guest.hasLeft, isTrue);
      expect(guest.remainingMs, isNull);
      expect(guest.strokes, isEmpty);
      expect(guest.result, isNull);
      expect(server.activeWatcherCount, 0);
    },
  );

  test(
    'actions call the transport, forward stroke batches unchanged and propagate server errors',
    () async {
      final server = Mode1FakeServer();
      final host = mode1Client(server, host: true);
      addTearDown(host.close);
      host.start();
      await _flush();

      final batch = StrokeBatchInput(
        strokeId: 'local-1',
        tool: StrokeTool.pen,
        width: 0.016,
        points: [point(0.25, 0.5)],
        isFirst: true,
        isFinal: false,
      );
      await host.submitStrokeBatch(batch);
      expect(server.actions, contains('submitStrokeBatch'));
      expect(server.submittedBatches.single, same(batch));

      // The local state still only changes through server events.
      expect(host.strokes, isEmpty);

      await host.undoStroke();
      await host.clearCanvas();
      await host.leaveRoom();
      expect(server.actions, [
        'submitStrokeBatch',
        'undo',
        'clear',
        'leave',
      ]);

      server.emitStrokeBatch(
        strokeId: 'stroke-9',
        playerId: hostId,
        tintIndex: 0,
        points: [point(0.1, 0.1)],
      );
      await _flush();
      expect(await host.undoStroke(), 'stroke-9');

      server.errorToThrow = RoomException(
        error: RoomErrorCode.roundClosed,
        message: 'The canvas is frozen.',
      );
      await expectLater(
        host.submitStrokeBatch(batch),
        throwsA(
          isA<RoomException>()
              .having((e) => e.error, 'error', RoomErrorCode.roundClosed)
              .having((e) => e.message, 'message', 'The canvas is frozen.'),
        ),
      );
      // The injected error was one-shot; later actions work again.
      await host.clearCanvas();
    },
  );

  test(
    'an explicit leaveRoom action lets the server close the client',
    () async {
      final server = Mode1FakeServer()..emitLeaveOnTransportLeave = true;
      final guest = mode1Client(server, host: false);
      addTearDown(guest.close);
      guest.start();
      await _flush();
      expect(guest.status, RoomConnectionStatus.connected);

      await guest.leaveRoom();
      await _flush();
      expect(server.actions, contains('leave'));
      expect(guest.status, RoomConnectionStatus.closed);
      expect(guest.room, isNull);
      expect(guest.hasLeft, isTrue);
      expect(server.activeWatcherCount, 0);
    },
  );

  test('actions on a closed client throw StateError', () async {
    final server = Mode1FakeServer();
    final host = mode1Client(server, host: true);
    await host.close();
    final batch = StrokeBatchInput(
      strokeId: 's',
      tool: StrokeTool.pen,
      width: 0.016,
      points: const [],
      isFirst: true,
      isFinal: true,
    );
    await expectLater(host.submitStrokeBatch(batch), throwsStateError);
    await expectLater(host.undoStroke(), throwsStateError);
    await expectLater(host.clearCanvas(), throwsStateError);
    await expectLater(host.leaveRoom(), throwsStateError);
    expect(server.actions, isEmpty);
  });

  test(
    'a seq gap resubscribes and adopts a fresh snapshot with the current word and strokes',
    () async {
      final server = Mode1FakeServer();
      final host = mode1Client(server, host: true);
      addTearDown(host.close);
      host.start();
      await _flush();
      server.startGame(word: 'moon');
      server.emitStrokeBatch(
        strokeId: 'stroke-1',
        playerId: hostId,
        tintIndex: 0,
        points: [point(0.2, 0.2)],
      );
      await _flush();
      expect(host.strokes, hasLength(1));
      final seqBeforeGap = host.lastSeq;

      // Consume one seq without delivering it, then broadcast a newer event:
      // the client sees a gap and must resubscribe for a fresh snapshot.
      server.nextSeq();
      server.emitStrokeBatch(
        strokeId: 'stroke-2',
        playerId: guestId,
        tintIndex: 1,
        points: [point(0.8, 0.8)],
      );
      await _flush();

      expect(host.status, RoomConnectionStatus.connected);
      expect(host.lastSeq, server.seq);
      expect(host.lastSeq, greaterThan(seqBeforeGap!));
      expect(host.word, 'moon');
      expect(host.strokes.map((s) => s.strokeId), ['stroke-1', 'stroke-2']);
      expect(server.activeWatcherCount, 1);
    },
  );

  test(
    'after a dropped connection the client reconnects and restores the snapshot state',
    () async {
      final server = Mode1FakeServer();
      final host = mode1Client(server, host: true);
      addTearDown(host.close);
      host.start();
      await _flush();
      server.startGame(word: 'moon');
      server.emitStrokeBatch(
        strokeId: 'stroke-1',
        playerId: hostId,
        tintIndex: 0,
        points: [point(0.1, 0.1), point(0.2, 0.2)],
      );
      await _flush();
      expect(host.strokes, hasLength(1));

      // Drop the stream; events emitted while disconnected are only visible
      // through the fresh snapshot on reconnect.
      server.strokes = [
        ...server.strokes,
        canvasStroke(
          strokeId: 'stroke-2',
          playerId: guestId,
          tintIndex: 1,
          points: [point(0.9, 0.9)],
        ),
      ];
      server.disconnectAll();
      await _flush();
      await _flush();

      expect(host.status, RoomConnectionStatus.connected);
      expect(host.strokes.map((s) => s.strokeId), ['stroke-1', 'stroke-2']);
      expect(host.word, 'moon');
      expect(server.activeWatcherCount, 1);
    },
  );
}
