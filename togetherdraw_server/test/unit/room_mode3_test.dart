import 'dart:convert';

import 'package:serverpod/serverpod.dart' show UuidValue;
import 'package:test/test.dart';
import 'package:togetherdraw_server/src/generated/protocol.dart';
import 'package:togetherdraw_server/src/rooms/room_rules.dart';
import 'package:togetherdraw_server/src/rooms/room_service.dart';
import 'package:togetherdraw_server/src/round/guess_normalizer.dart';
import 'package:togetherdraw_server/src/round/pick_and_guess_scoring.dart';
import 'package:togetherdraw_server/src/round/profanity_filter.dart';
import 'package:togetherdraw_server/src/round/word_list.dart';

import '../support/test_support.dart';

const _guestIp = '10.0.0.2';
const _thirdIp = '10.0.0.3';

class _Harness {
  _Harness({
    List<int>? wordScript,
    List<int>? turnScript,
    bool enableTimers = false,
  }) : clock = FakeClock(),
       publisher = RecordingPublisher() {
    service = buildService(
      clock: clock,
      wordRandom: ScriptedRandom([
        ...?wordScript,
        ...List<int>.filled(1000, 0),
      ]),
      turnRandom: ScriptedRandom([
        ...?turnScript,
        ...List<int>.filled(64, 1),
      ]),
      eventPublisher: publisher.call,
      enableTimers: enableTimers,
    );
    addTearDown(service.reset);
  }

  final FakeClock clock;
  final RecordingPublisher publisher;
  late final RoomService service;

  List<RoomEvent> get events => publisher.events;

  RoomSession createHost({
    GameMode mode = GameMode.pickAndGuess,
    int durationSeconds = 60,
  }) => service.createRoom(
    nickname: 'Host',
    mode: mode,
    durationSeconds: durationSeconds,
  );

  RoomSession join(
    RoomSession any,
    String nickname, {
    String ip = _guestIp,
  }) => service.joinRoom(
    code: any.room.code,
    nickname: nickname,
    clientIp: ip,
  );

  Room start(RoomSession any) =>
      service.startGame(code: any.room.code, token: any.playerToken);

  RoomSnapshot snapshot(RoomSession any) =>
      service.beginWatch(code: any.room.code, token: any.playerToken).snapshot;

  void advance(Duration duration, RoomSession any) {
    clock.advance(duration);
    snapshot(any);
  }

  void choose(RoomSession drawer, String word) {
    service.choosePickWord(
      code: drawer.room.code,
      token: drawer.playerToken,
      word: word,
    );
  }

  bool guess(RoomSession player, String guess) => service.submitGuess(
    code: player.room.code,
    token: player.playerToken,
    guess: guess,
  );

  void leave(RoomSession player) {
    service.leaveRoom(code: player.room.code, token: player.playerToken);
  }

  T last<T extends RoomEvent>() => events.whereType<T>().last;

  List<RoomEvent> since(int index) => events.sublist(index);

  int get eventCount => events.length;
}

String _json(Object? value) => jsonEncode(value);

List<String> _eventPayloads(Iterable<RoomEvent> events) => [
  for (final event in events) event.toString(),
];

StrokeBatchInput _stroke(String id) => StrokeBatchInput(
  strokeId: id,
  tool: StrokeTool.pen,
  width: 0.01,
  points: [StrokePoint(x: 0.1, y: 0.2), StrokePoint(x: 0.4, y: 0.5)],
  isFirst: true,
  isFinal: true,
);

void main() {
  group('guess normalization', () {
    test(
      'trims, lowercases, strips accents and punctuation, collapses spaces',
      () {
        expect(normalizeGuess('  Café,  AU  LAIT!! '), 'cafe au lait');
        expect(normalizeGuess('Ice-Cream'), 'ice cream');
        expect(normalizeGuess('  HOT   DOG  '), 'hot dog');
        expect(normalizeGuess('Word 2!'), 'word 2');
        expect(normalizeGuess('...'), '');
        expect(normalizeGuess(''), '');
      },
    );

    test('strips combining accents written as separate code points', () {
      expect(normalizeGuess('Cafe\u0301'), 'cafe');
      expect(normalizeGuess('Pie\u0300ces'), 'pieces');
    });

    test(
      'only whole profanity tokens are masked and text is still broadcast',
      () {
        expect(
          maskProfanity('Fuck this SHIT, classy ass!'),
          '**** this ****, classy ass!',
        );
        expect(maskProfanity('assassin class'), 'assassin class');
        expect(
          sanitizeWrongGuess('  shit  ', maxLength: maxGuessLength),
          '****',
        );
        expect(
          sanitizeWrongGuess('a' * 250, maxLength: maxGuessLength),
          'a' * maxGuessLength,
        );
      },
    );
  });

  group('pick-and-guess scoring config', () {
    test('faster guesses are always worth more, from max to min', () {
      expect(
        PickAndGuessScoring.guessPoints(elapsedMs: 0, roundDurationMs: 60000),
        100,
      );
      expect(
        PickAndGuessScoring.guessPoints(
          elapsedMs: 10000,
          roundDurationMs: 60000,
        ),
        87,
      );
      expect(
        PickAndGuessScoring.guessPoints(
          elapsedMs: 20000,
          roundDurationMs: 60000,
        ),
        73,
      );
      expect(
        PickAndGuessScoring.guessPoints(
          elapsedMs: 30000,
          roundDurationMs: 60000,
        ),
        60,
      );
      expect(
        PickAndGuessScoring.guessPoints(
          elapsedMs: 60000,
          roundDurationMs: 60000,
        ),
        20,
      );
      expect(
        PickAndGuessScoring.guessPoints(
          elapsedMs: 99999,
          roundDurationMs: 60000,
        ),
        20,
      );
      expect(
        PickAndGuessScoring.guessPoints(elapsedMs: -5, roundDurationMs: 60000),
        100,
      );
    });

    test('drawer earns points for each correct guesser', () {
      expect(PickAndGuessScoring.drawerPoints(0), 0);
      expect(PickAndGuessScoring.drawerPoints(1), 50);
      expect(PickAndGuessScoring.drawerPoints(3), 150);
      expect(PickAndGuessScoring.drawerPoints(-1), 0);
    });
  });

  group('word list', () {
    test('contains no duplicates and enough words for the largest game', () {
      expect(roundWords.toSet(), hasLength(roundWords.length));
      expect(
        roundWords.length,
        greaterThanOrEqualTo(
          maxPlayersPerRoom * maxPickCycles * pickWordChoicesPerTurn,
        ),
      );
    });
  });

  group('turn order, cycles and private words', () {
    test('start requires two players and rejects invalid cycles', () {
      final harness = _Harness();
      final host = harness.createHost();
      expect(
        () => harness.start(host),
        throwsRoomError(RoomErrorCode.notEnoughPlayers),
      );

      final guest = harness.join(host, 'Guest');
      expect(
        () => harness.service.setPickAndGuessCycles(
          code: host.room.code,
          token: guest.playerToken,
          cycles: 2,
        ),
        throwsRoomError(RoomErrorCode.notHost),
      );
      for (final cycles in [0, 4, -1]) {
        expect(
          () => harness.service.setPickAndGuessCycles(
            code: host.room.code,
            token: host.playerToken,
            cycles: cycles,
          ),
          throwsRoomError(RoomErrorCode.invalidCycles),
        );
      }

      final before = harness.eventCount;
      final room = harness.service.setPickAndGuessCycles(
        code: host.room.code,
        token: host.playerToken,
        cycles: 2,
      );
      expect(room.pickAndGuessCycles, 2);
      expect(harness.events[before], isA<PickCyclesChanged>());
      expect((harness.events[before] as PickCyclesChanged).cycles, 2);

      harness.start(host);
      expect(
        () => harness.service.setPickAndGuessCycles(
          code: host.room.code,
          token: host.playerToken,
          cycles: 1,
        ),
        throwsRoomError(RoomErrorCode.invalidRoomState),
      );
    });

    test('cycles are rejected outside pick-and-guess rooms', () {
      final harness = _Harness();
      final host = harness.createHost(mode: GameMode.sharedCanvas);
      expect(
        () => harness.service.setPickAndGuessCycles(
          code: host.room.code,
          token: host.playerToken,
          cycles: 2,
        ),
        throwsRoomError(RoomErrorCode.invalidRoomState),
      );
    });

    test(
      'only the drawer gets the three words; start and word events carry none',
      () {
        final wordScript = [
          roundWords.indexOf('banana'),
          0,
          0,
        ];
        final harness = _Harness(
          wordScript: wordScript,
          turnScript: const [2, 1],
        );
        final host = harness.createHost();
        final guest = harness.join(host, 'Guest');
        final third = harness.join(host, 'Third', ip: _thirdIp);
        harness.start(host);

        final started = harness.last<GameStarted>();
        expect(started.word, isNull);
        final choice = harness.last<PickChoiceStarted>();
        expect(choice.turn.drawerPlayerId, host.playerId);
        expect(choice.turn.turnOrder, [
          host.playerId,
          guest.playerId,
          third.playerId,
        ]);
        expect(choice.turn.totalCycles, 1);
        expect(choice.turn.turnNumber, 1);
        final choiceJson = _json(choice.toJson());
        for (final word in ['banana', 'apple', 'house']) {
          expect(choiceJson.toLowerCase(), isNot(contains(word)));
        }

        final drawerSnapshot = harness.snapshot(host);
        expect(drawerSnapshot.wordChoices, ['banana', 'apple', 'house']);
        expect(drawerSnapshot.wordChoices.toSet(), hasLength(3));
        expect(drawerSnapshot.word, isNull);
        for (final viewer in [guest, third]) {
          final snapshot = harness.snapshot(viewer);
          expect(snapshot.wordChoices, isEmpty);
          expect(snapshot.word, isNull);
          expect(
            _json(snapshot.toJson()).toLowerCase(),
            isNot(contains('banana')),
          );
        }

        expect(
          harness.service.getWordChoices(
            code: host.room.code,
            token: host.playerToken,
          ),
          ['banana', 'apple', 'house'],
        );
        expect(
          () => harness.service.getWordChoices(
            code: host.room.code,
            token: guest.playerToken,
          ),
          throwsRoomError(RoomErrorCode.notDrawer),
        );
        expect(
          () => harness.service.choosePickWord(
            code: host.room.code,
            token: guest.playerToken,
            word: 'banana',
          ),
          throwsRoomError(RoomErrorCode.notDrawer),
        );
        expect(
          () => harness.service.choosePickWord(
            code: host.room.code,
            token: host.playerToken,
            word: 'kiwi',
          ),
          throwsRoomError(RoomErrorCode.invalidWordChoice),
        );

        final beforeChoice = harness.eventCount;
        harness.choose(host, 'banana');
        final chosen = harness.last<PickWordChosen>();
        expect(chosen.autoPicked, isFalse);
        expect(chosen.turn.stage, PickAndGuessStage.drawing);
        final chosenPayloads = _eventPayloads(harness.since(beforeChoice));
        for (final payload in chosenPayloads) {
          expect(payload.toLowerCase(), isNot(contains('banana')));
        }

        expect(
          harness.service.getDrawerWord(
            code: host.room.code,
            token: host.playerToken,
          ),
          'banana',
        );
        expect(
          () => harness.service.getDrawerWord(
            code: host.room.code,
            token: guest.playerToken,
          ),
          throwsRoomError(RoomErrorCode.notDrawer),
        );
        expect(
          () => harness.service.getWordChoices(
            code: host.room.code,
            token: host.playerToken,
          ),
          throwsRoomError(RoomErrorCode.choiceClosed),
        );

        expect(harness.snapshot(host).word, 'banana');
        for (final viewer in [guest, third]) {
          expect(harness.snapshot(viewer).word, isNull);
        }

        harness.advance(const Duration(seconds: 60), host);
        final ended = harness.last<PickRoundEnded>();
        expect(ended.word, 'banana');
        expect(ended.reason, PickRoundEndReason.timer);
        for (final viewer in [host, guest, third]) {
          expect(harness.snapshot(viewer).word, 'banana');
        }
      },
    );

    test('no offered word repeats within a game across turns and cycles', () {
      final harness = _Harness();
      final host = harness.createHost();
      final guest = harness.join(host, 'Guest');
      harness.service.setPickAndGuessCycles(
        code: host.room.code,
        token: host.playerToken,
        cycles: 2,
      );
      harness.start(host);

      final offered = <String>{};
      for (var turn = 0; turn < 4; turn++) {
        final drawer = turn.isEven ? host : guest;
        final choices = harness.service.getWordChoices(
          code: host.room.code,
          token: drawer.playerToken,
        );
        expect(choices, hasLength(pickWordChoicesPerTurn));
        expect(choices.toSet(), hasLength(pickWordChoicesPerTurn));
        for (final word in choices) {
          expect(offered.add(word), isTrue, reason: 'repeated word $word');
        }
        harness.choose(drawer, choices.first);
        harness.advance(const Duration(seconds: 60), host);
        harness.advance(pickRevealDuration, host);
      }
      expect(harness.last<PickGameEnded>().scores, hasLength(2));
      expect(offered, hasLength(4 * pickWordChoicesPerTurn));
    });

    test('auto-picks one of the three words at the 15 s deadline', () {
      final harness = _Harness(wordScript: [0, 0, 0, 1]);
      final host = harness.createHost();
      final guest = harness.join(host, 'Guest');
      harness.start(host);

      harness.advance(pickChoiceWindow, host);
      final chosen = harness.last<PickWordChosen>();
      expect(chosen.autoPicked, isTrue);
      expect(chosen.turn.stage, PickAndGuessStage.drawing);
      expect(chosen.remainingMs, 60000);
      expect(
        harness.service.getDrawerWord(
          code: host.room.code,
          token: host.playerToken,
        ),
        'banana',
      );
      expect(
        () => harness.service.getWordChoices(
          code: host.room.code,
          token: host.playerToken,
        ),
        throwsRoomError(RoomErrorCode.choiceClosed),
      );
      expect(harness.snapshot(host).word, 'banana');
      expect(harness.snapshot(guest).word, isNull);
    });

    test(
      'turn order is fixed at start and every player draws once per cycle',
      () {
        final harness = _Harness(turnScript: const [2, 1]);
        final host = harness.createHost();
        final guest = harness.join(host, 'Guest');
        final third = harness.join(host, 'Third', ip: _thirdIp);
        harness.service.setPickAndGuessCycles(
          code: host.room.code,
          token: host.playerToken,
          cycles: 2,
        );
        harness.start(host);

        final order = [host.playerId, guest.playerId, third.playerId];
        final first = harness.last<PickChoiceStarted>().turn;
        expect(first.turnOrder, order);
        expect(first.totalCycles, 2);
        expect(first.cycleIndex, 0);
        expect(first.turnNumber, 1);

        final drawers = <UuidValue>[];
        final cycles = <int>[];
        final turnNumbers = <int>[];
        for (var turn = 0; turn < 6; turn++) {
          final choice = harness.last<PickChoiceStarted>().turn;
          drawers.add(choice.drawerPlayerId);
          cycles.add(choice.cycleIndex);
          turnNumbers.add(choice.turnNumber);
          expect(choice.turnOrder, order);

          final drawer = [host, guest, third].firstWhere(
            (player) => player.playerId == choice.drawerPlayerId,
          );
          harness.choose(
            drawer,
            harness.service
                .getWordChoices(code: host.room.code, token: drawer.playerToken)
                .first,
          );
          harness.advance(const Duration(seconds: 60), host);
          harness.advance(pickRevealDuration, host);
        }

        expect(drawers, [
          host.playerId,
          guest.playerId,
          third.playerId,
          host.playerId,
          guest.playerId,
          third.playerId,
        ]);
        expect(cycles, [0, 0, 0, 1, 1, 1]);
        expect(turnNumbers, [1, 2, 3, 4, 5, 6]);
        expect(harness.last<PickGameEnded>().scores, hasLength(3));
        expect(harness.snapshot(host).room.phase, RoomPhase.finished);
        expect(harness.last<PickChoiceStarted>().turn.turnOrder, order);
      },
    );
  });

  group('guesses', () {
    test(
      'a correct guess never leaks the guess text or word before reveal',
      () {
        final harness = _Harness(
          wordScript: [roundWords.indexOf('ice cream'), 0, 0],
        );
        final host = harness.createHost();
        final guest = harness.join(host, 'Guest');
        final third = harness.join(host, 'Third', ip: _thirdIp);
        harness.start(host);
        harness.choose(host, 'ice cream');

        final beforeGuess = harness.eventCount;
        expect(harness.guess(guest, '  ICE--CREAM!!  '), isTrue);

        final emitted = harness.since(beforeGuess);
        expect(emitted, hasLength(1));
        expect(emitted.single, isA<PickGuessCorrect>());
        final correct = emitted.single as PickGuessCorrect;
        expect(correct.playerId, guest.playerId);
        expect(correct.nickname, 'Guest');
        for (final payload in _eventPayloads(emitted)) {
          final lower = payload.toLowerCase();
          expect(lower, isNot(contains('ice cream')));
          expect(lower, isNot(contains('ice--cream')));
        }

        for (final viewer in [guest, third]) {
          final snapshot = harness.snapshot(viewer);
          expect(snapshot.word, isNull);
          expect(snapshot.correctPlayerIds, contains(guest.playerId));
          expect(
            _json(snapshot.toJson()).toLowerCase(),
            isNot(contains('ice cream')),
          );
        }
        expect(harness.snapshot(host).word, 'ice cream');

        final beforeWrong = harness.eventCount;
        expect(harness.guess(third, 'fruit'), isFalse);
        final wrong = harness.since(beforeWrong).single as PickGuessWrong;
        expect(wrong.text, 'fruit');
        expect(wrong.playerId, third.playerId);
        for (final payload in _eventPayloads(harness.since(beforeWrong))) {
          expect(payload.toLowerCase(), isNot(contains('ice cream')));
        }

        harness.advance(const Duration(seconds: 60), host);
        final revealed = harness.last<PickRoundEnded>();
        expect(revealed.word, 'ice cream');
        expect(harness.snapshot(third).word, 'ice cream');
      },
    );

    test('an exact normalized match is correct but a plural is not', () {
      final harness = _Harness(
        wordScript: [roundWords.indexOf('banana'), 0, 0],
      );
      final host = harness.createHost();
      final guest = harness.join(host, 'Guest');
      harness.start(host);
      harness.choose(host, 'banana');

      expect(harness.guess(guest, 'bananas'), isFalse);
      expect(harness.last<PickGuessWrong>().text, 'bananas');
      harness.advance(const Duration(seconds: 1), host);
      expect(harness.guess(guest, ' BANANA. '), isTrue);
      expect(harness.last<PickGuessCorrect>().playerId, guest.playerId);
      expect(
        harness.last<PickRoundEnded>().reason,
        PickRoundEndReason.everyoneGuessed,
      );
    });

    test(
      'scores faster guesses more and pays the drawer per correct guesser',
      () {
        final harness = _Harness(
          wordScript: [roundWords.indexOf('banana'), 0, 0],
        );
        final host = harness.createHost();
        final guest = harness.join(host, 'Guest');
        final third = harness.join(host, 'Third', ip: _thirdIp);
        harness.start(host);
        harness.choose(host, 'banana');

        harness.advance(const Duration(seconds: 10), host);
        expect(harness.guess(guest, 'banana'), isTrue);
        expect(harness.last<PickGuessCorrect>().playerId, guest.playerId);

        harness.advance(const Duration(seconds: 10), host);
        expect(harness.guess(third, 'BANANA!'), isTrue);

        final ended = harness.last<PickRoundEnded>();
        expect(ended.reason, PickRoundEndReason.everyoneGuessed);
        final scores = {
          for (final score in ended.scores) score.playerId: score.score,
        };
        expect(
          scores[guest.playerId],
          PickAndGuessScoring.guessPoints(
            elapsedMs: 10000,
            roundDurationMs: 60000,
          ),
        );
        expect(
          scores[third.playerId],
          PickAndGuessScoring.guessPoints(
            elapsedMs: 20000,
            roundDurationMs: 60000,
          ),
        );
        expect(scores[host.playerId], PickAndGuessScoring.drawerPoints(2));
      },
    );

    test(
      'rejects drawer, repeated correct, closed rounds and invalid text',
      () {
        final harness = _Harness(
          wordScript: [roundWords.indexOf('banana'), 0, 0],
        );
        final host = harness.createHost();
        final guest = harness.join(host, 'Guest');
        final third = harness.join(host, 'Third', ip: _thirdIp);

        expect(
          () => harness.guess(guest, 'banana'),
          throwsRoomError(RoomErrorCode.invalidRoomState),
        );
        harness.start(host);
        expect(
          () => harness.guess(host, 'banana'),
          throwsRoomError(RoomErrorCode.roundClosed),
        );

        harness.choose(host, 'banana');
        expect(
          () => harness.guess(host, 'banana'),
          throwsRoomError(RoomErrorCode.cannotGuess),
        );
        for (final invalid in ['', '   ', '...', 'a' * (maxGuessLength + 1)]) {
          expect(
            () => harness.guess(guest, invalid),
            throwsRoomError(RoomErrorCode.invalidGuess),
          );
        }

        expect(harness.guess(guest, 'banana'), isTrue);
        expect(
          () => harness.guess(host, 'banana'),
          throwsRoomError(RoomErrorCode.cannotGuess),
        );
        expect(
          () => harness.guess(guest, 'banana'),
          throwsRoomError(RoomErrorCode.cannotGuess),
        );
        harness.clock.advance(const Duration(seconds: 1));
        expect(harness.guess(third, 'banana'), isTrue);
        expect(
          () => harness.guess(host, 'banana'),
          throwsRoomError(RoomErrorCode.roundClosed),
        );
      },
    );

    test('throttles guesses to one per second per player', () {
      final harness = _Harness(
        wordScript: [roundWords.indexOf('banana'), 0, 0],
      );
      final host = harness.createHost();
      final guest = harness.join(host, 'Guest');
      harness.start(host);
      harness.choose(host, 'banana');

      expect(harness.guess(guest, 'one'), isFalse);
      expect(
        () => harness.guess(guest, 'two'),
        throwsRoomError(RoomErrorCode.rateLimited),
      );
      harness.clock.advance(const Duration(milliseconds: 999));
      expect(
        () => harness.guess(guest, 'two'),
        throwsRoomError(RoomErrorCode.rateLimited),
      );
      harness.clock.advance(const Duration(milliseconds: 1));
      expect(harness.guess(guest, 'two'), isFalse);
      expect(harness.last<PickGuessWrong>().text, 'two');
    });

    test('masks profanity in wrong guesses and caps broadcast length', () {
      final harness = _Harness(
        wordScript: [roundWords.indexOf('banana'), 0, 0],
      );
      final host = harness.createHost();
      final guest = harness.join(host, 'Guest');
      harness.start(host);
      harness.choose(host, 'banana');

      expect(harness.guess(guest, 'this is shit'), isFalse);
      expect(harness.last<PickGuessWrong>().text, 'this is ****');
      harness.clock.advance(const Duration(seconds: 1));
      final longWrong = 'a' * maxGuessLength;
      expect(harness.guess(guest, longWrong), isFalse);
      expect(harness.last<PickGuessWrong>().text, longWrong);
      expect(harness.last<PickGuessWrong>().text.length, maxGuessLength);
    });
  });

  group('round end', () {
    test('timer ends the round, reveals the word and starts the next turn', () {
      final harness = _Harness(
        wordScript: [roundWords.indexOf('banana'), 0, 0],
      );
      final host = harness.createHost();
      final guest = harness.join(host, 'Guest');
      harness.start(host);
      harness.choose(host, 'banana');

      harness.advance(const Duration(seconds: 60), host);
      final ended = harness.last<PickRoundEnded>();
      expect(ended.reason, PickRoundEndReason.timer);
      expect(ended.word, 'banana');
      expect(ended.scores.map((s) => s.score), [0, 0]);
      expect(harness.snapshot(guest).word, 'banana');

      harness.advance(pickRevealDuration, host);
      final next = harness.last<PickChoiceStarted>();
      expect(next.turn.drawerPlayerId, guest.playerId);
      expect(next.turn.turnNumber, 2);
      expect(harness.snapshot(host).word, isNull);
      expect(harness.snapshot(guest).word, isNull);

      harness.choose(
        guest,
        harness.service
            .getWordChoices(code: host.room.code, token: guest.playerToken)
            .first,
      );
      harness.advance(const Duration(seconds: 60), host);
      harness.advance(pickRevealDuration, host);
      expect(harness.last<PickGameEnded>().scores, hasLength(2));
      expect(harness.snapshot(host).room.phase, RoomPhase.finished);
    });

    test(
      'a drawer leaving during drawing ends the round and reveals the word',
      () {
        final harness = _Harness(
          wordScript: [roundWords.indexOf('banana'), 0, 0],
          turnScript: const [2, 1],
        );
        final host = harness.createHost();
        final guest = harness.join(host, 'Guest');
        final third = harness.join(host, 'Third', ip: _thirdIp);
        harness.start(host);
        harness.choose(host, 'banana');

        final beforeLeave = harness.eventCount;
        harness.leave(host);
        final emitted = harness.since(beforeLeave);
        expect(emitted.first, isA<PlayerLeft>());
        expect(
          emitted.whereType<HostChanged>().single.hostPlayerId,
          guest.playerId,
        );
        final ended = emitted.whereType<PickRoundEnded>().single;
        expect(ended.reason, PickRoundEndReason.drawerLeft);
        expect(ended.word, 'banana');
        expect(harness.snapshot(third).word, 'banana');

        harness.advance(pickRevealDuration, guest);
        final next = harness.last<PickChoiceStarted>();
        expect(next.turn.drawerPlayerId, guest.playerId);
        expect(next.turn.turnOrder, [
          host.playerId,
          guest.playerId,
          third.playerId,
        ]);
      },
    );

    test(
      'a drawer leaving during the choice window moves to the next drawer',
      () {
        final harness = _Harness(turnScript: const [2, 1]);
        final host = harness.createHost();
        final guest = harness.join(host, 'Guest');
        final third = harness.join(host, 'Third', ip: _thirdIp);
        harness.start(host);

        final beforeLeave = harness.eventCount;
        harness.leave(host);
        final emitted = harness.since(beforeLeave);
        expect(emitted.whereType<PickRoundEnded>(), isEmpty);
        final next = emitted.whereType<PickChoiceStarted>().single;
        expect(next.turn.drawerPlayerId, guest.playerId);
        expect(next.turn.turnOrder, [
          host.playerId,
          guest.playerId,
          third.playerId,
        ]);
      },
    );
  });

  group('drawer-only canvas', () {
    test('only the current drawer may draw, undo and clear while drawing', () {
      final harness = _Harness(
        wordScript: [roundWords.indexOf('banana'), 0, 0],
      );
      final host = harness.createHost();
      final guest = harness.join(host, 'Guest');
      harness.start(host);

      expect(
        () => harness.service.submitStrokeBatch(
          code: host.room.code,
          token: host.playerToken,
          batch: _stroke('s1'),
        ),
        throwsRoomError(RoomErrorCode.roundClosed),
      );

      harness.choose(host, 'banana');
      expect(
        () => harness.service.submitStrokeBatch(
          code: host.room.code,
          token: guest.playerToken,
          batch: _stroke('s2'),
        ),
        throwsRoomError(RoomErrorCode.notDrawer),
      );
      expect(
        () => harness.service.clearCanvas(
          code: host.room.code,
          token: guest.playerToken,
        ),
        throwsRoomError(RoomErrorCode.notDrawer),
      );

      final beforeStroke = harness.eventCount;
      harness.service.submitStrokeBatch(
        code: host.room.code,
        token: host.playerToken,
        batch: _stroke('s3'),
      );
      final applied = harness.since(beforeStroke).single as StrokeBatchApplied;
      expect(applied.playerId, host.playerId);
      expect(harness.snapshot(guest).strokes, hasLength(1));

      expect(
        harness.service.undoStroke(
          code: host.room.code,
          token: host.playerToken,
        ),
        'stroke-1',
      );
      expect(harness.last<StrokeUndone>().strokeId, 'stroke-1');
      expect(harness.snapshot(guest).strokes, isEmpty);

      harness.service.submitStrokeBatch(
        code: host.room.code,
        token: host.playerToken,
        batch: _stroke('s4'),
      );
      harness.service.clearCanvas(
        code: host.room.code,
        token: host.playerToken,
      );
      expect(harness.last<CanvasCleared>().playerId, host.playerId);
      expect(harness.snapshot(guest).strokes, isEmpty);

      harness.advance(const Duration(seconds: 60), host);
      expect(
        () => harness.service.submitStrokeBatch(
          code: host.room.code,
          token: host.playerToken,
          batch: _stroke('s5'),
        ),
        throwsRoomError(RoomErrorCode.roundClosed),
      );
    });

    test('solo canvases still reject streamed strokes', () {
      final harness = _Harness();
      final host = harness.createHost(mode: GameMode.soloCanvasAi);
      harness.start(host);
      expect(
        () => harness.service.submitStrokeBatch(
          code: host.room.code,
          token: host.playerToken,
          batch: _stroke('s1'),
        ),
        throwsRoomError(RoomErrorCode.invalidRoomState),
      );
    });
  });
}
