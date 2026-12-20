import 'package:flutter_test/flutter_test.dart';
import 'package:togetherdraw/realtime/room_realtime_client.dart';
import 'package:togetherdraw_client/togetherdraw_client.dart';

import 'support/mode3_test_support.dart';

Future<void> _flush() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<RoomRealtimeClient> _connected(
  Mode3FakeServer server, {
  String token = hostToken,
}) async {
  final client = mode3Client(server, token: token);
  addTearDown(client.close);
  client.start();
  await _flush();
  expect(client.status, RoomConnectionStatus.connected);
  return client;
}

void main() {
  test('host changes the pick-and-guess cycles in the lobby', () async {
    final server = Mode3FakeServer(totalCycles: 2);
    final host = await _connected(server);
    final guest = await _connected(server, token: guestToken);

    expect(host.isPickAndGuessMode, isTrue);
    expect(host.pickCycles, 2);
    expect(host.pickStage, isNull);
    expect(host.wordChoices, isEmpty);
    expect(host.scores, isEmpty);

    await host.setPickAndGuessCycles(3);
    await _flush();

    expect(server.actions, ['setCycles:3']);
    expect(host.pickCycles, 3);
    expect(host.room!.pickAndGuessCycles, 3);
    expect(guest.pickCycles, 3);
  });

  test(
    'only the drawer fetches the three private choices, and the chosen word reaches only the drawer until reveal',
    () async {
      final server = Mode3FakeServer(
        players: defaultMode3Players(includeThird: true),
      );
      final host = await _connected(server);
      final guest = await _connected(server, token: guestToken);
      final third = await _connected(server, token: thirdToken);

      await host.startGame();
      await _flush();

      // Choosing stage: 15 s window, three choices for the drawer only.
      expect(host.isPickDrawer, isTrue);
      expect(host.isChoosingPickWord, isTrue);
      expect(host.pickStage, PickAndGuessStage.choosing);
      expect(host.wordChoices, defaultOfferedWords);
      expect(host.word, isNull);
      expect(host.remainingMs, 15000);
      expect(host.isPlaying, isTrue);
      expect(host.canGuess, isFalse);

      for (final guesser in [guest, third]) {
        expect(guesser.isPickDrawer, isFalse);
        expect(guesser.pickStage, PickAndGuessStage.choosing);
        expect(guesser.wordChoices, isEmpty);
        expect(guesser.word, isNull);
        expect(guesser.remainingMs, 15000);
        expect(guesser.canGuess, isFalse);
      }
      expect(server.actions, ['start', 'getWordChoices']);
      expect(server.wordChoiceFetches, 1);

      await host.choosePickWord('banana');
      await _flush();

      // Drawing stage: the drawer fetches the chosen word privately; guessers
      // stay at null and get the drawing countdown.
      expect(
        server.actions,
        ['start', 'getWordChoices', 'choose:banana', 'getDrawerWord'],
      );
      expect(server.drawerWordFetches, 1);
      expect(host.isDrawingPickRound, isTrue);
      expect(host.word, 'banana');
      expect(host.wordChoices, isEmpty);
      expect(host.remainingMs, 60000);
      expect(host.canGuess, isFalse);
      for (final guesser in [guest, third]) {
        expect(guesser.pickStage, PickAndGuessStage.drawing);
        expect(guesser.isPickDrawer, isFalse);
        expect(guesser.word, isNull);
        expect(guesser.wordChoices, isEmpty);
        expect(guesser.remainingMs, 60000);
        expect(guesser.canGuess, isTrue);
        expect(guesser.hasGuessedCorrectly, isFalse);
      }

      // Wrong guess: broadcast to everyone as plain text.
      expect(await guest.submitGuess('orange'), isFalse);
      await _flush();
      for (final client in [host, guest, third]) {
        expect(client.wrongGuesses.map((g) => g.text), ['orange']);
        expect(client.wrongGuesses.single.nickname, 'Guest');
        expect(client.hasGuessedCorrectly, isFalse);
      }

      // Correct guess (normalized): only Guest is marked correct; no guess
      // text, secret or correct-guess text is exposed to anyone.
      expect(await guest.submitGuess('  BANANA! '), isTrue);
      await _flush();
      expect(server.actions.last, 'guess:  BANANA! ');
      expect(guest.hasGuessedCorrectly, isTrue);
      expect(guest.canGuess, isFalse);
      expect(guest.correctPlayerIds, [guestId]);
      expect(host.hasGuessedCorrectly, isFalse);
      expect(third.hasGuessedCorrectly, isFalse);
      expect(third.canGuess, isTrue);
      for (final client in [guest, third]) {
        expect(client.pickStage, PickAndGuessStage.drawing);
        expect(client.word, isNull);
        expect(client.isPickReveal, isFalse);
        expect(
          client.wrongGuesses.map((g) => g.text),
          ['orange'],
          reason: 'the correct guess must never enter wrongGuesses',
        );
      }
      // The server never broadcast the correct guess text; Guest's client
      // only ever saw the boolean result plus PickGuessCorrect.
      expect(server.correctPlayerIds, [guestId]);

      // Third guesses correctly: everyone active guessed, so the round ends
      // and the word is revealed to all.
      expect(await third.submitGuess('banana'), isTrue);
      await _flush();
      for (final client in [host, guest, third]) {
        expect(client.pickStage, PickAndGuessStage.reveal);
        expect(client.isPickReveal, isTrue);
        expect(client.word, 'banana');
        expect(client.canGuess, isFalse);
        expect(client.remainingMs, 5000);
        expect(
          client.correctPlayerIds,
          unorderedEquals([guestId, thirdId]),
        );
      }
      expect(guest.hasGuessedCorrectly, isTrue);
      expect(third.hasGuessedCorrectly, isTrue);
      expect(host.hasGuessedCorrectly, isFalse);
      final scores = {
        for (final entry in host.scores) entry.playerId: entry.score,
      };
      expect(scores[hostId], 100, reason: 'drawer earns 50 per correct guess');
      expect(scores[guestId], 80);
      expect(scores[thirdId], 80);
      expect(guest.scores.map((s) => s.nickname), ['Host', 'Guest', 'Third']);
    },
  );

  test(
    'auto-picked word reaches only the drawer through the private endpoint, then reveal, next turn and game over',
    () async {
      final server = Mode3FakeServer();
      final host = await _connected(server);
      final guest = await _connected(server, token: guestToken);

      await host.startGame();
      await _flush();
      expect(host.wordChoices, defaultOfferedWords);

      // The 15 s choice window expires: the server auto-picks and broadcasts
      // only PickWordChosen (no word). The drawer fetches it privately.
      server.autoPickWord(word: 'cherry');
      await _flush();
      expect(server.drawerWordFetches, 1);
      expect(host.isDrawingPickRound, isTrue);
      expect(host.word, 'cherry');
      expect(host.wordChoices, isEmpty);
      expect(guest.pickStage, PickAndGuessStage.drawing);
      expect(guest.word, isNull);
      expect(guest.wordChoices, isEmpty);
      expect(guest.canGuess, isTrue);
      expect(guest.wrongGuesses, isEmpty);

      // The only guesser is correct, so the round ends immediately.
      expect(await guest.submitGuess('cherry'), isTrue);
      await _flush();
      expect(guest.hasGuessedCorrectly, isTrue);
      expect(host.word, 'cherry');
      expect(guest.word, 'cherry');
      expect(host.isPickReveal, isTrue);
      expect(
        host.scores.map((s) => (s.nickname, s.score)),
        [('Host', 50), ('Guest', 80)],
      );

      // Reveal ends: the next drawer in the fixed shuffled order is Guest.
      server.nextTurn(offeredWords: const ['river', 'pencil', 'tiger']);
      await _flush();
      expect(host.pickStage, PickAndGuessStage.choosing);
      expect(host.isPickDrawer, isFalse);
      expect(guest.isPickDrawer, isTrue);
      expect(guest.wordChoices, ['river', 'pencil', 'tiger']);
      expect(host.word, isNull);
      expect(guest.word, isNull);
      expect(host.correctPlayerIds, isEmpty);
      expect(guest.correctPlayerIds, isEmpty);
      expect(guest.wrongGuesses, isEmpty);
      expect(host.remainingMs, 15000);
      expect(host.pickTurn!.turnNumber, 2);
      // Scores survive into the next turn.
      expect(
        host.scores.map((s) => s.score),
        [50, 80],
      );

      await guest.choosePickWord('pencil');
      await _flush();
      expect(guest.word, 'pencil');
      expect(host.word, isNull);
      expect(host.canGuess, isTrue);
      await expectLater(
        guest.submitGuess('pencil'),
        throwsA(
          isA<RoomException>().having(
            (e) => e.error,
            'error',
            RoomErrorCode.cannotGuess,
          ),
        ),
      );
      await _flush();
      expect(
        host.wrongGuesses,
        isEmpty,
        reason: 'drawer guesses never broadcast',
      );

      expect(await host.submitGuess('PENCIL'), isTrue);
      await _flush();
      // Both cycles/turns are done only after the reveal timer; finish.
      expect(host.word, 'pencil');
      server.nextTurn();
      await _flush();
      for (final client in [host, guest]) {
        expect(client.pickStage, PickAndGuessStage.finished);
        expect(client.isPickGameFinished, isTrue);
        expect(client.room!.phase, RoomPhase.finished);
        expect(client.isPickReveal, isFalse);
        expect(client.canGuess, isFalse);
        expect(client.remainingMs, 0);
        expect(client.word, 'pencil');
        expect(
          client.scores.map((s) => (s.nickname, s.score)),
          [('Host', 130), ('Guest', 130)],
        );
      }
    },
  );

  test(
    'drawer cannot guess in the client state machine and wrong guess errors surface to the caller',
    () async {
      final server = Mode3FakeServer();
      final host = await _connected(server);

      await host.startGame();
      await _flush();
      await host.choosePickWord('apple');
      await _flush();
      expect(host.isDrawingPickRound, isTrue);
      expect(host.canGuess, isFalse);

      await expectLater(
        host.submitGuess('apple'),
        throwsA(
          isA<RoomException>()
              .having((e) => e.error, 'error', RoomErrorCode.cannotGuess)
              .having(
                (e) => e.message,
                'message',
                'The drawer cannot guess their own word.',
              ),
        ),
      );
    },
  );

  test(
    'other players records the correct guesser without exposing the word',
    () async {
      final server = Mode3FakeServer(
        players: defaultMode3Players(includeThird: true),
      );
      final host = await _connected(server);
      final guest = await _connected(server, token: guestToken);

      await host.startGame();
      await _flush();
      await host.choosePickWord('apple');
      await _flush();

      server.emitOtherGuessCorrect(guestId);
      await _flush();

      expect(guest.hasGuessedCorrectly, isTrue);
      expect(guest.canGuess, isFalse);
      expect(host.hasGuessedCorrectly, isFalse);
      expect(host.canGuess, isFalse, reason: 'Host is the drawer');
      expect(host.correctPlayerIds, [guestId]);
      expect(host.word, 'apple', reason: 'Host is the drawer');
      expect(guest.word, isNull);
      expect(host.isPickReveal, isFalse);
      // A third player would still be able to guess; the drawer never can.
      expect(
        host.canGuess,
        isFalse,
      );
    },
  );

  test(
    'reconnecting during choosing or drawing recovers viewer-aware state, and the drawer fetches private data when the snapshot omits it',
    () async {
      final server = Mode3FakeServer()..omitPrivateSnapshotData = true;
      final host = await _connected(server);
      final guest = await _connected(server, token: guestToken);

      await host.startGame();
      await _flush();
      expect(host.wordChoices, defaultOfferedWords);
      expect(guest.wordChoices, isEmpty);
      final choicesBefore = server.wordChoiceFetches;

      // Drop the connection while still choosing. The fresh snapshot omits
      // private data, so only the drawer refetches the choices.
      server.disconnectAll();
      await _flush();
      await _flush();
      expect(host.status, RoomConnectionStatus.connected);
      expect(guest.status, RoomConnectionStatus.connected);
      expect(host.wordChoices, defaultOfferedWords);
      expect(server.wordChoiceFetches, choicesBefore + 1);
      expect(guest.wordChoices, isEmpty);

      await host.choosePickWord('cherry');
      await _flush();
      expect(server.secretWord, 'cherry');
      await expectLater(
        host.choosePickWord('apple'),
        throwsA(
          isA<RoomException>().having(
            (e) => e.error,
            'error',
            RoomErrorCode.choiceClosed,
          ),
        ),
      );
      expect(server.secretWord, 'cherry');
      expect(guest.word, isNull);

      final wordFetchesBefore = server.drawerWordFetches;
      server.disconnectAll();
      await _flush();
      await _flush();
      expect(host.status, RoomConnectionStatus.connected);
      expect(guest.status, RoomConnectionStatus.connected);
      expect(host.word, 'cherry');
      expect(server.drawerWordFetches, wordFetchesBefore + 1);
      expect(guest.word, isNull);
      expect(guest.canGuess, isTrue);
      expect(host.canGuess, isFalse);
    },
  );

  test(
    'finished snapshot exposes final scores and the last revealed word',
    () async {
      final server = Mode3FakeServer();
      server.startGame(offeredWords: const ['apple', 'banana', 'cherry']);
      server.chooseWord(hostToken, 'apple');
      server.submitGuess(guestToken, 'apple');
      server.finishGame();

      final guest = await _connected(server, token: guestToken);
      expect(guest.isPickGameFinished, isTrue);
      expect(guest.pickStage, PickAndGuessStage.finished);
      expect(guest.word, 'apple');
      expect(guest.remainingMs, 0);
      expect(guest.correctPlayerIds, isEmpty);
      expect(
        guest.scores.map((s) => (s.nickname, s.score)),
        [('Host', 50), ('Guest', 80)],
      );
    },
  );

  test('guesses are rejected outside a drawing round', () async {
    final server = Mode3FakeServer();
    final guest = await _connected(server, token: guestToken);

    // Lobby: no guess possible.
    expect(guest.canGuess, isFalse);
    await expectLater(
      guest.submitGuess('apple'),
      throwsA(
        isA<RoomException>().having(
          (e) => e.error,
          'error',
          RoomErrorCode.roundClosed,
        ),
      ),
    );
  });
}
