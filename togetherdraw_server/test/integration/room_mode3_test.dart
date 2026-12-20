// ignore_for_file: implementation_imports
import 'dart:async';

import 'package:serverpod/serverpod.dart' show MessageScope, Serverpod;
import 'package:test/test.dart';
import 'package:togetherdraw_server/src/generated/protocol.dart';
import 'package:togetherdraw_server/src/rooms/room_rules.dart';
import 'package:togetherdraw_server/src/rooms/room_service.dart';
import 'package:togetherdraw_server/src/round/word_list.dart';

import '../support/test_support.dart';
import 'test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod('Given the Mode 3 pick-and-guess endpoints', (
    sessionBuilder,
    endpoints,
  ) {
    setUp(RoomService.instance.reset);
    tearDown(RoomService.instance.reset);

    test(
      'concurrent guesses from one player are rate-limited at the endpoint',
      () async {
        final original = RoomService.instance;
        final clock = FakeClock();
        final service = buildService(
          clock: clock,
          wordRandom: ScriptedRandom([
            roundWords.indexOf('banana'),
            0,
            0,
            ...List<int>.filled(20, 0),
          ]),
          turnRandom: ScriptedRandom([1, ...List<int>.filled(20, 1)]),
        );
        RoomService.instance = service;
        addTearDown(() {
          service.reset();
          RoomService.instance = original;
          original.reset();
        });

        final host = await endpoints.room.createRoom(
          sessionBuilder,
          'Host',
          GameMode.pickAndGuess,
          60,
        );
        final guest = await endpoints.room.joinRoom(
          sessionBuilder,
          host.room.code,
          'Guest',
        );
        await endpoints.room.startGame(
          sessionBuilder,
          host.room.code,
          host.playerToken,
        );
        await endpoints.room.choosePickWord(
          sessionBuilder,
          host.room.code,
          host.playerToken,
          'banana',
        );

        Future<bool?> submit(String guess) async {
          try {
            return await endpoints.room.submitGuess(
              sessionBuilder,
              host.room.code,
              guest.playerToken,
              guess,
            );
          } on RoomException catch (error) {
            expect(error.error, RoomErrorCode.rateLimited);
            return null;
          }
        }

        final results = await Future.wait([
          for (var index = 0; index < 12; index++) submit('wrong-$index'),
        ]);
        expect(results.whereType<bool>(), [false]);
        expect(results.where((result) => result == null), hasLength(11));
      },
    );

    test(
      'a correct guess is announced without the guess text and the secret never reaches other watchers before the reveal',
      () async {
        final original = RoomService.instance;
        final clock = FakeClock();
        final service = buildService(
          clock: clock,
          wordRandom: ScriptedRandom([
            roundWords.indexOf('banana'),
            0,
            0,
            ...List<int>.filled(200, 0),
          ]),
          turnRandom: ScriptedRandom([2, 1, ...List<int>.filled(20, 1)]),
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

        final host = await endpoints.room.createRoom(
          sessionBuilder,
          'Host',
          GameMode.pickAndGuess,
          60,
        );
        final guest = await endpoints.room.joinRoom(
          sessionBuilder,
          host.room.code,
          'Guest',
        );
        final third = await endpoints.room.joinRoom(
          sessionBuilder,
          host.room.code,
          'Third',
        );
        final code = host.room.code;

        final hostWatcher = _Watcher(
          endpoints.room.watchRoom(sessionBuilder, code, host.playerToken),
        );
        final guestWatcher = _Watcher(
          endpoints.room.watchRoom(sessionBuilder, code, guest.playerToken),
        );
        final thirdWatcher = _Watcher(
          endpoints.room.watchRoom(sessionBuilder, code, third.playerToken),
        );
        addTearDown(hostWatcher.cancel);
        addTearDown(guestWatcher.cancel);
        addTearDown(thirdWatcher.cancel);
        await hostWatcher.waitForCount(1);
        await guestWatcher.waitForCount(1);
        await thirdWatcher.waitForCount(1);

        await endpoints.room.startGame(
          sessionBuilder,
          code,
          host.playerToken,
        );
        await hostWatcher.waitForCount(3);
        await guestWatcher.waitForCount(3);
        await thirdWatcher.waitForCount(3);

        final started = guestWatcher.events[1] as GameStarted;
        expect(started.word, isNull);
        final choice = guestWatcher.events[2] as PickChoiceStarted;
        expect(choice.turn.drawerPlayerId, host.playerId);
        expect(_payload(choice), isNot(contains('banana')));

        final choices = await endpoints.room.getWordChoices(
          sessionBuilder,
          code,
          host.playerToken,
        );
        expect(choices, hasLength(pickWordChoicesPerTurn));
        expect(choices.toSet(), hasLength(pickWordChoicesPerTurn));
        expect(
          () => endpoints.room.getWordChoices(
            sessionBuilder,
            code,
            guest.playerToken,
          ),
          throwsRoomError(RoomErrorCode.notDrawer),
        );

        await endpoints.room.choosePickWord(
          sessionBuilder,
          code,
          host.playerToken,
          'banana',
        );
        await hostWatcher.waitForCount(4);
        await guestWatcher.waitForCount(4);
        await thirdWatcher.waitForCount(4);
        final chosen = guestWatcher.events[3] as PickWordChosen;
        expect(chosen.autoPicked, isFalse);
        expect(_payload(chosen), isNot(contains('banana')));

        expect(
          await endpoints.room.getDrawerWord(
            sessionBuilder,
            code,
            host.playerToken,
          ),
          'banana',
        );
        expect(
          () => endpoints.room.getDrawerWord(
            sessionBuilder,
            code,
            guest.playerToken,
          ),
          throwsRoomError(RoomErrorCode.notDrawer),
        );

        // The guess is a normalized exact match, so it must be correct.
        expect(
          await endpoints.room.submitGuess(
            sessionBuilder,
            code,
            guest.playerToken,
            '  BANANA!!  ',
          ),
          isTrue,
        );
        await hostWatcher.waitForCount(5);
        await guestWatcher.waitForCount(5);
        await thirdWatcher.waitForCount(5);
        final correct = guestWatcher.events[4];
        expect(correct, isA<PickGuessCorrect>());
        expect((correct as PickGuessCorrect).playerId, guest.playerId);
        expect(correct.nickname, 'Guest');

        // No event delivered to the other players before the reveal contains
        // the secret word or the guess text.
        for (final watcher in [guestWatcher, thirdWatcher]) {
          for (final event in watcher.events) {
            expect(
              _payload(event).toLowerCase(),
              isNot(contains('banana')),
              reason: 'event ${event.runtimeType} leaked the secret',
            );
          }
        }

        // A fresh snapshot for a guesser is viewer-aware too.
        final guestSnapshotWatcher = _Watcher(
          endpoints.room.watchRoom(sessionBuilder, code, guest.playerToken),
        );
        addTearDown(guestSnapshotWatcher.cancel);
        await guestSnapshotWatcher.waitForCount(1);
        final snapshot = guestSnapshotWatcher.events.single as RoomSnapshot;
        expect(snapshot.word, isNull);
        expect(snapshot.wordChoices, isEmpty);
        expect(snapshot.correctPlayerIds, contains(guest.playerId));
        expect(_payload(snapshot).toLowerCase(), isNot(contains('banana')));
        await guestSnapshotWatcher.cancel();

        // Wrong guesses are broadcast as plain text.
        expect(
          await endpoints.room.submitGuess(
            sessionBuilder,
            code,
            third.playerToken,
            'fruit',
          ),
          isFalse,
        );
        await hostWatcher.waitForCount(6);
        await guestWatcher.waitForCount(6);
        await thirdWatcher.waitForCount(6);
        final wrong = thirdWatcher.events[5] as PickGuessWrong;
        expect(wrong.playerId, third.playerId);
        expect(wrong.text, 'fruit');
        for (final watcher in [guestWatcher, thirdWatcher]) {
          for (final event in watcher.events) {
            expect(_payload(event).toLowerCase(), isNot(contains('banana')));
          }
        }

        // Reaching the drawing deadline ends the round and only then reveals
        // the word to everyone.
        clock.advance(const Duration(seconds: 60));
        expect(
          await endpoints.room.getDrawerWord(
            sessionBuilder,
            code,
            host.playerToken,
          ),
          'banana',
        );
        await hostWatcher.waitForCount(7);
        await guestWatcher.waitForCount(7);
        await thirdWatcher.waitForCount(7);
        final ended = guestWatcher.events[6] as PickRoundEnded;
        expect(ended.reason, PickRoundEndReason.timer);
        expect(ended.word, 'banana');
        expect((thirdWatcher.events[6] as PickRoundEnded).word, 'banana');

        await endpoints.room.endRoom(
          sessionBuilder,
          code,
          host.playerToken,
        );
        await hostWatcher.waitForDone();
        await guestWatcher.waitForDone();
        await thirdWatcher.waitForDone();
      },
    );
  });
}

String _payload(RoomEvent event) => event.toString();

class _Watcher {
  _Watcher(Stream<RoomEvent> stream) {
    _subscription = stream.listen(
      events.add,
      onError: (Object error, StackTrace stackTrace) {
        errors.add(error);
        if (!_done.isCompleted) _done.complete();
      },
      onDone: () {
        if (!_done.isCompleted) _done.complete();
      },
    );
  }

  final List<RoomEvent> events = [];
  final List<Object> errors = [];
  late final StreamSubscription<RoomEvent> _subscription;
  final Completer<void> _done = Completer<void>();

  Future<void> waitForCount(
    int count, {
    Duration timeout = const Duration(seconds: 2),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (events.length < count) {
      if (DateTime.now().isAfter(deadline)) {
        fail('Timed out waiting for $count events (have ${events.length}).');
      }
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  Future<void> waitForDone({
    Duration timeout = const Duration(seconds: 2),
  }) async {
    await _done.future.timeout(timeout);
  }

  Future<void> cancel() async {
    await _subscription.cancel();
  }
}
