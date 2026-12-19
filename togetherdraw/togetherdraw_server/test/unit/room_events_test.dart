import 'package:test/test.dart';
import 'package:togetherdraw_server/src/generated/protocol.dart';
import 'package:togetherdraw_server/src/rooms/room_service.dart';

import '../support/test_support.dart';

void main() {
  late FakeClock clock;
  late RecordingPublisher publisher;
  late RoomService service;

  setUp(() {
    clock = FakeClock();
    publisher = RecordingPublisher();
    service = buildService(clock: clock, eventPublisher: publisher.call);
  });

  tearDown(() => service.reset());

  RoomSession createRoom({int durationSeconds = 60}) => service.createRoom(
    nickname: 'Host',
    mode: GameMode.sharedCanvas,
    durationSeconds: durationSeconds,
  );

  RoomSession join(String code, {String nickname = 'Guest'}) =>
      service.joinRoom(code: code, nickname: nickname, clientIp: '10.0.0.1');

  int nowMs() => clock.current.millisecondsSinceEpoch;

  group('sequence numbers and events', () {
    test('a fresh room starts at seq 0 with no published events', () {
      final host = createRoom();

      expect(publisher.published, isEmpty);
      final watch = service.beginWatch(
        code: host.room.code,
        token: host.playerToken,
      );
      expect(watch.snapshot.seq, 0);
      expect(watch.snapshot.serverTimeMs, nowMs());
      expect(watch.snapshot.room.phase, RoomPhase.lobby);
      expect(watch.snapshot.room.endsAtServerTimeMs, isNull);
      expect(publisher.published, isEmpty);
    });

    test(
      'join publishes PlayerJoined with the next seq on the room channel',
      () {
        final host = createRoom();
        final guest = join(host.room.code, nickname: 'Guest');

        expect(publisher.published, hasLength(1));
        final entry = publisher.published.single;
        expect(entry.code, host.room.code);
        expect(entry.event, isA<PlayerJoined>());
        expect(entry.event.seq, 1);
        final joined = entry.event as PlayerJoined;
        expect(joined.player.playerId, guest.playerId);
        expect(joined.player.nickname, 'Guest');
        expect(joined.player.isHost, isFalse);
      },
    );

    test('rejoining with a token does not publish an event or bump seq', () {
      final host = createRoom();
      final guest = join(host.room.code);
      publisher.published.clear();

      final rejoin = service.joinRoom(
        code: host.room.code,
        nickname: '',
        clientIp: '10.0.0.2',
        playerToken: guest.playerToken,
      );

      expect(rejoin.playerId, guest.playerId);
      expect(publisher.published, isEmpty);
      expect(
        service
            .beginWatch(code: host.room.code, token: host.playerToken)
            .snapshot
            .seq,
        1,
      );
    });

    test('mode change, kick, start and end emit ordered events', () {
      final host = createRoom(durationSeconds: 90);
      final guest = join(host.room.code);

      service.changeMode(
        code: host.room.code,
        token: host.playerToken,
        mode: GameMode.pickAndGuess,
      );
      service.kickPlayer(
        code: host.room.code,
        token: host.playerToken,
        targetPlayerId: guest.playerId,
      );
      service.startGame(code: host.room.code, token: host.playerToken);
      service.endRoom(code: host.room.code, token: host.playerToken);

      expect(publisher.events.map((e) => e.seq), [1, 2, 3, 4, 5]);
      expect(publisher.events[0], isA<PlayerJoined>());
      expect(publisher.events[1], isA<ModeChanged>());
      expect((publisher.events[1] as ModeChanged).mode, GameMode.pickAndGuess);
      expect(publisher.events[2], isA<PlayerKicked>());
      expect((publisher.events[2] as PlayerKicked).playerId, guest.playerId);
      expect(publisher.events[3], isA<GameStarted>());
      expect(publisher.events[4], isA<RoomEnded>());
    });

    test('a new room has its own sequence starting at 0', () {
      final first = createRoom();
      join(first.room.code);
      expect(
        service
            .beginWatch(code: first.room.code, token: first.playerToken)
            .snapshot
            .seq,
        1,
      );

      final second = createRoom();
      expect(
        service
            .beginWatch(code: second.room.code, token: second.playerToken)
            .snapshot
            .seq,
        0,
      );
    });

    test('a rejected action publishes nothing and does not advance seq', () {
      final host = createRoom();
      final guest = join(host.room.code);
      publisher.published.clear();

      expect(
        () => service.startGame(code: host.room.code, token: guest.playerToken),
        throwsA(isA<RoomException>()),
      );
      expect(
        () => service.changeMode(
          code: host.room.code,
          token: guest.playerToken,
          mode: GameMode.pickAndGuess,
        ),
        throwsA(isA<RoomException>()),
      );
      expect(publisher.published, isEmpty);
      expect(
        service
            .beginWatch(code: host.room.code, token: host.playerToken)
            .snapshot
            .seq,
        1,
      );
      expect(
        service
            .beginWatch(code: host.room.code, token: host.playerToken)
            .snapshot
            .room
            .mode,
        GameMode.sharedCanvas,
      );
    });
  });

  group('server-owned timer', () {
    test(
      'startGame sends endsAtServerTimeMs, remainingMs and serverTimeMs from the server clock',
      () {
        final host = createRoom(durationSeconds: 120);
        final startedAtMs = nowMs();

        service.startGame(code: host.room.code, token: host.playerToken);

        final event = publisher.events.whereType<GameStarted>().single;
        expect(event.seq, 1);
        expect(event.serverTimeMs, startedAtMs);
        expect(event.endsAtServerTimeMs, startedAtMs + 120000);
        expect(event.remainingMs, 120000);

        final snapshot = service
            .beginWatch(code: host.room.code, token: host.playerToken)
            .snapshot;
        expect(snapshot.room.phase, RoomPhase.playing);
        expect(snapshot.room.endsAtServerTimeMs, startedAtMs + 120000);
        expect(snapshot.room.durationSeconds, 120);
      },
    );

    test(
      'a round whose deadline passed settles to finished with GameEnded on access',
      () {
        final host = createRoom(durationSeconds: 60);
        service.startGame(code: host.room.code, token: host.playerToken);
        final playingSeq = service
            .beginWatch(code: host.room.code, token: host.playerToken)
            .snapshot
            .seq;

        clock.advance(const Duration(seconds: 59, milliseconds: 999));
        service.beginWatch(code: host.room.code, token: host.playerToken);
        expect(publisher.events.whereType<GameEnded>(), isEmpty);

        clock.advance(const Duration(milliseconds: 1));
        final finished = service
            .beginWatch(code: host.room.code, token: host.playerToken)
            .snapshot;

        expect(finished.room.phase, RoomPhase.finished);
        expect(finished.room.endsAtServerTimeMs, isNull);
        expect(finished.seq, playingSeq + 1);
        final ended = publisher.events.whereType<GameEnded>().single;
        expect(ended.seq, playingSeq + 1);
        expect(ended.serverTimeMs, nowMs());
      },
    );

    test(
      'timer emits periodic TimerSync then GameEnded and stops ticking',
      () async {
        final svc = buildService(
          clock: clock,
          eventPublisher: publisher.call,
          enableTimers: true,
          timerSyncInterval: const Duration(milliseconds: 10),
        );
        addTearDown(svc.reset);

        final host = svc.createRoom(
          nickname: 'Host',
          mode: GameMode.sharedCanvas,
          durationSeconds: 60,
        );
        // Let a non-decreasing real timer tick while the fake server clock moves.
        svc.startGame(code: host.room.code, token: host.playerToken);
        final started = publisher.events.whereType<GameStarted>().single;

        clock.advance(const Duration(seconds: 10));
        await _waitFor(
          () => publisher.events.whereType<TimerSync>().isNotEmpty,
        );

        final sync = publisher.events.whereType<TimerSync>().first;
        expect(sync.endsAtServerTimeMs, started.endsAtServerTimeMs);
        expect(sync.serverTimeMs, started.serverTimeMs + 10000);
        expect(sync.remainingMs, 50000);
        expect(sync.seq, greaterThan(started.seq));

        // Every event, including timer ticks, has a strictly increasing seq.
        final seqs = publisher.events.map((e) => e.seq).toList();
        for (var i = 1; i < seqs.length; i++) {
          expect(seqs[i], greaterThan(seqs[i - 1]));
        }

        clock.advance(const Duration(seconds: 50));
        await _waitFor(
          () => publisher.events.whereType<GameEnded>().isNotEmpty,
        );

        final ended = publisher.events.whereType<GameEnded>().single;
        expect(ended.serverTimeMs, started.endsAtServerTimeMs);
        expect(ended.seq, publisher.events.last.seq);

        final syncCount = publisher.events.whereType<TimerSync>().length;
        final eventCount = publisher.events.length;
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(publisher.events.whereType<TimerSync>().length, syncCount);
        expect(publisher.events.length, eventCount);

        final snapshot = svc
            .beginWatch(code: host.room.code, token: host.playerToken)
            .snapshot;
        expect(snapshot.room.phase, RoomPhase.finished);
        expect(snapshot.room.endsAtServerTimeMs, isNull);
        expect(snapshot.seq, ended.seq);
      },
    );

    test('endRoom cancels the round timer', () async {
      final svc = buildService(
        clock: clock,
        eventPublisher: publisher.call,
        enableTimers: true,
        timerSyncInterval: const Duration(milliseconds: 10),
      );
      addTearDown(svc.reset);

      final host = svc.createRoom(
        nickname: 'Host',
        mode: GameMode.sharedCanvas,
        durationSeconds: 60,
      );
      svc.startGame(code: host.room.code, token: host.playerToken);
      final countAtEnd = publisher.events.length;
      svc.endRoom(code: host.room.code, token: host.playerToken);

      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(publisher.events.length, countAtEnd + 1);
      expect(publisher.events.last, isA<RoomEnded>());
    });

    test('inactivity expiry publishes RoomEnded and cancels the timer', () {
      final svc = buildService(
        clock: clock,
        eventPublisher: publisher.call,
        enableTimers: true,
      );
      addTearDown(svc.reset);

      final host = svc.createRoom(
        nickname: 'Host',
        mode: GameMode.sharedCanvas,
        durationSeconds: 60,
      );
      svc.startGame(code: host.room.code, token: host.playerToken);
      clock.advance(const Duration(minutes: 30));

      expect(svc.sweepExpiredRooms(), 1);
      expect(publisher.events.last, isA<RoomEnded>());
      expect(publisher.published.last.code, host.room.code);
    });

    test('failed actions do not emit events or advance seq', () {
      final host = createRoom();
      final guest = join(host.room.code);
      publisher.published.clear();

      expect(
        () => service.startGame(code: host.room.code, token: guest.playerToken),
        throwsA(isA<RoomException>()),
      );
      expect(
        () => service.kickPlayer(
          code: host.room.code,
          token: host.playerToken,
          targetPlayerId: host.playerId,
        ),
        throwsA(isA<RoomException>()),
      );
      expect(
        () => service.changeMode(
          code: '999999',
          token: host.playerToken,
          mode: GameMode.soloCanvasAi,
        ),
        throwsA(isA<RoomException>()),
      );
      expect(publisher.published, isEmpty);
      expect(
        service
            .beginWatch(code: host.room.code, token: host.playerToken)
            .snapshot
            .seq,
        1,
      );
    });
  });
}

Future<void> _waitFor(bool Function() condition) async {
  final deadline = DateTime.now().add(const Duration(seconds: 2));
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('Timed out waiting for condition.');
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}
