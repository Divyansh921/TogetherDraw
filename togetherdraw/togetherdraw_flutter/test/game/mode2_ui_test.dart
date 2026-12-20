// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:togetherdraw/drawing/drawing_canvas.dart';
import 'package:togetherdraw/game/mode2_game_screen.dart';
import 'package:togetherdraw/realtime/room_realtime_client.dart';
import 'package:togetherdraw_client/togetherdraw_client.dart';

import 'support/mode2_test_support.dart';

Future<void> _pumpFrames(WidgetTester tester, [int frames = 4]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump();
  }
}

Future<RoomRealtimeClient> _pumpScreen(
  WidgetTester tester,
  Mode2FakeServer server, {
  bool host = true,
}) async {
  final client = mode2Client(server, host: host);
  addTearDown(client.close);
  await tester.pumpWidget(MaterialApp(home: Mode2GameScreen(client: client)));
  await _pumpFrames(tester);
  return client;
}

Future<void> _waitForUploads(
  WidgetTester tester,
  Mode2FakeServer server, {
  int count = 1,
}) async {
  await tester.runAsync(() async {
    final deadline = DateTime.now().add(const Duration(seconds: 3));
    while (server.uploads.length < count) {
      if (DateTime.now().isAfter(deadline)) {
        fail(
          'Timed out waiting for $count uploads '
          '(have ${server.uploads.length}).',
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  });
  await _pumpFrames(tester);
}

String _countdownText(WidgetTester tester) {
  final text = tester.widget<Text>(
    find.descendant(
      of: find.byKey(Mode2GameScreen.countdownKey),
      matching: find.byType(Text),
    ),
  );
  return text.data!;
}

SoloGalleryEntry _entry(
  UuidValue playerId,
  String nickname,
  int score, {
  bool noSubmission = false,
}) => SoloGalleryEntry(
  playerId: playerId,
  nickname: nickname,
  score: score,
  imagePng: noSubmission ? null : testPngByteData(),
  noSubmission: noSubmission,
);

void main() {
  testWidgets(
    'host lobby starts a private solo canvas with the shared server word and countdown',
    (tester) async {
      final server = Mode2FakeServer();
      final client = await _pumpScreen(tester, server);

      expect(find.byKey(Mode2GameScreen.startKey), findsOneWidget);
      expect(find.byKey(Mode2GameScreen.hostBadgeKey), findsOneWidget);
      expect(find.text('Room $roomCode'), findsOneWidget);
      expect(find.byKey(Mode2GameScreen.wordKey), findsNothing);
      expect(find.byKey(DrawingCanvas.surfaceKey), findsNothing);

      await tester.tap(find.byKey(Mode2GameScreen.startKey));
      await _pumpFrames(tester);
      expect(server.actions, ['start']);
      expect(client.isPlaying, isTrue);
      expect(find.text('moon'), findsOneWidget);
      expect(_countdownText(tester), '1:00');
      expect(find.byKey(DrawingCanvas.surfaceKey), findsOneWidget);
      expect(find.byType(DrawingCanvas), findsOneWidget);
      expect(server.uploads, isEmpty);

      server.emitTimerSync(9000);
      await _pumpFrames(tester);
      expect(_countdownText(tester), '0:09');

      // Drawing stays local: no stroke upload endpoint exists for Mode 2.
      final surface = tester.getRect(find.byKey(DrawingCanvas.surfaceKey));
      final gesture = await tester.startGesture(surface.center);
      await gesture.moveBy(const Offset(30, 20));
      await gesture.up();
      await tester.pump();
      expect(server.actions, ['start']);
      expect(server.uploads, isEmpty);
    },
  );

  testWidgets(
    'guest waits in the lobby and then draws on the same word without host controls',
    (tester) async {
      final server = Mode2FakeServer();
      final client = await _pumpScreen(tester, server, host: false);

      expect(find.byKey(Mode2GameScreen.startKey), findsNothing);
      expect(find.byKey(Mode2GameScreen.hostBadgeKey), findsNothing);
      expect(find.byKey(Mode2GameScreen.lobbyTextKey), findsOneWidget);

      server.startGame();
      await _pumpFrames(tester);
      expect(client.word, 'moon');
      expect(find.text('moon'), findsOneWidget);
      expect(find.byKey(DrawingCanvas.surfaceKey), findsOneWidget);
      expect(find.byKey(Mode2GameScreen.leaveKey), findsOneWidget);
    },
  );

  testWidgets(
    'at the deadline the screen exports once, uploads the PNG inside the 5 s window and then shows the staggered lowest-to-highest gallery',
    (tester) async {
      final server = Mode2FakeServer();
      final client = await _pumpScreen(tester, server);
      await tester.tap(find.byKey(Mode2GameScreen.startKey));
      await _pumpFrames(tester);

      final surface = tester.getRect(find.byKey(DrawingCanvas.surfaceKey));
      final gesture = await tester.startGesture(surface.center);
      await gesture.moveBy(const Offset(40, 25));
      await gesture.up();
      await tester.pump();

      server.endGame();
      await _pumpFrames(tester);
      await _waitForUploads(tester, server);

      expect(client.hasGallery, isFalse);
      expect(client.isUploadWindowOpen, isTrue);
      expect(server.uploads, hasLength(1));
      expect(server.uploadCounts[hostToken], 1);
      final uploaded = server.uploads.single.imagePng;
      final bytes = uploaded.buffer.asUint8List(
        uploaded.offsetInBytes,
        uploaded.lengthInBytes,
      );
      expect(bytes.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
      expect(bytes.length, lessThanOrEqualTo(256 * 1024));
      expect(find.text('Drawing uploaded. Waiting for others…'), findsOneWidget);
      expect(find.text('Upload window: 0:05'), findsOneWidget);
      expect(_countdownText(tester), '0:05');
      expect(find.byKey(Mode2GameScreen.retryUploadKey), findsNothing);

      // The canvas is frozen once the deadline passed.
      final frozenGesture = await tester.startGesture(surface.center);
      await frozenGesture.moveBy(const Offset(20, 20));
      await frozenGesture.up();
      await tester.pump();

      // The window closes and the server starts scoring.
      server.emitScoringStarted();
      await _pumpFrames(tester);
      expect(find.byKey(Mode2GameScreen.scoringKey), findsOneWidget);
      expect(find.text('Scoring drawings…'), findsOneWidget);
      expect(find.byKey(Mode2GameScreen.uploadStatusKey), findsNothing);
      expect(server.uploads, hasLength(1), reason: 'one upload per round');

      // Gallery arrives sorted lowest first: reveal one card at a time.
      server.emitGallery([
        _entry(guestId, 'Guest', 0, noSubmission: true),
        _entry(hostId, 'Host', 78),
      ]);
      await _pumpFrames(tester);
      expect(find.byKey(Mode2GameScreen.galleryKey), findsOneWidget);
      expect(find.text('Gallery for “moon”'), findsOneWidget);
      expect(find.byKey(Mode2GameScreen.galleryEntryKey(0)), findsOneWidget);
      expect(find.byKey(Mode2GameScreen.galleryEntryKey(1)), findsNothing);
      expect(find.byKey(Mode2GameScreen.galleryNoSubmissionKey(0)), findsOneWidget);
      expect(find.text('no submission'), findsOneWidget);
      expect(find.text('Guest'), findsOneWidget);
      expect(find.text('0/100'), findsOneWidget);

      await tester.pump(Mode2GameScreen.revealInterval);
      await _pumpFrames(tester);
      expect(find.byKey(Mode2GameScreen.galleryEntryKey(1)), findsOneWidget);
      expect(find.byKey(Mode2GameScreen.galleryImageKey(1)), findsOneWidget);
      expect(find.text('Host'), findsOneWidget);
      expect(find.text('78/100'), findsOneWidget);
      expect(find.text('Lowest score first'), findsOneWidget);

      // The reveal timer stops once every entry is shown.
      await tester.pump(Mode2GameScreen.revealInterval * 2);
      await _pumpFrames(tester);
      expect(find.byKey(Mode2GameScreen.galleryEntryKey(1)), findsOneWidget);
    },
  );

  testWidgets(
    'a failed upload shows the server error and retry uploads once the network recovers',
    (tester) async {
      final server = Mode2FakeServer();
      await _pumpScreen(tester, server);
      await tester.tap(find.byKey(Mode2GameScreen.startKey));
      await _pumpFrames(tester);

      server.errorToThrow = RoomException(
        error: RoomErrorCode.rateLimited,
        message: 'Slow down.',
      );
      server.endGame();
      await _pumpFrames(tester);
      await _waitForUploads(tester, server);

      expect(server.uploads, hasLength(1));
      expect(find.text('Upload failed: Slow down.'), findsOneWidget);
      expect(find.byKey(Mode2GameScreen.retryUploadKey), findsOneWidget);

      await tester.tap(find.byKey(Mode2GameScreen.retryUploadKey));
      await _pumpFrames(tester);
      await _waitForUploads(tester, server, count: 2);
      expect(server.uploads, hasLength(2));
      expect(find.text('Drawing uploaded. Waiting for others…'), findsOneWidget);
      expect(find.byKey(Mode2GameScreen.retryUploadKey), findsNothing);
      expect(find.text('Upload failed: Slow down.'), findsNothing);
    },
  );

  testWidgets(
    'reconnecting into the upload window exports and uploads the current canvas state',
    (tester) async {
      final server = Mode2FakeServer();
      server.word = 'moon';
      server.serverNowMs += 61000;
      server.uploadWindowEndsAtMs = server.serverNowMs + 5000;
      server.room = server.room.copyWith(
        phase: RoomPhase.finished,
        uploadWindowEndsAtServerTimeMs: server.uploadWindowEndsAtMs,
      );

      final client = await _pumpScreen(tester, server);
      await _waitForUploads(tester, server);

      expect(client.isUploadWindowOpen, isTrue);
      expect(server.uploads, hasLength(1));
      expect(find.text('Drawing uploaded. Waiting for others…'), findsOneWidget);
      expect(find.byKey(Mode2GameScreen.uploadStatusKey), findsOneWidget);
    },
  );

  testWidgets(
    'leaving shows the left state and closes the room stream',
    (tester) async {
      final server = Mode2FakeServer()..emitLeaveOnTransportLeave = true;
      final client = await _pumpScreen(tester, server);
      await tester.tap(find.byKey(Mode2GameScreen.leaveKey));
      await _pumpFrames(tester);
      expect(server.actions, contains('leave'));
      expect(find.text('You left the room.'), findsOneWidget);
      expect(find.byKey(Mode2GameScreen.leaveKey), findsNothing);
      expect(client.hasLeft, isTrue);
      expect(client.room, isNull);
      expect(client.status, RoomConnectionStatus.closed);
    },
  );
}
