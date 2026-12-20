import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:togetherdraw/realtime/room_realtime_client.dart';
import 'package:togetherdraw/realtime/room_realtime_transport.dart';
import 'package:togetherdraw_client/togetherdraw_client.dart';

final _hostId = UuidValue.fromString('00000000-0000-4000-8000-000000000001');
final _guestId = UuidValue.fromString('00000000-0000-4000-8000-000000000002');
const _hostToken = 'host-token';
const _guestToken = 'guest-token';
const _code = '000042';

Room _lobbyRoom({int durationSeconds = 60}) => Room(
  code: _code,
  hostPlayerId: _hostId,
  phase: RoomPhase.lobby,
  mode: GameMode.sharedCanvas,
  durationSeconds: durationSeconds,
  players: [
    Player(playerId: _hostId, nickname: 'Host', isHost: true, tintIndex: 0),
    Player(playerId: _guestId, nickname: 'Guest', isHost: false, tintIndex: 1),
  ],
  endsAtServerTimeMs: null,
);

RoomRealtimeClient _clientFor(
  _FakeRoomServer server, {
  required bool host,
  Future<void> Function(Duration)? delay,
  List<Duration>? recordedDelays,
  Duration initialReconnectDelay = const Duration(milliseconds: 250),
  Duration maxReconnectDelay = const Duration(seconds: 10),
}) {
  return RoomRealtimeClient(
    transport: _FakeTransport(server),
    roomCode: _code,
    playerId: host ? _hostId : _guestId,
    playerToken: host ? _hostToken : _guestToken,
    initialReconnectDelay: initialReconnectDelay,
    maxReconnectDelay: maxReconnectDelay,
    delay:
        delay ??
        (recordedDelays == null
            ? null
            : (duration) async {
                recordedDelays.add(duration);
              }),
  );
}

void main() {
  test(
    'two clients receive the snapshot first, then ordered events and server-driven countdown',
    () async {
      final server = _FakeRoomServer(_lobbyRoom());
      final host = _clientFor(server, host: true);
      final guest = _clientFor(server, host: false);
      addTearDown(host.close);
      addTearDown(guest.close);

      host.start();
      guest.start();
      await _waitFor(
        () =>
            host.status == RoomConnectionStatus.connected &&
            guest.status == RoomConnectionStatus.connected,
      );

      expect(host.lastSeq, 0);
      expect(guest.lastSeq, 0);
      expect(host.room!.players, hasLength(2));
      expect(guest.room!.players, hasLength(2));
      expect(host.isHost, isTrue);
      expect(guest.isHost, isFalse);
      expect(host.remainingMs, isNull);
      expect(guest.remainingMs, isNull);

      // Host action: state only arrives through the stream.
      await host.changeMode(GameMode.pickAndGuess);
      await _waitFor(
        () =>
            host.room!.mode == GameMode.pickAndGuess &&
            guest.room!.mode == GameMode.pickAndGuess,
      );
      expect(host.lastSeq, 1);
      expect(guest.lastSeq, 1);

      server.serverNowMs = 5000000;
      await host.startGame();
      await _waitFor(
        () =>
            host.remainingMs == 60000 &&
            guest.remainingMs == 60000 &&
            guest.room!.phase == RoomPhase.playing,
      );
      expect(host.lastSeq, 2);
      expect(guest.lastSeq, 2);
      expect(host.endsAtServerTimeMs, 5060000);
      expect(guest.endsAtServerTimeMs, 5060000);
      expect(guest.room!.endsAtServerTimeMs, 5060000);

      server.emitTimerSync(remainingMs: 54000);
      await _waitFor(
        () => host.remainingMs == 54000 && guest.remainingMs == 54000,
      );
      expect(host.lastSeq, 3);
      expect(guest.lastSeq, 3);
      expect(host.room!.phase, RoomPhase.playing);

      server.emitGameEnded();
      await _waitFor(
        () =>
            host.room!.phase == RoomPhase.finished &&
            guest.room!.phase == RoomPhase.finished,
      );
      expect(host.lastSeq, 4);
      expect(guest.lastSeq, 4);
      expect(host.remainingMs, 0);
      expect(guest.remainingMs, 0);
      expect(host.endsAtServerTimeMs, isNull);
      expect(guest.endsAtServerTimeMs, isNull);

      await host.close();
      await guest.close();
      await _waitFor(() => server.activeWatcherCount == 0);
    },
  );

  test(
    'a disconnected client backs off, misses events, then resubscribes and applies the fresh snapshot',
    () async {
      final server = _FakeRoomServer(_lobbyRoom());
      final backoff = _RecordingDelay();
      final host = _clientFor(server, host: true);
      final guest = _clientFor(
        server,
        host: false,
        delay: backoff.call,
        initialReconnectDelay: const Duration(milliseconds: 250),
      );
      addTearDown(host.close);
      addTearDown(guest.close);

      host.start();
      guest.start();
      await _waitFor(
        () =>
            host.status == RoomConnectionStatus.connected &&
            guest.status == RoomConnectionStatus.connected,
      );
      expect(server.watchCalls, 2);

      // Guest's connection drops; host stays connected.
      server.disconnectToken(_guestToken);
      await _waitFor(() => guest.status == RoomConnectionStatus.reconnecting);
      expect(host.status, RoomConnectionStatus.connected);
      expect(backoff.delays, [const Duration(milliseconds: 250)]);
      expect(server.watchCalls, 2, reason: 'guest must wait for the backoff');

      // Events happen while the guest is offline and are missed by it.
      await host.changeMode(GameMode.soloCanvasAi);
      server.serverNowMs = 2000000;
      await host.startGame();
      server.emitTimerSync(remainingMs: 45000);
      await _waitFor(() => host.lastSeq == 3);

      expect(host.lastSeq, 3);
      expect(host.room!.mode, GameMode.soloCanvasAi);
      expect(host.room!.phase, RoomPhase.playing);
      expect(host.remainingMs, 45000);
      expect(guest.lastSeq, 0);
      expect(guest.room!.mode, GameMode.sharedCanvas);
      expect(guest.room!.phase, RoomPhase.lobby);
      expect(guest.remainingMs, isNull);
      expect(guest.status, RoomConnectionStatus.reconnecting);

      // Backoff elapses: the client resubscribes and gets a full snapshot.
      backoff.completeNext();
      await _waitFor(
        () =>
            server.watchCalls == 3 &&
            guest.status == RoomConnectionStatus.connected,
      );

      expect(guest.lastSeq, 3);
      expect(guest.room!.mode, GameMode.soloCanvasAi);
      expect(guest.room!.phase, RoomPhase.playing);
      expect(guest.room!.players.map((p) => p.nickname), ['Host', 'Guest']);
      expect(guest.endsAtServerTimeMs, 2060000);
      expect(guest.remainingMs, 45000);
      expect(guest.lastError, isNull);

      // Both clients now receive the next incremental event at seq 4.
      server.emitTimerSync(remainingMs: 44000);
      await _waitFor(
        () =>
            host.remainingMs == 44000 &&
            guest.remainingMs == 44000 &&
            guest.lastSeq == 4,
      );
      expect(host.lastSeq, 4);
      expect(server.watchCalls, 3, reason: 'host never reconnected');
    },
  );

  test(
    'a dropped WebSocket closes all streams and every client resubscribes with backoff',
    () async {
      final server = _FakeRoomServer(_lobbyRoom());
      final delays = <Duration>[];
      final host = _clientFor(server, host: true, recordedDelays: delays);
      final guest = _clientFor(server, host: false, recordedDelays: delays);
      addTearDown(host.close);
      addTearDown(guest.close);

      host.start();
      guest.start();
      await _waitFor(
        () =>
            host.status == RoomConnectionStatus.connected &&
            guest.status == RoomConnectionStatus.connected,
      );

      // While no client is subscribed, the server state moves ahead.
      server.changeModeDirect(GameMode.pickAndGuess);
      expect(server.seq, 1);

      // One WebSocket drop closes both active streams.
      server.disconnectAll();
      await _waitFor(
        () =>
            server.watchCalls == 4 &&
            host.status == RoomConnectionStatus.connected &&
            guest.status == RoomConnectionStatus.connected,
      );

      expect(delays, [
        const Duration(milliseconds: 250),
        const Duration(milliseconds: 250),
      ]);
      expect(host.lastSeq, 1);
      expect(guest.lastSeq, 1);
      expect(host.room!.mode, GameMode.pickAndGuess);
      expect(guest.room!.mode, GameMode.pickAndGuess);
    },
  );

  test(
    'a sequence gap triggers an immediate resubscribe and the fresh snapshot replaces local state',
    () async {
      final server = _FakeRoomServer(_lobbyRoom());
      final delays = <Duration>[];
      final client = _clientFor(server, host: true, recordedDelays: delays);
      addTearDown(client.close);

      client.start();
      await _waitFor(() => client.status == RoomConnectionStatus.connected);
      expect(server.watchCalls, 1);
      expect(client.lastSeq, 0);

      // Simulate an event whose seq skipped seq 1. It must not be applied.
      server.publishRaw(
        ModeChanged(seq: 2, mode: GameMode.pickAndGuess),
      );
      await _waitFor(
        () =>
            server.watchCalls == 2 &&
            client.status == RoomConnectionStatus.connected,
      );

      expect(delays, isEmpty, reason: 'a gap resubscribes without backoff');
      expect(client.lastSeq, 0);
      expect(client.room!.mode, GameMode.sharedCanvas);

      // A stale/duplicate event with seq <= lastSeq is ignored.
      server.publishRaw(
        ModeChanged(seq: 0, mode: GameMode.soloCanvasAi),
      );
      await _flush();
      expect(server.watchCalls, 2);
      expect(client.lastSeq, 0);
      expect(client.room!.mode, GameMode.sharedCanvas);

      // Normal events work again from the snapshot baseline.
      server.changeModeDirect(GameMode.soloCanvasAi);
      server.publishRaw(ModeChanged(seq: 1, mode: GameMode.soloCanvasAi));
      await _waitFor(() => client.lastSeq == 1);
      expect(client.room!.mode, GameMode.soloCanvasAi);
    },
  );

  test(
    'reconnect attempts use exponential backoff capped at the maximum and stop after close',
    () async {
      final transport = _StubTransport(
        (_, _) => Stream<RoomEvent>.error(StateError('offline')),
      );
      final backoff = _RecordingDelay();
      final client = RoomRealtimeClient(
        transport: transport,
        roomCode: _code,
        playerId: _hostId,
        playerToken: _hostToken,
        initialReconnectDelay: const Duration(milliseconds: 100),
        maxReconnectDelay: const Duration(milliseconds: 500),
        backoffMultiplier: 2,
        delay: backoff.call,
      );
      addTearDown(client.close);

      client.start();
      await _waitFor(() => backoff.delays.length == 1);
      expect(transport.watchCalls, 1);
      expect(client.status, RoomConnectionStatus.reconnecting);

      for (final expectedCount in [2, 3, 4]) {
        backoff.completeNext();
        await _waitFor(() => backoff.delays.length == expectedCount);
      }
      expect(backoff.delays, const [
        Duration(milliseconds: 100),
        Duration(milliseconds: 200),
        Duration(milliseconds: 400),
        Duration(milliseconds: 500),
      ]);

      // A fifth attempt is also capped at 500 ms and is still pending.
      backoff.completeNext();
      await _waitFor(() => backoff.delays.length == 5);
      expect(backoff.delays.last, const Duration(milliseconds: 500));
      expect(transport.watchCalls, 5);

      // Closing while a backoff delay is pending cancels the reconnect.
      await client.close();
      expect(client.status, RoomConnectionStatus.closed);
      backoff.completeAll();
      await _flush();
      expect(transport.watchCalls, 5);
    },
  );

  test(
    'a terminal RoomException fails without retrying',
    () async {
      final transport = _StubTransport(
        (_, _) => Stream<RoomEvent>.error(
          RoomException(
            error: RoomErrorCode.invalidToken,
            message: 'The player token is not valid for this room.',
          ),
        ),
      );
      final delays = <Duration>[];
      final client = RoomRealtimeClient(
        transport: transport,
        roomCode: _code,
        playerId: _hostId,
        playerToken: _hostToken,
        delay: (duration) async => delays.add(duration),
      );
      addTearDown(client.close);

      client.start();
      await _waitFor(() => client.status == RoomConnectionStatus.failed);

      expect(client.lastError, isA<RoomException>());
      expect(
        (client.lastError! as RoomException).error,
        RoomErrorCode.invalidToken,
      );
      expect(transport.watchCalls, 1);
      expect(delays, isEmpty);
    },
  );

  test(
    'when the host ends the room then both clients close their streams and stop reconnecting',
    () async {
      final server = _FakeRoomServer(_lobbyRoom());
      final delays = <Duration>[];
      final host = _clientFor(server, host: true, recordedDelays: delays);
      final guest = _clientFor(server, host: false, recordedDelays: delays);
      addTearDown(host.close);
      addTearDown(guest.close);

      host.start();
      guest.start();
      await _waitFor(
        () =>
            host.status == RoomConnectionStatus.connected &&
            guest.status == RoomConnectionStatus.connected,
      );

      await host.endRoom();
      await _waitFor(
        () =>
            host.status == RoomConnectionStatus.closed &&
            guest.status == RoomConnectionStatus.closed,
      );

      expect(host.room, isNull);
      expect(guest.room, isNull);
      expect(host.remainingMs, isNull);
      expect(host.lastSeq, 1);
      expect(guest.lastSeq, 1);
      expect(delays, isEmpty);
      expect(server.watchCalls, 2);
      await _waitFor(() => server.activeWatcherCount == 0);
    },
  );

  test(
    'the countdown comes only from server timestamps and remainingMs values',
    () async {
      // Far outside any plausible local clock; the client must not care.
      const serverTimeMs = 4000000000000;
      const endsAtMs = serverTimeMs + 90000;
      final server = _FakeRoomServer(
        _lobbyRoom(durationSeconds: 90).copyWith(
          phase: RoomPhase.playing,
          endsAtServerTimeMs: endsAtMs,
        ),
        seq: 7,
        serverNowMs: serverTimeMs,
      );
      final client = _clientFor(server, host: true);
      addTearDown(client.close);

      client.start();
      await _waitFor(() => client.status == RoomConnectionStatus.connected);

      expect(client.lastSeq, 7);
      expect(client.remainingMs, 90000);
      expect(client.endsAtServerTimeMs, endsAtMs);
      expect(client.room!.phase, RoomPhase.playing);

      server.emitTimerSync(
        remainingMs: 87000,
        serverTimeMs: serverTimeMs + 3000,
      );
      await _waitFor(() => client.remainingMs == 87000);
      expect(client.lastSeq, 8);
      expect(client.endsAtServerTimeMs, endsAtMs);

      server.emitGameEnded();
      await _waitFor(() => client.room!.phase == RoomPhase.finished);
      expect(client.remainingMs, 0);
      expect(client.endsAtServerTimeMs, isNull);
      expect(client.lastSeq, 9);
    },
  );

  test(
    'being kicked closes this client and stops reconnecting while others keep watching',
    () async {
      final server = _FakeRoomServer(_lobbyRoom());
      final delays = <Duration>[];
      final host = _clientFor(server, host: true, recordedDelays: delays);
      final guest = _clientFor(server, host: false, recordedDelays: delays);
      addTearDown(host.close);
      addTearDown(guest.close);

      host.start();
      guest.start();
      await _waitFor(
        () =>
            host.status == RoomConnectionStatus.connected &&
            guest.status == RoomConnectionStatus.connected,
      );

      await host.kickPlayer(_guestId);
      await _waitFor(() => guest.status == RoomConnectionStatus.closed);
      await _waitFor(() => host.lastSeq == 1);

      expect(guest.room!.players.map((p) => p.playerId), [_hostId]);
      expect(host.room!.players.map((p) => p.playerId), [_hostId]);
      expect(host.status, RoomConnectionStatus.connected);
      expect(delays, isEmpty);
      expect(server.watchCalls, 2);
    },
  );
}

Future<void> _flush([int turns = 8]) async {
  for (var i = 0; i < turns; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<void> _waitFor(
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 2),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('Timed out waiting for condition.');
    }
    await Future<void>.delayed(const Duration(milliseconds: 1));
  }
}

class _FakeRoomServer {
  _FakeRoomServer(this.room, {this.seq = 0, this.serverNowMs = 1000000});

  Room room;
  int seq;
  int serverNowMs;
  int watchCalls = 0;
  final List<_FakeWatcher> _active = [];

  int get activeWatcherCount => _active.length;

  Stream<RoomEvent> openWatch(String code, String token) {
    watchCalls++;
    late final _FakeWatcher watcher;
    late final StreamController<RoomEvent> controller;
    controller = StreamController<RoomEvent>(
      onListen: () {
        controller.add(
          RoomSnapshot(
            seq: seq,
            room: room.copyWith(),
            serverTimeMs: serverNowMs,
            strokes: const [],
            gallery: const [],
            wordChoices: const [],
            scores: const [],
            correctPlayerIds: const [],
          ),
        );
      },
      onCancel: () {
        _active.remove(watcher);
      },
    );
    watcher = _FakeWatcher(controller, token);
    _active.add(watcher);
    return controller.stream;
  }

  int _nextSeq() => ++seq;

  RoomSnapshot snapshot() => RoomSnapshot(
    seq: seq,
    room: room.copyWith(),
    serverTimeMs: serverNowMs,
    strokes: const [],
    gallery: const [],
    wordChoices: const [],
    scores: const [],
    correctPlayerIds: const [],
  );

  void _broadcast(RoomEvent event) {
    for (final watcher in List<_FakeWatcher>.of(_active)) {
      watcher.add(event);
    }
  }

  void publishRaw(RoomEvent event) => _broadcast(event);

  Future<Room> startGame(String token) async {
    final durationMs = room.durationSeconds * 1000;
    final endsAt = serverNowMs + durationMs;
    room = room.copyWith(phase: RoomPhase.playing, endsAtServerTimeMs: endsAt);
    _broadcast(
      GameStarted(
        seq: _nextSeq(),
        word: 'apple',
        endsAtServerTimeMs: endsAt,
        remainingMs: durationMs,
        serverTimeMs: serverNowMs,
      ),
    );
    return room.copyWith();
  }

  Future<Room> changeMode(String token, GameMode mode) async {
    room = room.copyWith(mode: mode);
    _broadcast(ModeChanged(seq: _nextSeq(), mode: mode));
    return room.copyWith();
  }

  void changeModeDirect(GameMode mode) {
    room = room.copyWith(mode: mode);
    _nextSeq();
  }

  Future<Room> kickPlayer(String token, UuidValue targetPlayerId) async {
    room = room.copyWith(
      players: [
        for (final player in room.players)
          if (player.playerId != targetPlayerId) player,
      ],
    );
    _broadcast(PlayerKicked(seq: _nextSeq(), playerId: targetPlayerId));
    return room.copyWith();
  }

  Future<void> endRoom(String token) async {
    _broadcast(RoomEnded(seq: _nextSeq()));
    final watchers = List<_FakeWatcher>.of(_active);
    _active.clear();
    for (final watcher in watchers) {
      watcher.close();
    }
  }

  void emitTimerSync({required int remainingMs, int? serverTimeMs}) {
    final endsAt = room.endsAtServerTimeMs!;
    serverNowMs = serverTimeMs ?? endsAt - remainingMs;
    _broadcast(
      TimerSync(
        seq: _nextSeq(),
        endsAtServerTimeMs: endsAt,
        remainingMs: remainingMs,
        serverTimeMs: serverNowMs,
      ),
    );
  }

  void emitGameEnded() {
    room = room.copyWith(phase: RoomPhase.finished, endsAtServerTimeMs: null);
    _broadcast(GameEnded(seq: _nextSeq(), serverTimeMs: serverNowMs));
  }

  void disconnectToken(String token) {
    final dropped = [
      for (final watcher in _active)
        if (watcher.token == token) watcher,
    ];
    for (final watcher in dropped) {
      _active.remove(watcher);
      watcher.disconnect();
    }
  }

  void disconnectAll() {
    final dropped = List<_FakeWatcher>.of(_active);
    _active.clear();
    for (final watcher in dropped) {
      watcher.disconnect();
    }
  }
}

class _FakeWatcher {
  _FakeWatcher(this.controller, this.token);

  final StreamController<RoomEvent> controller;
  final String token;

  void add(RoomEvent event) {
    if (!controller.isClosed) controller.add(event);
  }

  void disconnect() {
    if (controller.isClosed) return;
    controller.addError(StateError('WebSocket closed'));
    controller.close();
  }

  void close() {
    if (!controller.isClosed) controller.close();
  }
}

class _FakeTransport implements RoomRealtimeTransport {
  _FakeTransport(this.server);

  final _FakeRoomServer server;

  @override
  Stream<RoomEvent> watchRoom(String code, String playerToken) =>
      server.openWatch(code, playerToken);

  @override
  Future<Room> startGame(String code, String playerToken) =>
      server.startGame(playerToken);

  @override
  Future<Room> changeMode(String code, String playerToken, GameMode mode) =>
      server.changeMode(playerToken, mode);

  @override
  Future<Room> kickPlayer(
    String code,
    String playerToken,
    UuidValue targetPlayerId,
  ) => server.kickPlayer(playerToken, targetPlayerId);

  @override
  Future<void> endRoom(String code, String playerToken) =>
      server.endRoom(playerToken);

  @override
  Future<void> submitStrokeBatch(
    String code,
    String playerToken,
    StrokeBatchInput batch,
  ) => throw UnimplementedError();

  @override
  Future<String> undoStroke(String code, String playerToken) =>
      throw UnimplementedError();

  @override
  Future<void> clearCanvas(String code, String playerToken) =>
      throw UnimplementedError();

  @override
  Future<void> leaveRoom(String code, String playerToken) =>
      throw UnimplementedError();

  @override
  Future<void> submitSoloDrawing(
    String code,
    String playerToken,
    ByteData imagePng,
  ) => throw UnimplementedError();

  @override
  Future<Room> setPickAndGuessCycles(
    String code,
    String playerToken,
    int cycles,
  ) => throw UnimplementedError();

  @override
  Future<void> choosePickWord(
    String code,
    String playerToken,
    String word,
  ) => throw UnimplementedError();

  @override
  Future<List<String>> getWordChoices(String code, String playerToken) =>
      throw UnimplementedError();

  @override
  Future<String> getDrawerWord(String code, String playerToken) =>
      throw UnimplementedError();

  @override
  Future<bool> submitGuess(String code, String playerToken, String guess) =>
      throw UnimplementedError();

  @override
  Future<RoomSession> createRoom(
    String nickname,
    GameMode mode,
    int durationSeconds,
  ) => throw UnimplementedError();

  @override
  Future<RoomSession> joinRoom(
    String code,
    String nickname, {
    String? playerToken,
  }) => throw UnimplementedError();
}

class _StubTransport implements RoomRealtimeTransport {
  _StubTransport(this._watch);

  final Stream<RoomEvent> Function(String code, String token) _watch;
  int watchCalls = 0;

  @override
  Stream<RoomEvent> watchRoom(String code, String playerToken) {
    watchCalls++;
    return _watch(code, playerToken);
  }

  @override
  Future<RoomSession> createRoom(
    String nickname,
    GameMode mode,
    int durationSeconds,
  ) => throw UnimplementedError();

  @override
  Future<RoomSession> joinRoom(
    String code,
    String nickname, {
    String? playerToken,
  }) => throw UnimplementedError();

  @override
  Future<Room> startGame(String code, String playerToken) =>
      throw UnimplementedError();

  @override
  Future<Room> changeMode(String code, String playerToken, GameMode mode) =>
      throw UnimplementedError();

  @override
  Future<Room> kickPlayer(
    String code,
    String playerToken,
    UuidValue targetPlayerId,
  ) => throw UnimplementedError();

  @override
  Future<void> endRoom(String code, String playerToken) =>
      throw UnimplementedError();

  @override
  Future<void> submitStrokeBatch(
    String code,
    String playerToken,
    StrokeBatchInput batch,
  ) => throw UnimplementedError();

  @override
  Future<String> undoStroke(String code, String playerToken) =>
      throw UnimplementedError();

  @override
  Future<void> clearCanvas(String code, String playerToken) =>
      throw UnimplementedError();

  @override
  Future<void> leaveRoom(String code, String playerToken) =>
      throw UnimplementedError();

  @override
  Future<void> submitSoloDrawing(
    String code,
    String playerToken,
    ByteData imagePng,
  ) => throw UnimplementedError();

  @override
  Future<Room> setPickAndGuessCycles(
    String code,
    String playerToken,
    int cycles,
  ) => throw UnimplementedError();

  @override
  Future<void> choosePickWord(
    String code,
    String playerToken,
    String word,
  ) => throw UnimplementedError();

  @override
  Future<List<String>> getWordChoices(String code, String playerToken) =>
      throw UnimplementedError();

  @override
  Future<String> getDrawerWord(String code, String playerToken) =>
      throw UnimplementedError();

  @override
  Future<bool> submitGuess(String code, String playerToken, String guess) =>
      throw UnimplementedError();
}

class _RecordingDelay {
  final List<Duration> delays = [];
  final List<Completer<void>> _pending = [];

  Future<void> call(Duration duration) {
    delays.add(duration);
    final completer = Completer<void>();
    _pending.add(completer);
    return completer.future;
  }

  void completeNext() {
    final completer = _pending.removeAt(0);
    if (!completer.isCompleted) completer.complete();
  }

  void completeAll() {
    final pending = List<Completer<void>>.of(_pending);
    _pending.clear();
    for (final completer in pending) {
      if (!completer.isCompleted) completer.complete();
    }
  }
}
