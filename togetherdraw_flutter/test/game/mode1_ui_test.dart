import 'dart:ui' as ui;

// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:togetherdraw/drawing/drawing_models.dart';
import 'package:togetherdraw/game/mode1_game_screen.dart';
import 'package:togetherdraw/game/player_palette.dart';
import 'package:togetherdraw/game/shared_canvas.dart';
import 'package:togetherdraw/realtime/room_realtime_client.dart';
import 'package:togetherdraw_client/togetherdraw_client.dart';

import 'support/mode1_test_support.dart';

Future<void> _pumpFrames(WidgetTester tester, [int frames = 4]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump();
  }
}

Future<RoomRealtimeClient> _pumpScreen(
  WidgetTester tester,
  Mode1FakeServer server, {
  required bool host,
}) async {
  final client = mode1Client(server, host: host);
  addTearDown(client.close);
  await tester.pumpWidget(MaterialApp(home: Mode1GameScreen(client: client)));
  await _pumpFrames(tester);
  return client;
}

String _countdownText(WidgetTester tester) {
  final text = tester.widget<Text>(
    find.descendant(
      of: find.byKey(Mode1GameScreen.countdownKey),
      matching: find.byType(Text),
    ),
  );
  return text.data!;
}

void main() {
  test(
    'formatCountdown rounds partial seconds up and clamps negative values',
    () {
      expect(formatCountdown(null), '0:00');
      expect(formatCountdown(-5), '0:00');
      expect(formatCountdown(0), '0:00');
      expect(formatCountdown(1), '0:01');
      expect(formatCountdown(500), '0:01');
      expect(formatCountdown(1000), '0:01');
      expect(formatCountdown(59000), '0:59');
      expect(formatCountdown(60000), '1:00');
      expect(formatCountdown(61000), '1:01');
      expect(formatCountdown(180000), '3:00');
    },
  );

  test(
    'strokeBatchToInput maps tools, widths and raw points without a color',
    () {
      final batch = StrokeBatch(
        strokeId: 'local-7',
        tool: DrawingTool.eraser,
        color: const Color(0xFFE53935),
        width: 0.032,
        points: const [NormalizedPoint(0.25, 0.5), NormalizedPoint(1, 0)],
        isFirst: false,
        isFinal: true,
      );
      final input = strokeBatchToInput(batch);
      expect(input.strokeId, 'local-7');
      expect(input.tool, StrokeTool.eraser);
      expect(input.width, 0.032);
      expect(input.isFirst, isFalse);
      expect(input.isFinal, isTrue);
      expect(input.points.map((p) => (p.x, p.y)), [(0.25, 0.5), (1.0, 0.0)]);
    },
  );

  test('player tint palette matches the agreed 12 colors and wraps around', () {
    expect(playerTintCount, 12);
    expect(playerTintColor(0), const Color(0xFFE53935));
    expect(playerTintColor(1), const Color(0xFF1E88E5));
    expect(playerTintColor(11), const Color(0xFFF4511E));
    expect(playerTintColor(12), playerTintColor(0));
  });

  testWidgets(
    'host sees the lobby, starts the game, draws batched strokes and only server echoes become committed strokes',
    (tester) async {
      final server = Mode1FakeServer();
      final client = await _pumpScreen(tester, server, host: true);
      await tester.pump();

      expect(find.byKey(Mode1GameScreen.startKey), findsOneWidget);
      expect(find.text('Room $roomCode'), findsOneWidget);
      expect(find.byKey(Mode1GameScreen.hostBadgeKey), findsOneWidget);
      expect(find.byKey(Mode1GameScreen.wordKey), findsNothing);
      expect(find.byKey(Mode1GameScreen.countdownKey), findsNothing);

      // The canvas is disabled before the round starts.
      final lobbyRect = tester.getRect(find.byKey(SharedCanvas.surfaceKey));
      await tester.dragFrom(lobbyRect.center, const Offset(40, 0));
      await tester.pump();
      expect(server.submittedBatches, isEmpty);

      // Host starts; the server picks the word and broadcasts GameStarted.
      await tester.tap(find.byKey(Mode1GameScreen.startKey));
      await _pumpFrames(tester);
      expect(server.actions, ['start']);
      expect(client.isPlaying, isTrue);
      expect(find.byKey(Mode1GameScreen.startKey), findsNothing);
      expect(find.byKey(Mode1GameScreen.wordKey), findsOneWidget);
      expect(find.text('moon'), findsOneWidget);
      expect(_countdownText(tester), '1:00');

      // Draw with the default pen and medium brush.
      final surfaceCenter = tester
          .getRect(find.byKey(SharedCanvas.surfaceKey))
          .center;
      final gesture = await tester.startGesture(surfaceCenter);
      await tester.pump();
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump(const Duration(milliseconds: 60));
      expect(server.submittedBatches, hasLength(1));
      final first = server.submittedBatches[0];
      expect(first.isFirst, isTrue);
      expect(first.isFinal, isFalse);
      expect(first.tool, StrokeTool.pen);
      expect(first.width, 0.016);
      expect(first.strokeId, startsWith('local-'));
      expect(first.points, hasLength(2));

      await gesture.moveBy(const Offset(0, 40));
      await gesture.up();
      await tester.pump();
      expect(server.submittedBatches, hasLength(2));
      final last = server.submittedBatches[1];
      expect(last.strokeId, first.strokeId);
      expect(last.isFirst, isFalse);
      expect(last.isFinal, isTrue);
      expect(last.points, isNotEmpty);
      for (final batch in server.submittedBatches) {
        for (final p in batch.points) {
          expect(p.x, inInclusiveRange(0.0, 1.0));
          expect(p.y, inInclusiveRange(0.0, 1.0));
        }
      }
      // Nothing is committed locally without the server's event.
      expect(client.strokes, isEmpty);

      // The server echoes the stroke; now it is part of the shared canvas.
      server.emitStrokeBatch(
        strokeId: 'stroke-1',
        playerId: hostId,
        tintIndex: 0,
        points: [point(0.25, 0.25), point(0.75, 0.75)],
      );
      await _pumpFrames(tester);
      expect(client.strokes, hasLength(1));
      expect(client.hasOwnStroke, isTrue);

      // Eraser + large brush are forwarded for the next stroke.
      await tester.tap(find.byKey(SharedCanvas.eraserKey));
      await tester.pump();
      await tester.tap(find.byKey(SharedCanvas.brushKey(2)));
      await tester.pump();
      final eraseGesture = await tester.startGesture(surfaceCenter);
      await eraseGesture.moveBy(const Offset(20, 20));
      await eraseGesture.up();
      await tester.pump();
      final erased = server.submittedBatches.last;
      expect(erased.strokeId, isNot(first.strokeId));
      expect(erased.tool, StrokeTool.eraser);
      expect(erased.width, 0.032);
      expect(erased.isFirst, isTrue);
      expect(erased.isFinal, isTrue);
      expect(client.strokes, hasLength(1));
    },
  );

  testWidgets(
    'guest sees the waiting lobby and, once started, the same word and countdown; clear unlocks after host migration',
    (tester) async {
      final server = Mode1FakeServer();
      final client = await _pumpScreen(tester, server, host: false);

      expect(find.byKey(Mode1GameScreen.startKey), findsNothing);
      expect(find.byKey(Mode1GameScreen.lobbyTextKey), findsOneWidget);
      expect(find.byKey(Mode1GameScreen.hostBadgeKey), findsNothing);

      server.startGame(word: 'moon');
      await _pumpFrames(tester);
      expect(find.text('moon'), findsOneWidget);
      expect(_countdownText(tester), '1:00');
      expect(find.byKey(Mode1GameScreen.lobbyTextKey), findsNothing);
      expect(find.byKey(Mode1GameScreen.hostBadgeKey), findsNothing);

      server.emitStrokeBatch(
        strokeId: 'stroke-1',
        playerId: hostId,
        tintIndex: 0,
        points: [point(0.3, 0.3)],
      );
      await _pumpFrames(tester);
      expect(client.strokes, hasLength(1));
      expect(client.hasOwnStroke, isFalse);

      // Guest cannot undo (no own stroke) or clear (not host).
      await tester.tap(
        find.byKey(SharedCanvas.undoKey),
        warnIfMissed: false,
      );
      await tester.tap(
        find.byKey(SharedCanvas.clearKey),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(server.actions, isNot(contains('undo')));
      expect(server.actions, isNot(contains('clear')));

      // The host leaves; the guest becomes host and clear unlocks.
      server.hostLeaves();
      await _pumpFrames(tester);
      expect(client.isHost, isTrue);
      expect(find.byKey(Mode1GameScreen.hostBadgeKey), findsOneWidget);
      expect(client.strokes, hasLength(1));

      await tester.tap(find.byKey(SharedCanvas.clearKey));
      await tester.pump();
      expect(server.actions, contains('clear'));
      // No local clearing: waits for CanvasCleared from the server.
      expect(client.strokes, hasLength(1));

      server.emitClear(guestId);
      await _pumpFrames(tester);
      expect(client.strokes, isEmpty);
      expect(client.isHost, isTrue);
    },
  );

  testWidgets(
    'countdown follows TimerSync, the canvas freezes at GameEnded and the score replaces the screen with full-screen artwork',
    (tester) async {
      final server = Mode1FakeServer();
      final client = await _pumpScreen(tester, server, host: true);
      server.startGame(word: 'moon');
      await _pumpFrames(tester);
      expect(_countdownText(tester), '1:00');

      server.emitTimerSync(42000);
      await _pumpFrames(tester);
      expect(_countdownText(tester), '0:42');

      server.emitTimerSync(500);
      await _pumpFrames(tester);
      expect(_countdownText(tester), '0:01');

      server.emitTimerSync(0);
      await _pumpFrames(tester);
      expect(_countdownText(tester), '0:00');

      server.endGame();
      await _pumpFrames(tester);
      expect(client.isPlaying, isFalse);
      expect(find.byKey(Mode1GameScreen.scoringKey), findsOneWidget);
      expect(find.text('Scoring…'), findsOneWidget);
      expect(_countdownText(tester), '0:00');
      expect(find.byKey(Mode1GameScreen.resultViewKey), findsNothing);

      // Frozen: drawing and tool taps do nothing.
      final surfaceRect = tester.getRect(
        find.byKey(SharedCanvas.surfaceKey),
      );
      final gesture = await tester.startGesture(surfaceRect.center);
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump(const Duration(milliseconds: 60));
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 60));
      expect(server.submittedBatches, isEmpty);
      await tester.tap(find.byKey(SharedCanvas.penKey), warnIfMissed: false);
      await tester.tap(find.byKey(SharedCanvas.eraserKey), warnIfMissed: false);
      await tester.tap(
        find.byKey(SharedCanvas.brushKey(0)),
        warnIfMissed: false,
      );

      server.score(score: 87, comment: 'Brilliant teamwork on "moon"!');
      await _pumpFrames(tester);
      expect(find.byKey(Mode1GameScreen.resultViewKey), findsOneWidget);
      expect(find.byKey(SharedCanvas.surfaceKey), findsNothing);
      expect(find.byKey(Mode1GameScreen.scoringKey), findsNothing);
      expect(find.byKey(Mode1GameScreen.leaveKey), findsNothing);
      expect(find.byKey(Mode1GameScreen.resultImageKey), findsOneWidget);
      expect(find.text('87/100'), findsOneWidget);
      expect(find.text('Brilliant teamwork on "moon"!'), findsOneWidget);
      expect(find.text('“moon”'), findsOneWidget);
      final image = tester.widget<Image>(
        find.byKey(Mode1GameScreen.resultImageKey),
      );
      expect(image.fit, BoxFit.contain);
      expect(image.image, isA<MemoryImage>());
      final size = tester.getSize(find.byKey(Mode1GameScreen.resultViewKey));
      expect(size.width, 800);
      expect(size.height, greaterThan(500));
      expect(client.result?.score, 87);
    },
  );

  testWidgets(
    'undo and clear are server requests: state changes only when the matching event arrives',
    (tester) async {
      final server = Mode1FakeServer();
      final client = await _pumpScreen(tester, server, host: true);
      server.startGame(word: 'moon');
      await _pumpFrames(tester);

      // Undo is disabled while the host has no own stroke.
      server.emitStrokeBatch(
        strokeId: 'stroke-1',
        playerId: guestId,
        tintIndex: 1,
        points: [point(0.4, 0.4)],
      );
      await _pumpFrames(tester);
      await tester.tap(
        find.byKey(SharedCanvas.undoKey),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(server.actions, isNot(contains('undo')));

      server.emitStrokeBatch(
        strokeId: 'stroke-2',
        playerId: hostId,
        tintIndex: 0,
        points: [point(0.6, 0.6)],
      );
      await _pumpFrames(tester);
      expect(client.hasOwnStroke, isTrue);

      await tester.tap(find.byKey(SharedCanvas.undoKey));
      await tester.pump();
      expect(server.actions, contains('undo'));
      expect(client.strokes.map((s) => s.strokeId), ['stroke-1', 'stroke-2']);

      server.emitUndo('stroke-2', hostId);
      await _pumpFrames(tester);
      expect(client.strokes.map((s) => s.strokeId), ['stroke-1']);
      expect(client.hasOwnStroke, isFalse);

      await tester.tap(find.byKey(SharedCanvas.clearKey));
      await tester.pump();
      expect(server.actions, contains('clear'));
      expect(client.strokes, hasLength(1));

      server.emitClear(hostId);
      await _pumpFrames(tester);
      expect(client.strokes, isEmpty);
    },
  );

  testWidgets(
    'leaving calls leaveRoom and shows the left state once the server broadcasts PlayerLeft',
    (tester) async {
      final server = Mode1FakeServer()..emitLeaveOnTransportLeave = true;
      final client = await _pumpScreen(tester, server, host: false);
      expect(find.byKey(Mode1GameScreen.leaveKey), findsOneWidget);

      await tester.tap(find.byKey(Mode1GameScreen.leaveKey));
      await _pumpFrames(tester);
      expect(server.actions, contains('leave'));
      expect(find.text('You left the room.'), findsOneWidget);
      expect(find.byKey(Mode1GameScreen.leaveKey), findsNothing);
      expect(find.byKey(SharedCanvas.surfaceKey), findsNothing);
      expect(client.hasLeft, isTrue);
      expect(client.status, RoomConnectionStatus.closed);
    },
  );

  testWidgets(
    'shows the server error message when a host action is rejected',
    (tester) async {
      final server = Mode1FakeServer();
      final client = await _pumpScreen(tester, server, host: true);
      server.errorToThrow = RoomException(
        error: RoomErrorCode.invalidRoomState,
        message: 'Cannot start the game after the game has started.',
      );

      await tester.tap(find.byKey(Mode1GameScreen.startKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.text('Cannot start the game after the game has started.'),
        findsOneWidget,
      );
      expect(client.word, isNull);
      expect(client.isPlaying, isFalse);

      // Let the snack bar dismiss so no timer outlives the test.
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 1));
    },
  );

  testWidgets(
    'SharedCanvas paints server-ordered strokes in their player tints and respects the order',
    (tester) async {
      final strokes = [
        canvasStroke(
          strokeId: 'stroke-1',
          playerId: hostId,
          tintIndex: 0,
          width: 0.2,
          points: [point(0.1, 0.5), point(0.9, 0.5)],
        ),
        canvasStroke(
          strokeId: 'stroke-2',
          playerId: guestId,
          tintIndex: 1,
          width: 0.06,
          points: [point(0.5, 0.5)],
        ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 240,
                height: 320,
                child: SharedCanvas(
                  strokes: strokes,
                  tintColor: playerTintColor(0),
                  isPlaying: false,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(SharedCanvas.surfaceKey),
      );
      final image = await tester.runAsync(
        () => boundary.toImage(pixelRatio: 1.0),
      );
      expect(image, isNotNull);
      final data = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      final bytes = data!.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      final side = image!.width;
      expect(image.height, side);
      expect(side, 240);

      int pixelAt(int x, int y) {
        final index = (y * side + x) * 4;
        return (bytes[index] << 16) |
            (bytes[index + 1] << 8) |
            bytes[index + 2];
      }

      // The red band covers the middle; the guest's blue dot is painted on
      // top at the center; the area above the band stays white.
      expect(pixelAt((side * 0.25).round(), (side * 0.5).round()), 0xE53935);
      expect(pixelAt((side * 0.75).round(), (side * 0.5).round()), 0xE53935);
      expect(pixelAt((side * 0.5).round(), (side * 0.5).round()), 0x1E88E5);
      expect(pixelAt((side * 0.5).round(), (side * 0.1).round()), 0xFFFFFF);
      image.dispose();
    },
  );
}
