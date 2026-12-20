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
  String? _word;
  List<CanvasStroke> _strokes = const [];
  RoundResult? _result;
  List<SoloGalleryEntry> _gallery = const [];
  List<String> _wordChoices = const [];
  List<PlayerScore> _scores = const [];
  List<UuidValue> _correctPlayerIds = const [];
  List<PickGuessWrong> _wrongGuesses = const [];
  bool _leftSelf = false;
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

  /// Word picked by the server for the current or finished round; null in the
  /// lobby.
  String? get word => _word;

  /// Every stroke accepted so far in the current or finished round, in server
  /// order. Each stroke carries its author and server-assigned tint index.
  List<CanvasStroke> get strokes => _strokes;

  /// Team score, comment and final artwork once the server has scored the
  /// Mode 1 round; null before that.
  RoundResult? get result => _result;

  /// Mode 2 gallery once scoring finished, ordered lowest score first by the
  /// server. Empty before that.
  List<SoloGalleryEntry> get gallery => _gallery;

  /// Whether this is a Mode 2 solo-canvas room.
  bool get isSoloMode => _room?.mode == GameMode.soloCanvasAi;

  /// Server epoch milliseconds when the 5 s Mode 2 upload window closes;
  /// null outside the upload window.
  int? get uploadWindowEndsAtServerTimeMs =>
      _room?.uploadWindowEndsAtServerTimeMs;

  /// Whether the round is over and the upload window is still open with no
  /// gallery yet, so the client should export and upload its PNG.
  bool get isUploadWindowOpen =>
      isSoloMode &&
      _room?.phase == RoomPhase.finished &&
      _room?.uploadWindowEndsAtServerTimeMs != null &&
      _gallery.isEmpty;

  /// Whether the upload window closed and the server is still scoring.
  bool get isSoloScoring =>
      isSoloMode &&
      _room?.phase == RoomPhase.finished &&
      _room?.uploadWindowEndsAtServerTimeMs == null &&
      _gallery.isEmpty;

  /// Whether the Mode 2 gallery is ready.
  bool get hasGallery => _gallery.isNotEmpty;

  /// Whether this is a Mode 3 pick-and-guess room.
  bool get isPickAndGuessMode => _room?.mode == GameMode.pickAndGuess;

  /// Server-owned pick-and-guess turn; null outside an active or finished game.
  PickAndGuessTurn? get pickTurn => _room?.pickAndGuess;

  /// Current pick-and-guess stage; null outside a pick-and-guess game.
  PickAndGuessStage? get pickStage => _room?.pickAndGuess?.stage;

  /// Player who draws (or drew) the current turn.
  UuidValue? get pickDrawerId => _room?.pickAndGuess?.drawerPlayerId;

  /// Whether this player is the current drawer.
  bool get isPickDrawer => isPickAndGuessMode && pickDrawerId == playerId;

  /// Whether this player must choose one of the three private words.
  bool get isChoosingPickWord =>
      isPickDrawer && pickStage == PickAndGuessStage.choosing;

  /// Whether this player is drawing the current round.
  bool get isDrawingPickRound =>
      isPickDrawer && pickStage == PickAndGuessStage.drawing;

  /// Whether the round ended and the word is being revealed.
  bool get isPickReveal => pickStage == PickAndGuessStage.reveal;

  /// Whether every pick-and-guess turn has finished.
  bool get isPickGameFinished =>
      isPickAndGuessMode && pickStage == PickAndGuessStage.finished;

  /// Three private words offered to the current drawer during the choice
  /// window. Empty for everyone else and outside that window.
  List<String> get wordChoices => _wordChoices;

  /// Cumulative pick-and-guess scores, server-ordered by join order.
  List<PlayerScore> get scores => _scores;

  /// Players who already guessed the current round correctly.
  List<UuidValue> get correctPlayerIds => _correctPlayerIds;

  /// Wrong guesses broadcast by the server for the current round, oldest
  /// first. Correct guesses are never included.
  List<PickGuessWrong> get wrongGuesses => _wrongGuesses;

  /// Whether this player already guessed the current round correctly.
  bool get hasGuessedCorrectly => _correctPlayerIds.contains(playerId);

  /// Whether this player may submit a guess right now.
  bool get canGuess =>
      isPickAndGuessMode &&
      pickStage == PickAndGuessStage.drawing &&
      !isPickDrawer &&
      !hasGuessedCorrectly;

  /// Number of pick-and-guess cycles chosen by the host (1 to 3).
  int get pickCycles => _room?.pickAndGuessCycles ?? 1;

  /// Whether the round is running and the canvas accepts drawing input.
  bool get isPlaying => _room?.phase == RoomPhase.playing;

  /// Whether this client left the room itself.
  bool get hasLeft => _leftSelf;

  /// Index into the shared player tint palette for this player.
  int get tintIndex {
    final players = _room?.players;
    if (players != null) {
      for (final player in players) {
        if (player.playerId == playerId) return player.tintIndex;
      }
    }
    return 0;
  }

  /// Whether any committed stroke on the shared canvas belongs to this player.
  bool get hasOwnStroke =>
      _strokes.any((stroke) => stroke.playerId == playerId);

  /// Whether this player is the host, derived from the room snapshot and kept
  /// up to date by `HostChanged` events.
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
    _word = snapshot.word;
    _strokes = List<CanvasStroke>.unmodifiable(snapshot.strokes);
    _result = snapshot.result;
    _gallery = List<SoloGalleryEntry>.unmodifiable(snapshot.gallery);
    _wordChoices = List<String>.unmodifiable(snapshot.wordChoices);
    _scores = List<PlayerScore>.unmodifiable(snapshot.scores);
    _correctPlayerIds = List<UuidValue>.unmodifiable(
      snapshot.correctPlayerIds,
    );
    _wrongGuesses = const [];
    _leftSelf = false;
    switch (snapshot.room.phase) {
      case RoomPhase.lobby:
        _remainingMs = null;
      case RoomPhase.playing:
        final endsAt = snapshot.room.endsAtServerTimeMs;
        _remainingMs = endsAt == null
            ? null
            : math.max(0, endsAt - snapshot.serverTimeMs);
      case RoomPhase.finished:
        final uploadEndsAt = snapshot.room.uploadWindowEndsAtServerTimeMs;
        _remainingMs = uploadEndsAt == null
            ? 0
            : math.max(0, uploadEndsAt - snapshot.serverTimeMs);
    }
    if (isPickDrawer &&
        ((isChoosingPickWord && _wordChoices.isEmpty) ||
            (isDrawingPickRound && _word == null))) {
      unawaited(_loadPrivatePickData());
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
      case PlayerLeft():
        if (room != null) {
          _room = room.copyWith(
            players: [
              for (final player in room.players)
                if (player.playerId != event.playerId) player,
            ],
          );
        }
        if (event.playerId == playerId) {
          _room = null;
          _remainingMs = null;
          _leftSelf = true;
          return true;
        }
      case HostChanged():
        if (room != null) {
          _room = room.copyWith(
            hostPlayerId: event.hostPlayerId,
            players: [
              for (final player in room.players)
                player.copyWith(isHost: player.playerId == event.hostPlayerId),
            ],
          );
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
        _word = event.word;
        _strokes = const [];
        _result = null;
        _gallery = const [];
        _wordChoices = const [];
        _scores = const [];
        _correctPlayerIds = const [];
        _wrongGuesses = const [];
      case TimerSync():
        if (room != null &&
            room.phase == RoomPhase.playing &&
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
            uploadWindowEndsAtServerTimeMs: event.uploadWindowEndsAtMs,
          );
        }
        final uploadEndsAt = event.uploadWindowEndsAtMs;
        _remainingMs = uploadEndsAt == null
            ? 0
            : math.max(0, uploadEndsAt - event.serverTimeMs);
      case SoloScoringStarted():
        if (room != null) {
          _room = room.copyWith(uploadWindowEndsAtServerTimeMs: null);
        }
        _remainingMs = 0;
      case SoloGalleryReady():
        _gallery = List<SoloGalleryEntry>.unmodifiable(event.entries);
        if (room != null) {
          _room = room.copyWith(uploadWindowEndsAtServerTimeMs: null);
        }
        _remainingMs = 0;
      case StrokeBatchApplied():
        if (event.isFirst) {
          _strokes = List<CanvasStroke>.unmodifiable([
            ..._strokes,
            CanvasStroke(
              strokeId: event.strokeId,
              playerId: event.playerId,
              tintIndex: event.tintIndex,
              tool: event.tool,
              width: event.width,
              points: List<StrokePoint>.of(event.points),
            ),
          ]);
        } else {
          final index = _strokes.indexWhere(
            (stroke) => stroke.strokeId == event.strokeId,
          );
          if (index >= 0) {
            final existing = _strokes[index];
            final next = List<CanvasStroke>.of(_strokes);
            next[index] = CanvasStroke(
              strokeId: existing.strokeId,
              playerId: existing.playerId,
              tintIndex: existing.tintIndex,
              tool: existing.tool,
              width: existing.width,
              points: [...existing.points, ...event.points],
            );
            _strokes = List<CanvasStroke>.unmodifiable(next);
          }
        }
      case StrokeUndone():
        _strokes = List<CanvasStroke>.unmodifiable([
          for (final stroke in _strokes)
            if (stroke.strokeId != event.strokeId) stroke,
        ]);
      case CanvasCleared():
        _strokes = const [];
      case RoundScored():
        _result = event.result;
      case PickCyclesChanged():
        if (room != null) {
          _room = room.copyWith(pickAndGuessCycles: event.cycles);
        }
      case PickChoiceStarted():
        if (room != null) {
          _room = room.copyWith(
            phase: RoomPhase.playing,
            endsAtServerTimeMs: event.turn.stageEndsAtServerTimeMs,
            pickAndGuess: event.turn,
          );
        }
        _remainingMs = event.remainingMs;
        _word = null;
        _wordChoices = const [];
        _strokes = const [];
        _correctPlayerIds = const [];
        _wrongGuesses = const [];
      case PickWordChosen():
        if (room != null) {
          _room = room.copyWith(
            endsAtServerTimeMs: event.turn.stageEndsAtServerTimeMs,
            pickAndGuess: event.turn,
          );
        }
        _remainingMs = event.remainingMs;
        _word = null;
        _wordChoices = const [];
      case PickGuessWrong():
        final next = [..._wrongGuesses, event];
        _wrongGuesses = List<PickGuessWrong>.unmodifiable(
          next.length > 50 ? next.sublist(next.length - 50) : next,
        );
      case PickGuessCorrect():
        if (!_correctPlayerIds.contains(event.playerId)) {
          _correctPlayerIds = List<UuidValue>.unmodifiable([
            ..._correctPlayerIds,
            event.playerId,
          ]);
        }
      case PickRoundEnded():
        if (room != null) {
          _room = room.copyWith(
            endsAtServerTimeMs: event.turn.stageEndsAtServerTimeMs,
            pickAndGuess: event.turn,
          );
        }
        _word = event.word;
        _remainingMs = event.remainingMs;
        _wordChoices = const [];
        _scores = List<PlayerScore>.unmodifiable(event.scores);
      case PickGameEnded():
        if (room != null) {
          _room = room.copyWith(
            phase: RoomPhase.finished,
            endsAtServerTimeMs: null,
            pickAndGuess: event.turn,
          );
        }
        _remainingMs = 0;
        _wordChoices = const [];
        _scores = List<PlayerScore>.unmodifiable(event.scores);
      case RoomEnded():
        _room = null;
        _remainingMs = null;
        _word = null;
        _strokes = const [];
        _result = null;
        _gallery = const [];
        _wordChoices = const [];
        _scores = const [];
        _correctPlayerIds = const [];
        _wrongGuesses = const [];
        return true;
    }
    if (event is PickChoiceStarted || event is PickWordChosen) {
      if (isPickDrawer) unawaited(_loadPrivatePickData());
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

  /// Sends one batched chunk of raw stroke points for the shared canvas. The
  /// server assigns the author, tint, stroke order and any rejection.
  Future<void> submitStrokeBatch(StrokeBatchInput batch) => _runAction<void>(
    () => transport.submitStrokeBatch(roomCode, playerToken, batch),
  );

  /// Requests undo of this player's own last stroke. The canvas updates when
  /// the server broadcasts `StrokeUndone`.
  Future<String> undoStroke() => _runAction<String>(
    () => transport.undoStroke(roomCode, playerToken),
  );

  /// Requests a clear of the shared canvas (host only on the server).
  Future<void> clearCanvas() => _runAction<void>(
    () => transport.clearCanvas(roomCode, playerToken),
  );

  /// Uploads this player's final PNG during the Mode 2 upload window. The
  /// server validates it and broadcasts `SoloGalleryReady` once scored.
  Future<void> submitSoloDrawing(ByteData imagePng) => _runAction<void>(
    () => transport.submitSoloDrawing(roomCode, playerToken, imagePng),
  );

  /// Host-only lobby setting for the number of pick-and-guess cycles (1-3).
  Future<void> setPickAndGuessCycles(int cycles) => _runAction<void>(
    () => transport.setPickAndGuessCycles(roomCode, playerToken, cycles),
  );

  /// Chooses one of the three privately offered words as the current drawer.
  Future<void> choosePickWord(String word) => _runAction<void>(
    () => transport.choosePickWord(roomCode, playerToken, word),
  );

  /// Submits a guess for the current round. A correct guess is acknowledged
  /// through `PickGuessCorrect`; only the boolean result is returned here.
  Future<bool> submitGuess(String guess) => _runAction<bool>(
    () => transport.submitGuess(roomCode, playerToken, guess),
  );

  /// Fetches the three private words or the chosen word when this client is
  /// the drawer. Private failures are non-fatal; the next snapshot recovers.
  Future<void> _loadPrivatePickData() async {
    if (_disposed || !isPickDrawer) return;
    try {
      if (isChoosingPickWord) {
        final choices = await transport.getWordChoices(roomCode, playerToken);
        if (_disposed || !isChoosingPickWord) return;
        _wordChoices = List<String>.unmodifiable(choices);
        _notify();
      } else if (isDrawingPickRound) {
        final word = await transport.getDrawerWord(roomCode, playerToken);
        if (_disposed || !isDrawingPickRound) return;
        _word = word;
        _notify();
      }
    } catch (_) {
      // A private fetch can fail during a reconnect; the snapshot is the
      // authoritative fallback.
    }
  }

  /// Leaves the room. The server broadcasts `PlayerLeft` (and `HostChanged`
  /// to the remaining players when the host left) and closes this stream.
  Future<void> leaveRoom() => _runAction<void>(
    () => transport.leaveRoom(roomCode, playerToken),
  );

  Future<T> _runAction<T>(Future<T> Function() action) async {
    if (_disposed) {
      throw StateError('RoomRealtimeClient is closed.');
    }
    return action();
  }
}
