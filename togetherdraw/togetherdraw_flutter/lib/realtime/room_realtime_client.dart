import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:togetherdraw_client/togetherdraw_client.dart';

import 'room_realtime_transport.dart';

/// Lifecycle of the room watch stream.
enum RoomConnectionStatus {
  /// [RoomRealtimeClient.start] has not been called.
  idle,

  /// Opening the stream and waiting for the first snapshot.
  connecting,

  /// Snapshot received and incremental events are being applied.
  connected,

  /// Waiting for the backoff delay or waiting for a fresh snapshot.
  reconnecting,

  /// The room ended, this player was kicked, or the client was closed.
  closed,

  /// A terminal server rejection (for example an invalid token).
  failed,
}

/// Applies one room's server events and keeps the watch stream connected.
///
/// The client never invents state: every state change arrives as a
/// [RoomEvent] from the server. The countdown is rendered from the server's
/// `remainingMs` in [RoomSnapshot], [GameStarted] and [TimerSync]; the client
/// never computes the deadline from its own wall clock.
class RoomRealtimeClient extends ChangeNotifier {
  RoomRealtimeClient({
    required this.transport,
    required this.roomCode,
    required this.playerId,
    required this.playerToken,
    this.initialReconnectDelay = const Duration(milliseconds: 250),
    this.maxReconnectDelay = const Duration(seconds: 10),
    this.backoffMultiplier = 2,
    Future<void> Function(Duration)? delay,
  }) : _delay = delay ?? _defaultDelay {
    assert(initialReconnectDelay >= Duration.zero);
    assert(maxReconnectDelay >= initialReconnectDelay);
    assert(backoffMultiplier >= 1);
  }

  final RoomRealtimeTransport transport;
  final String roomCode;
  final UuidValue playerId;
  final String playerToken;
  final Duration initialReconnectDelay;
  final Duration maxReconnectDelay;
  final double backoffMultiplier;
  final Future<void> Function(Duration) _delay;

  StreamSubscription<RoomEvent>? _subscription;
  Room? _room;
  int? _lastSeq;
  int? _remainingMs;
  RoomConnectionStatus _status = RoomConnectionStatus.idle;
  Object? _lastError;
  int _attempt = 0;
  int _generation = 0;
  bool _started = false;
  bool _disposed = false;
  bool _terminal = false;
  bool _notifierDisposed = false;

  static Future<void> _defaultDelay(Duration duration) =>
      Future<void>.delayed(duration);

  // ---------------------------------------------------------------------------
  // Observable state
  // ---------------------------------------------------------------------------

  RoomConnectionStatus get status => _status;

  /// Latest authoritative room, or null before the first snapshot / after end.
  Room? get room => _room;

  /// Sequence number of the last snapshot or incremental event applied.
  int? get lastSeq => _lastSeq;

  /// Countdown to render, straight from the latest server event. Null when no
  /// round is running.
  int? get remainingMs => _remainingMs;

  /// Server epoch milliseconds when the current round ends, when playing.
  int? get endsAtServerTimeMs => _room?.endsAtServerTimeMs;

  /// Whether this client's player is the host, derived from the room snapshot.
  bool get isHost => _room?.hostPlayerId == playerId;

  /// Last error that caused a reconnect or terminal failure.
  Object? get lastError => _lastError;

  // ---------------------------------------------------------------------------
  // Connection lifecycle
  // ---------------------------------------------------------------------------

  /// Starts watching the room. Safe to call once; subsequent calls do nothing.
  void start() {
    if (_disposed || _started) return;
    _started = true;
    _connect();
  }

  /// Cancels the active stream subscription and stops all reconnect attempts.
  /// Use this when leaving the room screen.
  Future<void> close() async {
    if (_disposed) return;
    _disposed = true;
    _terminal = true;
    _generation++;
    final subscription = _subscription;
    _subscription = null;
    _status = RoomConnectionStatus.closed;
    await subscription?.cancel();
    if (!_notifierDisposed) {
      _notifierDisposed = true;
      notifyListeners();
      super.dispose();
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _terminal = true;
    _generation++;
    final subscription = _subscription;
    _subscription = null;
    unawaited(subscription?.cancel());
    _status = RoomConnectionStatus.closed;
    if (!_notifierDisposed) {
      _notifierDisposed = true;
      super.dispose();
    }
  }

  void _connect({bool reconnecting = false}) {
    if (_disposed || _terminal) return;
    final generation = ++_generation;
    _status = reconnecting || _attempt > 0
        ? RoomConnectionStatus.reconnecting
        : RoomConnectionStatus.connecting;
    _notify();

    final StreamSubscription<RoomEvent> subscription;
    try {
      subscription = transport
          .watchRoom(roomCode, playerToken)
          .listen(
            (event) => _onEvent(generation, event),
            onError: (Object error, StackTrace stackTrace) =>
                _onError(generation, error, stackTrace),
            onDone: () => _onDone(generation),
            cancelOnError: false,
          );
    } catch (error, stackTrace) {
      _onError(generation, error, stackTrace);
      return;
    }

    if (_disposed || _terminal || generation != _generation) {
      unawaited(subscription.cancel());
    } else {
      _subscription = subscription;
    }
  }

  void _onEvent(int generation, RoomEvent event) {
    if (_disposed || generation != _generation) return;

    if (event is RoomSnapshot) {
      _applySnapshot(event);
      _attempt = 0;
      _lastError = null;
      _status = RoomConnectionStatus.connected;
      _notify();
      return;
    }

    final lastSeq = _lastSeq;
    if (lastSeq == null) {
      // The protocol guarantees a snapshot first; recover if that is violated.
      _resubscribeForGap();
      return;
    }
    if (event.seq <= lastSeq) {
      // Duplicate or stale event from an old stream; ignore it.
      return;
    }
    if (event.seq != lastSeq + 1) {
      // A gap was detected. Cancel this stream and resubscribe; the server
      // answers a new watchRoom call with a full snapshot.
      _resubscribeForGap();
      return;
    }

    _lastSeq = event.seq;
    final isTerminal = _applyIncremental(event);
    if (isTerminal) {
      _terminal = true;
      _status = RoomConnectionStatus.closed;
      _cancelActive();
      _notify();
      return;
    }
    _notify();
  }

  void _onError(int generation, Object error, StackTrace stackTrace) {
    if (_disposed || generation != _generation) return;
    _lastError = error;

    if (error is RoomException) {
      // Token/room rejections cannot be fixed by retrying.
      _terminal = true;
      _status = RoomConnectionStatus.failed;
      _cancelActive();
      _notify();
      return;
    }

    _scheduleReconnect();
  }

  void _onDone(int generation) {
    if (_disposed || generation != _generation) return;
    if (_terminal) return;
    _scheduleReconnect();
  }

  /// Drops the current stream and schedules a new subscription after an
  /// exponential backoff delay. A dropped WebSocket closes all Serverpod
  /// streams, so every active client instance ends up here and resubscribes.
  void _scheduleReconnect() {
    final subscription = _subscription;
    _subscription = null;
    final generation = ++_generation;
    if (subscription != null) {
      unawaited(subscription.cancel());
    }
    if (_disposed || _terminal) return;

    _status = RoomConnectionStatus.reconnecting;
    _notify();

    final wait = _nextBackoffDelay();
    unawaited(_reconnectAfter(generation, wait));
  }

  Future<void> _reconnectAfter(int generation, Duration wait) async {
    await _delay(wait);
    if (_disposed || _terminal || generation != _generation) return;
    _connect(reconnecting: true);
  }

  Duration _nextBackoffDelay() {
    final factor = math.pow(backoffMultiplier, _attempt).toDouble();
    final rawMicros = (initialReconnectDelay.inMicroseconds * factor).round();
    final cappedMicros = rawMicros.clamp(0, maxReconnectDelay.inMicroseconds);
    _attempt++;
    return Duration(microseconds: cappedMicros);
  }

  /// A gap is not a connection failure, so reconnect right away (no backoff
  /// increment). Backoff still protects us if the new subscription fails.
  void _resubscribeForGap() {
    final subscription = _subscription;
    _subscription = null;
    _generation++;
    if (subscription != null) {
      unawaited(subscription.cancel());
    }
    if (_disposed || _terminal) return;
    _status = RoomConnectionStatus.reconnecting;
    _notify();
    _connect(reconnecting: true);
  }

  void _cancelActive() {
    _generation++;
    final subscription = _subscription;
    _subscription = null;
    if (subscription != null) {
      unawaited(subscription.cancel());
    }
  }

  void _notify() {
    if (!_disposed && !_notifierDisposed) {
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------------------
  // Applying server events
  // ---------------------------------------------------------------------------

  void _applySnapshot(RoomSnapshot snapshot) {
    _room = snapshot.room;
    _lastSeq = snapshot.seq;
    switch (snapshot.room.phase) {
      case RoomPhase.lobby:
        _remainingMs = null;
      case RoomPhase.playing:
        final endsAt = snapshot.room.endsAtServerTimeMs;
        _remainingMs = endsAt == null
            ? null
            : math.max(0, endsAt - snapshot.serverTimeMs);
      case RoomPhase.finished:
        _remainingMs = 0;
    }
  }

  /// Applies one in-order incremental event. Returns true when the server
  /// closed this player's participation (room ended or self kicked).
  bool _applyIncremental(RoomEvent event) {
    final room = _room;
    switch (event) {
      case RoomSnapshot():
        return false;
      case PlayerJoined():
        if (room != null) {
          _room = room.copyWith(players: [...room.players, event.player]);
        }
      case PlayerKicked():
        if (room != null) {
          _room = room.copyWith(
            players: [
              for (final player in room.players)
                if (player.playerId != event.playerId) player,
            ],
          );
        }
        if (event.playerId == playerId) {
          _remainingMs = null;
          return true;
        }
      case ModeChanged():
        if (room != null) {
          _room = room.copyWith(mode: event.mode);
        }
      case GameStarted():
        if (room != null) {
          _room = room.copyWith(
            phase: RoomPhase.playing,
            endsAtServerTimeMs: event.endsAtServerTimeMs,
          );
        }
        _remainingMs = event.remainingMs;
      case TimerSync():
        if (room != null &&
            room.endsAtServerTimeMs != event.endsAtServerTimeMs) {
          _room = room.copyWith(
            endsAtServerTimeMs: event.endsAtServerTimeMs,
          );
        }
        _remainingMs = event.remainingMs;
      case GameEnded():
        if (room != null) {
          _room = room.copyWith(
            phase: RoomPhase.finished,
            endsAtServerTimeMs: null,
          );
        }
        _remainingMs = 0;
      case RoomEnded():
        _room = null;
        _remainingMs = null;
        return true;
    }
    return false;
  }

  // ---------------------------------------------------------------------------
  // Client actions (all state changes still arrive through the stream)
  // ---------------------------------------------------------------------------

  Future<void> startGame() => _runAction(
    () => transport.startGame(roomCode, playerToken),
  );

  Future<void> changeMode(GameMode mode) => _runAction(
    () => transport.changeMode(roomCode, playerToken, mode),
  );

  Future<void> kickPlayer(UuidValue targetPlayerId) => _runAction(
    () => transport.kickPlayer(roomCode, playerToken, targetPlayerId),
  );

  Future<void> endRoom() => _runAction(
    () => transport.endRoom(roomCode, playerToken),
  );

  Future<void> _runAction(Future<Object?> Function() action) async {
    if (_disposed) {
      throw StateError('RoomRealtimeClient is closed.');
    }
    await action();
  }
}
