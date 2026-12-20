// ignore_for_file: implementation_imports
import 'dart:async';

import 'package:serverpod/serverpod.dart' show Serverpod;
import 'package:serverpod/src/server/message_central.dart'
    show MessageCentralInternalMethods;
import 'package:test/test.dart';
import 'package:togetherdraw_server/src/generated/protocol.dart';
import 'package:togetherdraw_server/src/rooms/room_endpoint.dart';
import 'package:togetherdraw_server/src/rooms/room_service.dart';

import 'test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod('Given the room realtime stream', (sessionBuilder, endpoints) {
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

    test(
      'when two clients watch then each gets the snapshot first and both get every incremental event in seq order',
      () async {
        final host = await createRoom();
        final guest = await joinRoom(host.room.code, nickname: 'Guest');
        final hostClient = _TestWatcher(
          endpoints.room.watchRoom(
            sessionBuilder,
            host.room.code,
            host.playerToken,
          ),
        );
        final guestClient = _TestWatcher(
          endpoints.room.watchRoom(
            sessionBuilder,
            guest.room.code,
            guest.playerToken,
          ),
        );
        addTearDown(hostClient.cancel);
        addTearDown(guestClient.cancel);

        await hostClient.waitForCount(1);
        await guestClient.waitForCount(1);

        for (final watcher in [hostClient, guestClient]) {
          final first = watcher.events.single;
          expect(first, isA<RoomSnapshot>());
          expect(first.seq, 1);
          final snapshot = first as RoomSnapshot;
          expect(snapshot.room.code, host.room.code);
          expect(snapshot.room.players, hasLength(2));
          expect(snapshot.serverTimeMs, greaterThan(0));
        }

        final third = await joinRoom(host.room.code, nickname: 'Third');
        await hostClient.waitForCount(2);
        await guestClient.waitForCount(2);
        for (final watcher in [hostClient, guestClient]) {
          final event = watcher.events.last;
          expect(event, isA<PlayerJoined>());
          expect(event.seq, 2);
          expect((event as PlayerJoined).player.playerId, third.playerId);
        }

        await endpoints.room.changeMode(
          sessionBuilder,
          host.room.code,
          host.playerToken,
          GameMode.soloCanvasAi,
        );
        await hostClient.waitForCount(3);
        await guestClient.waitForCount(3);
        for (final watcher in [hostClient, guestClient]) {
          expect(watcher.events.last, isA<ModeChanged>());
          expect(watcher.events.last.seq, 3);
          expect(
            (watcher.events.last as ModeChanged).mode,
            GameMode.soloCanvasAi,
          );
        }

        await endpoints.room.startGame(
          sessionBuilder,
          host.room.code,
          host.playerToken,
        );
        await hostClient.waitForCount(4);
        await guestClient.waitForCount(4);
        for (final watcher in [hostClient, guestClient]) {
          final event = watcher.events.last;
          expect(event, isA<GameStarted>());
          expect(event.seq, 4);
          final started = event as GameStarted;
          expect(started.remainingMs, 60000);
          expect(started.endsAtServerTimeMs, started.serverTimeMs + 60000);
        }

        // The snapshot always comes first; every later event increments seq.
        expect(hostClient.events.first, isA<RoomSnapshot>());
        expect(hostClient.events.map((e) => e.seq), [1, 2, 3, 4]);
        expect(guestClient.events.map((e) => e.seq), [1, 2, 3, 4]);
      },
    );

    test(
      'when a client disconnects and reconnects while events are missed then the new snapshot has the missed state and later events continue',
      () async {
        final host = await createRoom();
        final guest = await joinRoom(host.room.code, nickname: 'Guest');
        final hostClient = _TestWatcher(
          endpoints.room.watchRoom(
            sessionBuilder,
            host.room.code,
            host.playerToken,
          ),
        );
        var guestClient = _TestWatcher(
          endpoints.room.watchRoom(
            sessionBuilder,
            guest.room.code,
            guest.playerToken,
          ),
        );
        addTearDown(hostClient.cancel);
        addTearDown(() => guestClient.cancel());

        await hostClient.waitForCount(1);
        await guestClient.waitForCount(1);
        expect(guestClient.events.single.seq, 1);

        // Simulate a dropped connection for the guest only.
        await guestClient.cancel();

        // Events happen while the guest is offline.
        await joinRoom(host.room.code, nickname: 'Third');
        await endpoints.room.changeMode(
          sessionBuilder,
          host.room.code,
          host.playerToken,
          GameMode.pickAndGuess,
        );
        await hostClient.waitForCount(3);
        expect(hostClient.events.map((e) => e.seq), [1, 2, 3]);
        expect(hostClient.events.last, isA<ModeChanged>());

        // Reconnect: resubscribing yields a fresh full snapshot first.
        guestClient = _TestWatcher(
          endpoints.room.watchRoom(
            sessionBuilder,
            guest.room.code,
            guest.playerToken,
          ),
        );
        await guestClient.waitForCount(1);
        final snapshot = guestClient.events.single as RoomSnapshot;
        expect(snapshot.seq, 3);
        expect(snapshot.room.mode, GameMode.pickAndGuess);
        expect(snapshot.room.players.map((p) => p.nickname), [
          'Host',
          'Guest',
          'Third',
        ]);

        // Events after reconnect continue at seq + 1 for both clients.
        await endpoints.room.startGame(
          sessionBuilder,
          host.room.code,
          host.playerToken,
        );
        await hostClient.waitForCount(5);
        await guestClient.waitForCount(3);
        expect(hostClient.events.last.seq, 5);
        expect(guestClient.events.last.seq, 5);
        expect(guestClient.events[1], isA<GameStarted>());
        expect(guestClient.events.last, isA<PickChoiceStarted>());
      },
    );

    test(
      'when a watched room is ended by the host then watchers receive RoomEnded and their streams close',
      () async {
        final host = await createRoom();
        final guest = await joinRoom(host.room.code, nickname: 'Guest');
        final hostClient = _TestWatcher(
          endpoints.room.watchRoom(
            sessionBuilder,
            host.room.code,
            host.playerToken,
          ),
        );
        final guestClient = _TestWatcher(
          endpoints.room.watchRoom(
            sessionBuilder,
            guest.room.code,
            guest.playerToken,
          ),
        );
        addTearDown(hostClient.cancel);
        addTearDown(guestClient.cancel);
        await hostClient.waitForCount(1);
        await guestClient.waitForCount(1);

        await endpoints.room.endRoom(
          sessionBuilder,
          host.room.code,
          host.playerToken,
        );
        await hostClient.waitForDone();
        await guestClient.waitForDone();

        for (final watcher in [hostClient, guestClient]) {
          expect(watcher.events.last, isA<RoomEnded>());
          expect(watcher.events.last.seq, 2);
          expect(watcher.events.map((e) => e.seq), [1, 2]);
          expect(watcher.closed, isTrue);
        }
      },
    );

    test(
      'when a watched player is kicked then only that player receives PlayerKicked as their final event',
      () async {
        final host = await createRoom();
        final kicked = await joinRoom(host.room.code, nickname: 'Kicked');
        final other = await joinRoom(host.room.code, nickname: 'Other');
        final hostClient = _TestWatcher(
          endpoints.room.watchRoom(
            sessionBuilder,
            host.room.code,
            host.playerToken,
          ),
        );
        final kickedClient = _TestWatcher(
          endpoints.room.watchRoom(
            sessionBuilder,
            kicked.room.code,
            kicked.playerToken,
          ),
        );
        final otherClient = _TestWatcher(
          endpoints.room.watchRoom(
            sessionBuilder,
            other.room.code,
            other.playerToken,
          ),
        );
        addTearDown(hostClient.cancel);
        addTearDown(kickedClient.cancel);
        addTearDown(otherClient.cancel);
        await hostClient.waitForCount(1);
        await kickedClient.waitForCount(1);
        await otherClient.waitForCount(1);

        await endpoints.room.kickPlayer(
          sessionBuilder,
          host.room.code,
          host.playerToken,
          kicked.playerId,
        );
        await kickedClient.waitForDone();
        await hostClient.waitForCount(2);
        await otherClient.waitForCount(2);

        expect(kickedClient.events.last, isA<PlayerKicked>());
        expect(
          (kickedClient.events.last as PlayerKicked).playerId,
          kicked.playerId,
        );
        expect(kickedClient.closed, isTrue);
        expect(hostClient.closed, isFalse);
        expect(otherClient.closed, isFalse);

        // The kicked token cannot open a new stream.
        final rejected = _TestWatcher(
          endpoints.room.watchRoom(
            sessionBuilder,
            kicked.room.code,
            kicked.playerToken,
          ),
        );
        addTearDown(rejected.cancel);
        await rejected.waitForError();
        expect(
          rejected.errors.whereType<RoomException>().single.error,
          RoomErrorCode.invalidToken,
        );
        expect(rejected.events, isEmpty);
      },
    );

    test(
      'when a token or room is invalid then the stream fails before emitting a snapshot',
      () async {
        final host = await createRoom();
        final otherHost = await createRoom(nickname: 'OtherHost');

        final badToken = _TestWatcher(
          endpoints.room.watchRoom(sessionBuilder, host.room.code, 'bogus'),
        );
        final foreignToken = _TestWatcher(
          endpoints.room.watchRoom(
            sessionBuilder,
            host.room.code,
            otherHost.playerToken,
          ),
        );
        final unknownRoom = _TestWatcher(
          endpoints.room.watchRoom(sessionBuilder, '999999', host.playerToken),
        );
        final malformedCode = _TestWatcher(
          endpoints.room.watchRoom(sessionBuilder, '123', host.playerToken),
        );
        addTearDown(badToken.cancel);
        addTearDown(foreignToken.cancel);
        addTearDown(unknownRoom.cancel);
        addTearDown(malformedCode.cancel);

        await badToken.waitForError();
        await foreignToken.waitForError();
        await unknownRoom.waitForError();
        await malformedCode.waitForError();

        RoomErrorCode errorOf(_TestWatcher watcher) =>
            watcher.errors.whereType<RoomException>().single.error;

        expect(errorOf(badToken), RoomErrorCode.invalidToken);
        expect(errorOf(foreignToken), RoomErrorCode.invalidToken);
        expect(errorOf(unknownRoom), RoomErrorCode.roomNotFound);
        expect(errorOf(malformedCode), RoomErrorCode.invalidRoomCode);
        for (final watcher in [
          badToken,
          foreignToken,
          unknownRoom,
          malformedCode,
        ]) {
          expect(watcher.events, isEmpty);
        }
      },
    );

    test(
      'when a round is running then timer sync events arrive with server-derived remaining time and stop when the host ends the room',
      () async {
        final host = await createRoom(durationSeconds: 60);
        final guest = await joinRoom(host.room.code, nickname: 'Guest');
        final guestClient = _TestWatcher(
          endpoints.room.watchRoom(
            sessionBuilder,
            guest.room.code,
            guest.playerToken,
          ),
        );
        addTearDown(guestClient.cancel);
        await guestClient.waitForCount(1);

        final started = await endpoints.room.startGame(
          sessionBuilder,
          host.room.code,
          host.playerToken,
        );
        expect(started.endsAtServerTimeMs, isNotNull);
        await guestClient.waitForCount(2);
        final gameStarted = guestClient.events.last as GameStarted;
        expect(gameStarted.endsAtServerTimeMs, started.endsAtServerTimeMs);

        await guestClient.waitForCount(3, timeout: const Duration(seconds: 3));
        final sync = guestClient.events.last;
        expect(sync, isA<TimerSync>());
        expect(sync.seq, gameStarted.seq + 1);
        final timerSync = sync as TimerSync;
        expect(timerSync.endsAtServerTimeMs, gameStarted.endsAtServerTimeMs);
        expect(
          timerSync.serverTimeMs,
          greaterThanOrEqualTo(gameStarted.serverTimeMs),
        );
        expect(timerSync.remainingMs, greaterThan(0));
        expect(timerSync.remainingMs, lessThanOrEqualTo(60000));
        expect(
          timerSync.remainingMs,
          timerSync.endsAtServerTimeMs - timerSync.serverTimeMs,
        );

        await endpoints.room.endRoom(
          sessionBuilder,
          host.room.code,
          host.playerToken,
        );
        await guestClient.waitForDone();
        expect(guestClient.events.last, isA<RoomEnded>());
        final seqAtEnd = guestClient.events.last.seq;
        await Future<void>.delayed(const Duration(milliseconds: 1100));
        expect(guestClient.events.last.seq, seqAtEnd);
      },
      timeout: const Timeout(Duration(seconds: 15)),
    );

    test(
      'when a stream subscription is cancelled then the server removes the channel listener',
      () async {
        final host = await createRoom();
        final session = sessionBuilder.build();
        addTearDown(session.close);
        final messageCentral = Serverpod.instance.server.messageCentral;

        final stream = RoomEndpoint().watchRoom(
          session,
          host.room.code,
          host.playerToken,
        );
        final received = <RoomEvent>[];
        final subscription = stream.listen(received.add);
        await _waitFor(() => received.length == 1);
        expect(received.single, isA<RoomSnapshot>());
        expect(messageCentral.hasSessionReferences(session), isTrue);

        await subscription.cancel();
        await flushEventQueue();
        expect(messageCentral.hasSessionReferences(session), isFalse);

        // The room is still alive and now has no listeners for this session.
        await joinRoom(host.room.code, nickname: 'Guest');
        expect(received, hasLength(1));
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

  Future<void> waitForError({
    Duration timeout = const Duration(seconds: 2),
  }) async {
    await _errorCompleter.future.timeout(timeout);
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
