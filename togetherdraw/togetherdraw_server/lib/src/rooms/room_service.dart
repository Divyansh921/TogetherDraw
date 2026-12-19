import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import 'join_rate_limiter.dart';
import 'nickname.dart';
import 'room_code.dart';
import 'room_rules.dart';

typedef RoomClock = DateTime Function();

/// Publishes one room event. Production uses Serverpod's server-event system
/// (`MessageCentral.postMessage`); tests can inject a synchronous recorder.
typedef RoomEventPublisher =
    FutureOr<void> Function(String code, RoomEvent event);

/// In-memory, server-authoritative room registry.
///
/// The server is the single source of truth: host status is derived from the
/// player token, never from anything the client claims. Rooms live only in
/// memory and expire after [inactivityTimeout] without successful activity.
///
/// Every state change gets a per-room monotonically increasing [RoomEvent.seq]
/// and is published to [roomChannel]. `watchRoom` sends a `RoomSnapshot` first
/// and then forwards events from that channel whose `seq` is newer.
class RoomService {
  RoomService({
    Random? codeRandom,
    RoomClock? clock,
    JoinRateLimiter? joinRateLimiter,
    RoomEventPublisher? eventPublisher,
    this.inactivityTimeout = roomInactivityTimeout,
    this.sweepInterval = roomSweepInterval,
    this.timerSyncInterval = roomTimerSyncInterval,
    this.enableTimers = true,
  }) : _codeRandom = codeRandom ?? Random.secure(),
       _tokenRandom = Random.secure(),
       _clock = clock ?? DateTime.now,
       _joinLimiter = joinRateLimiter ?? JoinRateLimiter(clock: clock),
       _eventPublisher = eventPublisher ?? _publishToMessageCentral;

  /// Process-wide instance used by the endpoints.
  static final RoomService instance = RoomService();

  static const int _maxCodeAttempts = 100;

  final Random _codeRandom;
  final Random _tokenRandom;
  final RoomClock _clock;
  final JoinRateLimiter _joinLimiter;
  final RoomEventPublisher _eventPublisher;
  final Duration inactivityTimeout;
  final Duration sweepInterval;
  final Duration timerSyncInterval;

  /// Disabled in most unit tests so no real timer outlives a test.
  final bool enableTimers;

  final Map<String, _RoomState> _rooms = {};
  Timer? _sweeper;

  int get activeRoomCount => _rooms.length;

  bool hasActiveRoom(String code) => _rooms.containsKey(code);

  static Future<void> _publishToMessageCentral(String code, RoomEvent event) =>
      Serverpod.instance.server.messageCentral.postMessage(
        roomChannel(code),
        event,
        scope: MessageScope.local,
      );

  // ---------------------------------------------------------------------------
  // Background expiry
  // ---------------------------------------------------------------------------

  /// Starts the periodic cleanup timer. Safe to call more than once.
  void startSweeper() {
    if (_sweeper != null) return;
    _sweeper = Timer.periodic(sweepInterval, (_) => sweepExpiredRooms());
  }

  void stopSweeper() {
    _sweeper?.cancel();
    _sweeper = null;
  }

  /// Drops every room whose last successful activity is at least
  /// [inactivityTimeout] ago. Returns the number of rooms removed.
  int sweepExpiredRooms() {
    final now = _clock();
    final expired = [
      for (final room in _rooms.values)
        if (_isExpired(room, now)) room,
    ];
    for (final room in expired) {
      _expireRoom(room);
    }
    return expired.length;
  }

  /// Clears all rooms, tokens, timers and rate-limit state. Intended for tests.
  void reset() {
    stopSweeper();
    for (final room in _rooms.values) {
      room.timer?.cancel();
      room.timer = null;
    }
    _rooms.clear();
    _joinLimiter.reset();
  }

  // ---------------------------------------------------------------------------
  // Room lifecycle
  // ---------------------------------------------------------------------------

  RoomSession createRoom({
    required String nickname,
    required GameMode mode,
    required int durationSeconds,
  }) {
    if (!allowedRoundDurations.contains(durationSeconds)) {
      throw RoomException(
        error: RoomErrorCode.invalidDuration,
        message:
            'durationSeconds must be one of ${allowedRoundDurations.join(', ')}.',
      );
    }
    final hostNickname = normalizeNickname(nickname);

    // Free codes/tokens of expired rooms before allocating a code.
    sweepExpiredRooms();

    final now = _clock();
    final host = _PlayerState(
      playerId: const Uuid().v4obj(),
      nickname: hostNickname,
      token: _generateToken(),
    );
    final room = _RoomState(
      code: _generateUniqueRoomCode(),
      hostPlayerId: host.playerId,
      phase: RoomPhase.lobby,
      mode: mode,
      durationSeconds: durationSeconds,
      createdAt: now,
      lastActivityAt: now,
      players: [host],
    );
    _rooms[room.code] = room;
    return room.sessionFor(host);
  }

  RoomSession joinRoom({
    required String code,
    required String nickname,
    required String clientIp,
    String? playerToken,
  }) {
    _joinLimiter.checkAndRecord(clientIp);

    if (!isValidRoomCode(code)) {
      throw RoomException(
        error: RoomErrorCode.invalidRoomCode,
        message: 'Room code must be exactly 6 digits.',
      );
    }

    final room = _activeRoom(code);
    if (room == null) {
      throw RoomException(
        error: RoomErrorCode.roomNotFound,
        message: 'No active room with code $code.',
      );
    }

    // Rejoin path: a valid token for this room is the only way back in once
    // the game has started, and it never creates a second player.
    if (playerToken != null) {
      final existing = room.playerByToken(playerToken);
      if (existing == null) {
        throw RoomException(
          error: RoomErrorCode.invalidToken,
          message: 'The player token is not valid for this room.',
        );
      }
      _touch(room);
      return room.sessionFor(existing);
    }

    if (room.phase != RoomPhase.lobby) {
      throw RoomException(
        error: RoomErrorCode.gameAlreadyStarted,
        message: 'The game has already started. Rejoin with your player token.',
      );
    }

    if (room.players.length >= maxPlayersPerRoom) {
      throw RoomException(
        error: RoomErrorCode.roomFull,
        message: 'The room is full (max $maxPlayersPerRoom players).',
      );
    }

    final normalized = normalizeNickname(nickname);
    final unique = uniqueNickname(
      normalized,
      room.players.map((player) => player.nickname),
    );
    final player = _PlayerState(
      playerId: const Uuid().v4obj(),
      nickname: unique,
      token: _generateToken(),
    );
    room.players.add(player);
    _touch(room);
    _emit(
      room,
      PlayerJoined(
        seq: _nextSeq(room),
        player: player.toModel(isHost: false),
      ),
    );
    return room.sessionFor(player);
  }

  // ---------------------------------------------------------------------------
  // Realtime watch stream
  // ---------------------------------------------------------------------------

  /// Validates the watcher and returns the snapshot that must be sent before
  /// any incremental event. Also settles a round whose deadline has passed.
  RoomWatchStart beginWatch({required String code, required String token}) {
    final room = _requireRoom(code);
    final player = room.playerByToken(token);
    if (player == null) {
      throw RoomException(
        error: RoomErrorCode.invalidToken,
        message: 'The player token is not valid for this room.',
      );
    }
    _touch(room);
    return RoomWatchStart(
      code: room.code,
      playerId: player.playerId,
      snapshot: RoomSnapshot(
        seq: room.seq,
        room: room.toModel(),
        serverTimeMs: _clock().millisecondsSinceEpoch,
      ),
    );
  }

  /// Streams the current snapshot followed by incremental room events.
  ///
  /// Uses the Serverpod 4.2 server-event system: `session.messages.createStream`
  /// registers a listener on the room channel. The `onCancel` handler cancels
  /// that subscription, which removes the listener from MessageCentral.
  Stream<RoomEvent> watchRoom(
    Session session, {
    required String code,
    required String token,
  }) {
    late final StreamController<RoomEvent> controller;
    StreamSubscription<RoomEvent>? updatesSubscription;
    var stopped = false;

    Future<void> stop() async {
      if (stopped) return;
      stopped = true;
      final subscription = updatesSubscription;
      updatesSubscription = null;
      await subscription?.cancel();
    }

    void finish() {
      if (stopped) return;
      unawaited(stop().whenComplete(controller.close));
    }

    controller = StreamController<RoomEvent>(
      onListen: () {
        final RoomWatchStart start;
        try {
          start = beginWatch(code: code, token: token);
        } on RoomException catch (error, stackTrace) {
          controller.addError(error, stackTrace);
          stopped = true;
          unawaited(controller.close());
          return;
        }

        var lastSeq = start.snapshot.seq;
        updatesSubscription = session.messages
            .createStream<RoomEvent>(roomChannel(start.code))
            .listen(
              (event) {
                if (stopped || event.seq <= lastSeq) return;
                lastSeq = event.seq;
                controller.add(event);

                final kickedSelf =
                    event is PlayerKicked && event.playerId == start.playerId;
                if (event is RoomEnded || kickedSelf) {
                  finish();
                }
              },
              onError: (Object error, StackTrace stackTrace) {
                if (stopped) return;
                controller.addError(error, stackTrace);
                finish();
              },
              onDone: () {
                if (stopped) return;
                finish();
              },
            );

        // Creating the channel stream and emitting the snapshot happen in the
        // same synchronous turn, so no event can fall between them.
        if (!stopped) {
          controller.add(start.snapshot);
        }
      },
      onCancel: stop,
    );

    return controller.stream;
  }

  // ---------------------------------------------------------------------------
  // Host-only actions (always verified through the player token)
  // ---------------------------------------------------------------------------

  Room startGame({required String code, required String token}) {
    final room = _requireRoom(code);
    _requireHost(room, token);
    _requireLobby(room, action: 'start the game');

    final nowMs = _clock().millisecondsSinceEpoch;
    final durationMs = room.durationSeconds * 1000;
    final endsAtMs = nowMs + durationMs;
    room.phase = RoomPhase.playing;
    room.endsAtServerTimeMs = endsAtMs;
    _touch(room);
    _emit(
      room,
      GameStarted(
        seq: _nextSeq(room),
        endsAtServerTimeMs: endsAtMs,
        remainingMs: durationMs,
        serverTimeMs: nowMs,
      ),
    );
    _scheduleTimer(room);
    return room.toModel();
  }

  Room changeMode({
    required String code,
    required String token,
    required GameMode mode,
  }) {
    final room = _requireRoom(code);
    _requireHost(room, token);
    _requireLobby(room, action: 'change the mode');
    room.mode = mode;
    _touch(room);
    _emit(room, ModeChanged(seq: _nextSeq(room), mode: mode));
    return room.toModel();
  }

  Room kickPlayer({
    required String code,
    required String token,
    required UuidValue targetPlayerId,
  }) {
    final room = _requireRoom(code);
    _requireHost(room, token);
    _requireLobby(room, action: 'kick a player');
    final target = room.playerById(targetPlayerId);
    if (target == null) {
      throw RoomException(
        error: RoomErrorCode.playerNotFound,
        message: 'No player with id ${targetPlayerId.uuid} is in this room.',
      );
    }
    if (target.playerId == room.hostPlayerId) {
      throw RoomException(
        error: RoomErrorCode.cannotKickHost,
        message: 'The host cannot be kicked. End the room instead.',
      );
    }
    room.players.remove(target);
    _touch(room);
    _emit(room, PlayerKicked(seq: _nextSeq(room), playerId: target.playerId));
    return room.toModel();
  }

  void endRoom({required String code, required String token}) {
    final room = _requireRoom(code);
    _requireHost(room, token);
    _rooms.remove(room.code);
    room.timer?.cancel();
    room.timer = null;
    _emit(room, RoomEnded(seq: _nextSeq(room)));
  }

  // ---------------------------------------------------------------------------
  // Server-owned round clock
  // ---------------------------------------------------------------------------

  void _scheduleTimer(_RoomState room) {
    room.timer?.cancel();
    room.timer = null;
    if (!enableTimers || room.phase != RoomPhase.playing) return;
    room.timer = Timer.periodic(timerSyncInterval, (_) => _onTimerTick(room));
  }

  void _onTimerTick(_RoomState room) {
    if (_rooms[room.code] != room || room.phase != RoomPhase.playing) {
      room.timer?.cancel();
      room.timer = null;
      return;
    }
    final nowMs = _clock().millisecondsSinceEpoch;
    final endsAtMs = room.endsAtServerTimeMs;
    if (endsAtMs == null) return;

    if (nowMs >= endsAtMs) {
      _finishGame(room, nowMs);
      return;
    }

    _emit(
      room,
      TimerSync(
        seq: _nextSeq(room),
        endsAtServerTimeMs: endsAtMs,
        remainingMs: endsAtMs - nowMs,
        serverTimeMs: nowMs,
      ),
    );
  }

  /// Transitions a running round to finished when the server clock reaches
  /// the deadline. Safe to call repeatedly.
  void _settleGameClock(_RoomState room) {
    if (room.phase != RoomPhase.playing) return;
    final endsAtMs = room.endsAtServerTimeMs;
    if (endsAtMs == null) return;
    final nowMs = _clock().millisecondsSinceEpoch;
    if (nowMs >= endsAtMs) {
      _finishGame(room, nowMs);
    }
  }

  void _finishGame(_RoomState room, int nowMs) {
    if (room.phase != RoomPhase.playing) return;
    room.phase = RoomPhase.finished;
    room.endsAtServerTimeMs = null;
    room.timer?.cancel();
    room.timer = null;
    _emit(room, GameEnded(seq: _nextSeq(room), serverTimeMs: nowMs));
  }

  // ---------------------------------------------------------------------------
  // Internals
  // ---------------------------------------------------------------------------

  _RoomState? _activeRoom(String code) {
    final room = _rooms[code];
    if (room == null) return null;
    if (_isExpired(room, _clock())) {
      _expireRoom(room);
      return null;
    }
    _settleGameClock(room);
    return room;
  }

  _RoomState _requireRoom(String code) {
    if (!isValidRoomCode(code)) {
      throw RoomException(
        error: RoomErrorCode.invalidRoomCode,
        message: 'Room code must be exactly 6 digits.',
      );
    }
    final room = _activeRoom(code);
    if (room == null) {
      throw RoomException(
        error: RoomErrorCode.roomNotFound,
        message: 'No active room with code $code.',
      );
    }
    return room;
  }

  _PlayerState _requireHost(_RoomState room, String token) {
    final player = room.playerByToken(token);
    if (player == null) {
      throw RoomException(
        error: RoomErrorCode.invalidToken,
        message: 'The player token is not valid for this room.',
      );
    }
    if (player.playerId != room.hostPlayerId) {
      throw RoomException(
        error: RoomErrorCode.notHost,
        message: 'Only the host can perform this action.',
      );
    }
    return player;
  }

  void _requireLobby(_RoomState room, {required String action}) {
    if (room.phase != RoomPhase.lobby) {
      throw RoomException(
        error: RoomErrorCode.invalidRoomState,
        message: 'Cannot $action after the game has started.',
      );
    }
  }

  bool _isExpired(_RoomState room, DateTime now) =>
      now.difference(room.lastActivityAt) >= inactivityTimeout;

  void _touch(_RoomState room) {
    room.lastActivityAt = _clock();
  }

  void _expireRoom(_RoomState room) {
    if (_rooms[room.code] != room) return;
    _rooms.remove(room.code);
    room.timer?.cancel();
    room.timer = null;
    _emit(room, RoomEnded(seq: _nextSeq(room)));
  }

  int _nextSeq(_RoomState room) => ++room.seq;

  void _emit(_RoomState room, RoomEvent event) {
    try {
      final result = _eventPublisher(room.code, event);
      if (result is Future<void>) {
        // Local delivery is synchronous; this only guards asynchronous
        // failures (for example during server shutdown) from surfacing as
        // unhandled errors. Room state remains authoritative.
        unawaited(
          result.then<void>((_) {}, onError: (Object _, StackTrace _) {}),
        );
      }
    } catch (_) {
      // Publishing is best-effort and must never roll back room state.
    }
  }

  String _generateUniqueRoomCode() {
    for (var attempt = 0; attempt < _maxCodeAttempts; attempt++) {
      final code = generateRoomCode(_codeRandom);
      if (!_rooms.containsKey(code)) {
        return code;
      }
    }
    throw StateError('Could not allocate a unique room code.');
  }

  String _generateToken() {
    final bytes = List<int>.generate(32, (_) => _tokenRandom.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }
}

/// Result of validating a watcher: the snapshot to send first and the
/// player id used to detect when this watcher is kicked.
class RoomWatchStart {
  RoomWatchStart({
    required this.code,
    required this.playerId,
    required this.snapshot,
  });

  final String code;
  final UuidValue playerId;
  final RoomSnapshot snapshot;
}

class _PlayerState {
  _PlayerState({
    required this.playerId,
    required this.nickname,
    required this.token,
  });

  final UuidValue playerId;
  final String nickname;
  final String token;

  Player toModel({required bool isHost}) =>
      Player(playerId: playerId, nickname: nickname, isHost: isHost);
}

class _RoomState {
  _RoomState({
    required this.code,
    required this.hostPlayerId,
    required this.phase,
    required this.mode,
    required this.durationSeconds,
    required this.createdAt,
    required this.lastActivityAt,
    required this.players,
  });

  final String code;
  final UuidValue hostPlayerId;
  RoomPhase phase;
  GameMode mode;
  final int durationSeconds;
  final DateTime createdAt;
  DateTime lastActivityAt;
  final List<_PlayerState> players;
  int seq = 0;
  int? endsAtServerTimeMs;
  Timer? timer;

  _PlayerState? playerByToken(String token) {
    for (final player in players) {
      if (player.token == token) return player;
    }
    return null;
  }

  _PlayerState? playerById(UuidValue playerId) {
    for (final player in players) {
      if (player.playerId == playerId) return player;
    }
    return null;
  }

  Room toModel() => Room(
    code: code,
    hostPlayerId: hostPlayerId,
    phase: phase,
    mode: mode,
    durationSeconds: durationSeconds,
    players: [
      for (final player in players)
        player.toModel(isHost: player.playerId == hostPlayerId),
    ],
    endsAtServerTimeMs: endsAtServerTimeMs,
  );

  RoomSession sessionFor(_PlayerState player) => RoomSession(
    room: toModel(),
    playerId: player.playerId,
    playerToken: player.token,
  );
}
