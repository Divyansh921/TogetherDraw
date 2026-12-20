// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:togetherdraw/game/mode3_game_screen.dart';
import 'package:togetherdraw/game/shared_canvas.dart';
import 'package:togetherdraw/realtime/room_realtime_client.dart';
import 'package:togetherdraw_client/togetherdraw_client.dart';

import 'support/mode3_test_support.dart';

Future<void> _pumpFrames(WidgetTester tester, [int frames = 4]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump();
  }
}

Future<RoomRealtimeClient> _pumpClient(
  WidgetTester tester,
  RoomRealtimeClient client,
) async {
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      home: Mode3GameScreen(client: client),
    ),
  );
  await _pumpFrames(tester, 8);
  return client;
}

Future<RoomRealtimeClient> _pumpScreen(
  WidgetTester tester,
  Mode3FakeServer server, {
  String token = hostToken,
}) async {
  final client = mode3Client(server, token: token);
  addTearDown(client.close);
  return _pumpClient(tester, client);
}

String _countdownText(WidgetTester tester) {
  final text = tester.widget<Text>(
    find.descendant(
      of: find.byKey(Mode3GameScreen.countdownKey),
      matching: find.byType(Text),
    ),
  );
  return text.data!;
}

void main() {
  testWidgets(
    'host lobby sets cycles, starts the game and chooses from three private words; only the drawer sees the chosen word and canvas tools',
    (tester) async {
      final server = Mode3FakeServer();
      final host = await _pumpScreen(tester, server);

      expect(find.byKey(Mode3GameScreen.hostBadgeKey), findsOneWidget);
      expect(find.text('Cycles: 1'), findsOneWidget);
      expect(find.byKey(Mode3GameScreen.cyclesKey), findsOneWidget);
      expect(find.byKey(Mode3GameScreen.startKey), findsOneWidget);
      expect(find.byKey(Mode3GameScreen.leaveKey), findsOneWidget);

      await tester.tap(find.byKey(Mode3GameScreen.cyclesOptionKey(3)));
      await _pumpFrames(tester, 6);
      expect(server.actions, ['setCycles:3']);
      expect(find.text('Cycles: 3'), findsOneWidget);
      expect(host.pickCycles, 3);

      await tester.tap(find.byKey(Mode3GameScreen.startKey));
      await _pumpFrames(tester, 8);
      expect(
        server.actions,
        ['setCycles:3', 'start', 'getWordChoices'],
      );
      expect(host.isPickDrawer, isTrue);
      expect(find.byKey(Mode3GameScreen.choicesKey), findsOneWidget);
      expect(find.byKey(Mode3GameScreen.waitingForChoiceKey), findsNothing);
      for (final word in defaultOfferedWords) {
        expect(find.byKey(Mode3GameScreen.choiceKey(word)), findsOneWidget);
      }
      expect(find.byKey(Mode3GameScreen.drawingHintKey), findsOneWidget);
      expect(find.text('Choose a word'), findsOneWidget);
      expect(_countdownText(tester), '0:15');
      expect(find.byKey(SharedCanvas.surfaceKey), findsNothing);

      await tester.tap(find.byKey(Mode3GameScreen.choiceKey('banana')));
      await _pumpFrames(tester, 8);
      expect(server.actions, contains('choose:banana'));
      expect(server.drawerWordFetches, 1);
      expect(find.byKey(Mode3GameScreen.choicesKey), findsNothing);
      expect(find.byKey(Mode3GameScreen.wordKey), findsOneWidget);
      expect(find.text('banana'), findsOneWidget);
      expect(find.text('Turn 1 · Cycle 1 of 3'), findsOneWidget);
      expect(_countdownText(tester), '1:00');
      expect(find.byKey(SharedCanvas.surfaceKey), findsOneWidget);
      expect(find.byKey(Mode3GameScreen.guessFieldKey), findsNothing);
      expect(find.byKey(Mode3GameScreen.guessSubmitKey), findsNothing);
    },
  );

  testWidgets(
    'guest sees the drawing live, wrong guesses as plain text, a green Correct only for their own correct guess, and the word only at reveal',
    (tester) async {
      final server = Mode3FakeServer(
        players: defaultMode3Players(includeThird: true),
      );
      final guest = await _pumpScreen(tester, server, token: guestToken);
      // Third is connected from the start so they see the same broadcasts.
      final thirdClient = mode3Client(server, token: thirdToken);
      addTearDown(thirdClient.close);
      thirdClient.start();
      await _pumpFrames(tester, 6);

      // Guest lobby: no host controls.
      expect(find.byKey(Mode3GameScreen.hostBadgeKey), findsNothing);
      expect(find.byKey(Mode3GameScreen.startKey), findsNothing);
      expect(find.byKey(Mode3GameScreen.cyclesKey), findsNothing);
      expect(find.byKey(Mode3GameScreen.lobbyWaitingKey), findsOneWidget);

      // Host starts: guest waits while the drawer chooses privately.
      server.startGame();
      await _pumpFrames(tester, 8);
      expect(find.byKey(Mode3GameScreen.waitingForChoiceKey), findsOneWidget);
      expect(find.text('Waiting for Host to choose a word.'), findsOneWidget);
      expect(find.byKey(Mode3GameScreen.choicesKey), findsNothing);
      expect(find.byKey(SharedCanvas.surfaceKey), findsNothing);
      expect(find.textContaining('apple'), findsNothing);
      expect(_countdownText(tester), '0:15');

      // Word chosen: guest sees the live canvas and guess field, never the word.
      server.chooseWord(hostToken, 'apple');
      await _pumpFrames(tester, 8);
      expect(find.byKey(SharedCanvas.surfaceKey), findsOneWidget);
      expect(find.byKey(Mode3GameScreen.drawingHintKey), findsOneWidget);
      expect(find.text('Draw & guess'), findsOneWidget);
      expect(find.byKey(Mode3GameScreen.wordKey), findsNothing);
      expect(find.byKey(Mode3GameScreen.guessFieldKey), findsOneWidget);
      expect(find.byKey(Mode3GameScreen.guessSubmitKey), findsOneWidget);
      expect(_countdownText(tester), '1:00');
      expect(guest.canGuess, isTrue);
      expect(guest.word, isNull);
      expect(find.textContaining('apple'), findsNothing);

      // A wrong guess is shown as plain text and clears the field.
      await tester.enterText(
        find.byKey(Mode3GameScreen.guessFieldKey),
        'orange',
      );
      await tester.tap(find.byKey(Mode3GameScreen.guessSubmitKey));
      await _pumpFrames(tester, 8);
      expect(server.actions, ['guess:orange']);
      expect(find.byKey(Mode3GameScreen.wrongGuessesKey), findsOneWidget);
      expect(find.text('Guest: orange'), findsOneWidget);
      expect(guest.wrongGuesses.map((g) => g.text), ['orange']);
      expect(
        tester
            .widget<TextField>(find.byKey(Mode3GameScreen.guessFieldKey))
            .controller!
            .text,
        isEmpty,
      );
      expect(guest.hasGuessedCorrectly, isFalse);

      // Normalized correct guess: green Correct only here, no guess text.
      await tester.enterText(
        find.byKey(Mode3GameScreen.guessFieldKey),
        '  APPLE! ',
      );
      await tester.tap(find.byKey(Mode3GameScreen.guessSubmitKey));
      await _pumpFrames(tester, 8);
      expect(server.actions.last, 'guess:  APPLE! ');
      expect(guest.hasGuessedCorrectly, isTrue);
      expect(guest.canGuess, isFalse);
      expect(find.byKey(Mode3GameScreen.correctStatusKey), findsOneWidget);
      expect(find.text('Correct'), findsOneWidget);
      expect(find.byKey(Mode3GameScreen.guessFieldKey), findsNothing);
      expect(find.byKey(Mode3GameScreen.guessSubmitKey), findsNothing);
      final correctBox = tester.widget<Container>(
        find.byKey(Mode3GameScreen.correctStatusKey),
      );
      expect(
        (correctBox.decoration! as BoxDecoration).color,
        Colors.green.shade600,
      );
      expect(find.byKey(Mode3GameScreen.guessedListKey), findsNothing);
      expect(find.textContaining('apple'), findsNothing);
      expect(find.textContaining('APPLE'), findsNothing);
      expect(find.text('Guest: orange'), findsOneWidget);
      expect(guest.word, isNull);
      expect(guest.isPickReveal, isFalse);

      // Third player still sees only "Guest guessed it", keeps their guess
      // field, and never sees the word, the guess text or green Correct.
      final third = await _pumpClient(tester, thirdClient);
      expect(find.byKey(Mode3GameScreen.guessFieldKey), findsOneWidget);
      expect(find.byKey(Mode3GameScreen.guessSubmitKey), findsOneWidget);
      expect(find.byKey(Mode3GameScreen.correctStatusKey), findsNothing);
      expect(find.text('Correct'), findsNothing);
      expect(find.byKey(Mode3GameScreen.guessedListKey), findsOneWidget);
      expect(
        find.byKey(Mode3GameScreen.guessedEntryKey(guestId)),
        findsOneWidget,
      );
      expect(find.text('Guest guessed it'), findsOneWidget);
      expect(find.textContaining('apple'), findsNothing);
      expect(find.textContaining('APPLE'), findsNothing);
      expect(find.text('Guest: orange'), findsOneWidget);
      expect(third.hasGuessedCorrectly, isFalse);
      expect(third.canGuess, isTrue);
      expect(third.word, isNull);
      expect(
        tester
            .widget<TextField>(find.byKey(Mode3GameScreen.guessFieldKey))
            .enabled,
        isTrue,
      );
      expect(
        tester
            .widget<FilledButton>(find.byKey(Mode3GameScreen.guessSubmitKey))
            .onPressed,
        isNotNull,
      );

      // Third guesses correctly: everyone guessed, the word is revealed to
      // all and the scores from the server are shown.
      await tester.enterText(
        find.byKey(Mode3GameScreen.guessFieldKey),
        'apple',
      );
      await tester.tap(find.byKey(Mode3GameScreen.guessSubmitKey));
      await _pumpFrames(tester, 8);
      expect(find.byKey(Mode3GameScreen.revealKey), findsOneWidget);
      expect(find.text('Round over'), findsOneWidget);
      expect(find.text('The word was'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(Mode3GameScreen.revealWordKey)).data,
        'apple',
      );
      expect(third.word, 'apple');
      expect(third.isPickReveal, isTrue);
      expect(find.byKey(Mode3GameScreen.guessFieldKey), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(Mode3GameScreen.scoreEntryKey(hostId)),
          matching: find.text('100'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(Mode3GameScreen.scoreEntryKey(guestId)),
          matching: find.text('80'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(Mode3GameScreen.scoreEntryKey(thirdId)),
          matching: find.text('80'),
        ),
        findsOneWidget,
      );
      expect(find.text('Guest guessed it'), findsOneWidget);
      expect(find.text('Third guessed it'), findsNothing);

      // Switching to the guest's screen after reveal: the word is now public.
      final guestAgain = await _pumpScreen(tester, server, token: guestToken);
      expect(find.byKey(Mode3GameScreen.revealKey), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(Mode3GameScreen.revealWordKey)).data,
        'apple',
      );
      expect(guestAgain.word, 'apple');

      server.finishGame();
      await _pumpFrames(tester, 8);
      expect(find.byKey(Mode3GameScreen.finishedKey), findsOneWidget);
      expect(find.text('Game over'), findsOneWidget);
      expect(find.text('Last word: apple'), findsOneWidget);
      expect(
        find.byKey(Mode3GameScreen.scoreEntryKey(hostId)),
        findsOneWidget,
      );
      expect(guestAgain.isPickGameFinished, isTrue);
    },
  );

  testWidgets(
    'drawer draws live on the server canvas, sees wrong guesses, and has no guess field or secret word leak to guessers',
    (tester) async {
      final server = Mode3FakeServer(
        players: defaultMode3Players(includeThird: true),
      );
      final host = await _pumpScreen(tester, server);

      await tester.tap(find.byKey(Mode3GameScreen.startKey));
      await _pumpFrames(tester, 8);
      await tester.tap(find.byKey(Mode3GameScreen.choiceKey('banana')));
      await _pumpFrames(tester, 8);

      expect(find.byKey(Mode3GameScreen.wordKey), findsOneWidget);
      expect(find.text('banana'), findsOneWidget);
      expect(find.byKey(Mode3GameScreen.guessFieldKey), findsNothing);
      expect(find.byKey(Mode3GameScreen.guessSubmitKey), findsNothing);
      expect(
        find.text('Your drawing is shown live to the guessers.'),
        findsOneWidget,
      );
      expect(find.byKey(SharedCanvas.surfaceKey), findsOneWidget);

      final surface = tester.getRect(find.byKey(SharedCanvas.surfaceKey));
      final gesture = await tester.startGesture(surface.center);
      await tester.pump();
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump(const Duration(milliseconds: 60));
      expect(server.submittedBatches, hasLength(1));
      final first = server.submittedBatches.first;
      expect(first.isFirst, isTrue);
      expect(first.isFinal, isFalse);
      expect(first.tool, StrokeTool.pen);
      expect(first.strokeId, startsWith('local-'));
      expect(first.points, hasLength(2));
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 60));
      await _pumpFrames(tester, 8);
      expect(server.submittedBatches.length, greaterThanOrEqualTo(2));
      expect(server.submittedBatches.last.isFinal, isTrue);
      expect(host.strokes, hasLength(1));
      expect(host.strokes.single.playerId, hostId);

      // A guesser's wrong guess is broadcast to the drawer's panel too.
      expect(server.submitGuess(guestToken, 'plain'), isFalse);
      await _pumpFrames(tester, 8);
      expect(find.byKey(Mode3GameScreen.wrongGuessesKey), findsOneWidget);
      expect(find.text('Guest: plain'), findsOneWidget);
      expect(find.textContaining('banana'), findsOneWidget);

      // Round ends: the drawer's word is revealed with the server scores.
      server.endRound();
      await _pumpFrames(tester, 8);
      expect(find.byKey(Mode3GameScreen.revealKey), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(Mode3GameScreen.revealWordKey)).data,
        'banana',
      );
      expect(find.byKey(Mode3GameScreen.guessFieldKey), findsNothing);
    },
  );

  testWidgets(
    'guess field caps input at 200 characters and server rejections keep the typed guess and show a message',
    (tester) async {
      final server = Mode3FakeServer(
        players: defaultMode3Players(includeThird: true),
      );
      server.startGame();
      server.chooseWord(hostToken, 'apple');
      final guest = await _pumpScreen(tester, server, token: guestToken);

      expect(find.byKey(Mode3GameScreen.guessFieldKey), findsOneWidget);

      server.guessErrorToThrow = RoomException(
        error: RoomErrorCode.rateLimited,
        message: 'Wait a second before guessing again.',
      );
      await tester.enterText(
        find.byKey(Mode3GameScreen.guessFieldKey),
        'wrong',
      );
      await tester.tap(find.byKey(Mode3GameScreen.guessSubmitKey));
      await _pumpFrames(tester, 8);
      expect(find.text('Wait a second before guessing again.'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(Mode3GameScreen.guessFieldKey))
            .controller!
            .text,
        'wrong',
      );
      expect(guest.wrongGuesses, isEmpty);
      expect(guest.hasGuessedCorrectly, isFalse);

      await tester.enterText(
        find.byKey(Mode3GameScreen.guessFieldKey),
        'a' * 250,
      );
      await tester.pump();
      expect(
        tester
            .widget<TextField>(find.byKey(Mode3GameScreen.guessFieldKey))
            .controller!
            .text
            .length,
        200,
      );
    },
  );

  testWidgets(
    'server lobby rejections show a snackbar and leave the host in the lobby',
    (
      tester,
    ) async {
      final server = Mode3FakeServer();
      final host = await _pumpScreen(tester, server);

      server.errorToThrow = RoomException(
        error: RoomErrorCode.notEnoughPlayers,
        message: 'Pick-and-guess needs at least two players.',
      );
      await tester.tap(find.byKey(Mode3GameScreen.startKey));
      await _pumpFrames(tester, 8);
      expect(
        find.text('Pick-and-guess needs at least two players.'),
        findsOneWidget,
      );
      expect(find.byKey(Mode3GameScreen.startKey), findsOneWidget);
      expect(host.room!.phase, RoomPhase.lobby);
      expect(server.actions, ['start']);

      await tester.tap(find.byKey(Mode3GameScreen.startKey));
      await _pumpFrames(tester, 8);
      expect(host.pickStage, PickAndGuessStage.choosing);
      expect(find.byKey(Mode3GameScreen.choicesKey), findsOneWidget);
    },
  );

  testWidgets('leaving shows the left state and closes the room stream', (
    tester,
  ) async {
    final server = Mode3FakeServer()..emitLeaveOnTransportLeave = true;
    final host = await _pumpScreen(tester, server);

    await tester.tap(find.byKey(Mode3GameScreen.leaveKey));
    await _pumpFrames(tester, 8);
    expect(server.actions, contains('leave'));
    expect(find.text('You left the room.'), findsOneWidget);
    expect(find.byKey(Mode3GameScreen.leaveKey), findsNothing);
    expect(host.hasLeft, isTrue);
    expect(host.room, isNull);
    expect(host.status, RoomConnectionStatus.closed);
  });
}
