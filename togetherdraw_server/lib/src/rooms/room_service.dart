import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../round/canvas_renderer.dart';
import '../round/drawing_scorer.dart';
import '../round/drawing_scoring_service.dart';
import '../round/guess_normalizer.dart';
import '../round/pick_and_guess_scoring.dart';
import '../round/player_palette.dart';
import '../round/png_validation.dart';
import '../round/profanity_filter.dart';
import '../round/quickdraw_classifier.dart';
import '../round/round_scorer.dart';
import '../round/word_list.dart';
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
/// The server is the single source of truth: host status, the round word,
/// player tints, stroke order, undo/clear validity, the round clock, the
/// frozen canvas and the final score all live here. Rooms live only in memory
/// and expire after [inactivityTimeout] without successful activity.
///
/// Every state change gets a per-room monotonically increasing [RoomEvent.seq]
/// and is published to [roomChannel]. `watchRoom` sends a `RoomSnapshot` first
/// and then forwards events from that channel whose `seq` is newer.
class RoomService {
  RoomService({
    Random? codeRandom,
    Random? wordRandom,
    Random? turnRandom,
    RoomClock? clock,
    JoinRateLimiter? joinRateLimiter,
    RoomEventPublisher? eventPublisher,
    RoundScorer? scorer,
    SoloDrawingScorer? soloScorer,
    DrawingScorer? drawingScorer,
    DrawingScoringService? drawingScoringService,
    WordList? wordList,
    RoomWordPicker? wordPicker,
    this.inactivityTimeout = roomInactivityTimeout,
    this.sweepInterval = roomSweepInterval,
    this.timerSyncInterval = roomTimerSyncInterval,
    this.gracePeriod = roundGracePeriod,
    this.enableTimers = true,
  }) : _codeRandom = codeRandom ?? Random.secure(),
       _wordRandom = wordRandom ?? Random.secure(),
       _turnRandom = turnRandom ?? Random.secure(),
       _tokenRandom = Random.secure(),
       _clock = clock ?? DateTime.now,
       _joinLimiter = joinRateLimiter ?? JoinRateLimiter(clock: clock),
       _eventPublisher = eventPublisher ?? _publishToMessageCentral,
       _sharedScoring =
           drawingScoringService ??
           DrawingScoringService(
             drawingScorer ??
                 (scorer == null
                     ? QuickDrawDrawingScorer()
                     : LegacyRoundScorerAdapter(scorer)),
           ),
       _soloScoring =
           drawingScoringService ??
           DrawingScoringService(
             drawingScorer ??
                 (soloScorer == null
                     ? QuickDrawDrawingScorer()
                     : LegacySoloDrawingScorerAdapter(soloScorer)),
           ),
       _wordPicker = wordPicker ?? RoomWordPicker(wordList: wordList);

  /// Process-wide instance used by the endpoints. Tests may replace it to
  /// inject a fake clock, a scripted word picker or a fake scorer.
  static RoomService instance = RoomService();

  static const int _maxCodeAttempts = 100;

  final Random _codeRandom;
  final Random _wordRandom;
  final Random _turnRandom;
  final Random _tokenRandom;
  final RoomClock _clock;
  final JoinRateLimiter _joinLimiter;
  final RoomEventPublisher _eventPublisher;
  final DrawingScoringService _sharedScoring;
  final DrawingScoringService _soloScoring;
  final RoomWordPicker _wordPicker;
  final Duration inactivityTimeout;
  final Duration sweepInterval;
  final Duration timerSyncInterval;
  final Duration gracePeriod;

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

  int _nowMs() => _clock().millisecondsSinceEpoch;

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
      room.finalizeTimer?.cancel();
      room.finalizeTimer = null;
    }
    _rooms.clear();
    _joinLimiter.reset();
    _sharedScoring.reset();
    _soloScoring.reset();
    _wordPicker.reset();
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
      tintIndex: 0,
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
    // the game has started, and it never creates a second player. The
    // subsequent watchRoom snapshot carries the word and every stroke so far.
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
      tintIndex: _allocateTintIndex(room),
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
  /// any incremental event. Also settles a round whose deadline or grace
  /// period has passed.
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
      snapshot: _snapshotFor(room, player),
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
                final leftSelf =
                    event is PlayerLeft && event.playerId == start.playerId;
                if (event is RoomEnded || kickedSelf || leftSelf) {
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
    if (room.mode == GameMode.pickAndGuess && room.players.length < 2) {
      throw RoomException(
        error: RoomErrorCode.notEnoughPlayers,
        message: 'Pick-and-guess needs at least two players.',
      );
    }

    final nowMs = _nowMs();
    room.phase = RoomPhase.playing;
    room.word = null;
    room.result = null;
    room.gallery = const [];
    room.finalizing = false;
    room.finalized = false;
    room.strokeWindowEndsAtMs = null;
    room.uploadWindowEndsAtMs = null;
    room.strokes.clear();
    room.strokeMap.clear();
    room.strokeCounter = 0;
    room.finalizeTimer?.cancel();
    room.finalizeTimer = null;
    room.timer?.cancel();
    room.timer = null;
    room.solo = null;
    room.pickAndGuessState = null;

    if (room.mode == GameMode.pickAndGuess) {
      final pick = _PickAndGuessState(
        turnOrder: _shuffledTurnOrder(room.players),
        totalCycles: room.pickAndGuessCycles,
      );
      for (final player in room.players) {
        pick.scores[player.playerId] = 0;
      }
      room.pickAndGuessState = pick;
      final choiceMs = pickChoiceWindow.inMilliseconds;
      _preparePickChoice(room, pick, nowMs);
      _touch(room);
      _emit(
        room,
        GameStarted(
          seq: _nextSeq(room),
          word: null,
          endsAtServerTimeMs: nowMs + choiceMs,
          remainingMs: choiceMs,
          serverTimeMs: nowMs,
        ),
      );
      _emit(
        room,
        PickChoiceStarted(
          seq: _nextSeq(room),
          turn: pick.toModel(),
          remainingMs: choiceMs,
          serverTimeMs: nowMs,
        ),
      );
      _scheduleTimer(room);
      return room.toModel();
    }

    final durationMs = room.durationSeconds * 1000;
    final endsAtMs = nowMs + durationMs;
    room.endsAtServerTimeMs = endsAtMs;
    room.word = _pickWord(room);
    room.solo = room.mode == GameMode.soloCanvasAi
        ? _SoloGameState(
            participants: [
              for (final player in room.players)
                _SoloParticipant(player.playerId, player.nickname),
            ],
          )
        : null;
    _touch(room);
    _emit(
      room,
      GameStarted(
        seq: _nextSeq(room),
        word: room.word!,
        endsAtServerTimeMs: endsAtMs,
        remainingMs: durationMs,
        serverTimeMs: nowMs,
      ),
    );
    _scheduleTimer(room);
    return room.toModel();
  }

  /// Host-only lobby setting for Mode 3: how many complete drawing cycles
  /// (1 to 3) the game lasts. Each cycle every player draws once.
  Room setPickAndGuessCycles({
    required String code,
    required String token,
    required int cycles,
  }) {
    final room = _requireRoom(code);
    _requireHost(room, token);
    _requireLobby(room, action: 'change pick-and-guess cycles');
    if (room.mode != GameMode.pickAndGuess) {
      throw RoomException(
        error: RoomErrorCode.invalidRoomState,
        message: 'Cycles only apply to pick-and-guess rooms.',
      );
    }
    if (cycles < minPickCycles || cycles > maxPickCycles) {
      throw RoomException(
        error: RoomErrorCode.invalidCycles,
        message: 'Cycles must be between $minPickCycles and $maxPickCycles.',
      );
    }
    room.pickAndGuessCycles = cycles;
    _touch(room);
    _emit(room, PickCyclesChanged(seq: _nextSeq(room), cycles: cycles));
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
    _removeRoom(room);
    _emit(room, RoomEnded(seq: _nextSeq(room)));
  }

  /// Removes [player] from the room. If the host leaves, host status migrates
  /// to the oldest remaining player (the one who joined earliest); if nobody
  /// is left the room ends.
  void leaveRoom({required String code, required String token}) {
    final room = _requireRoom(code);
    final player = _requirePlayer(room, token);
    final pick = room.mode == GameMode.pickAndGuess
        ? room.pickAndGuessState
        : null;
    final wasPickDrawer =
        pick != null && pick.currentDrawerId == player.playerId;
    _touch(room);
    room.players.remove(player);
    _emit(room, PlayerLeft(seq: _nextSeq(room), playerId: player.playerId));

    if (room.players.isEmpty) {
      _removeRoom(room);
      _emit(room, RoomEnded(seq: _nextSeq(room)));
      return;
    }
    if (room.hostPlayerId == player.playerId) {
      final nextHost = room.players.first;
      room.hostPlayerId = nextHost.playerId;
      _emit(
        room,
        HostChanged(seq: _nextSeq(room), hostPlayerId: nextHost.playerId),
      );
    }

    if (pick != null && room.phase == RoomPhase.playing) {
      final nowMs = _nowMs();
      if (wasPickDrawer &&
          (pick.stage == PickAndGuessStage.choosing ||
              pick.stage == PickAndGuessStage.drawing)) {
        if (pick.stage == PickAndGuessStage.drawing &&
            pick.secretWord != null) {
          _endPickRound(room, pick, nowMs, PickRoundEndReason.drawerLeft);
        } else {
          _startFollowingPickTurn(room, pick, nowMs);
        }
      } else if (pick.stage == PickAndGuessStage.drawing &&
          _allActiveGuessersCorrect(room, pick)) {
        _endPickRound(
          room,
          pick,
          nowMs,
          PickRoundEndReason.everyoneGuessed,
        );
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Shared-canvas rounds (Mode 1)
  // ---------------------------------------------------------------------------

  /// Accepts one batched chunk of raw stroke points.
  ///
  /// The author comes from the player token and the tint comes from the
  /// player, never from the client. In the shared canvas any player may draw
  /// while the canvas accepts input (including the 500 ms grace period); in
  /// pick-and-guess only the current drawer may draw and only during the
  /// drawing stage. Strokes are append-only: a first batch creates a
  /// server-ordered stroke, later batches append to it.
  void submitStrokeBatch({
    required String code,
    required String token,
    required StrokeBatchInput batch,
  }) {
    final room = _requireRoom(code);
    final player = _requirePlayer(room, token);
    _requireStrokeInput(room, player);
    _validateBatch(batch);
    _touch(room);

    final key = _strokeKey(player.playerId, batch.strokeId);
    final existing = room.strokeMap[key];
    final _StrokeState stroke;

    if (batch.isFirst) {
      if (existing != null) {
        throw _invalidStroke('Stroke ${batch.strokeId} was already started.');
      }
      if (batch.points.isEmpty) {
        throw _invalidStroke(
          'The first batch of a stroke must contain at least one point.',
        );
      }
      stroke = _StrokeState(
        strokeId: 'stroke-${++room.strokeCounter}',
        clientStrokeId: batch.strokeId,
        playerId: player.playerId,
        tintIndex: player.tintIndex,
        tool: batch.tool,
        width: batch.width,
      );
    } else {
      if (existing == null) {
        throw _invalidStroke('Stroke ${batch.strokeId} has not been started.');
      }
      if (existing.isFinal) {
        throw _invalidStroke('Stroke ${batch.strokeId} is already finished.');
      }
      if (batch.points.isEmpty && !batch.isFinal) {
        throw _invalidStroke(
          'A non-final batch must contain at least one point.',
        );
      }
      stroke = existing;
    }

    if (stroke.points.length + batch.points.length > maxStrokePoints) {
      throw _invalidStroke(
        'A stroke may carry at most $maxStrokePoints points.',
      );
    }

    if (batch.isFirst) {
      room.strokes.add(stroke);
      room.strokeMap[key] = stroke;
    }
    stroke.points.addAll(batch.points);
    if (batch.isFinal) stroke.isFinal = true;

    _emit(
      room,
      StrokeBatchApplied(
        seq: _nextSeq(room),
        strokeId: stroke.strokeId,
        playerId: stroke.playerId,
        tintIndex: stroke.tintIndex,
        tool: stroke.tool,
        width: stroke.width,
        points: List<StrokePoint>.unmodifiable(batch.points),
        isFirst: batch.isFirst,
        isFinal: batch.isFinal,
      ),
    );
  }

  /// Removes this player's own last remaining stroke (which may be an eraser
  /// stroke) and returns its server stroke id. Other players' strokes are
  /// never touched. In pick-and-guess only the current drawer may undo while
  /// drawing.
  String undoStroke({required String code, required String token}) {
    final room = _requireRoom(code);
    final player = _requirePlayer(room, token);
    _requireStrokeInput(room, player);

    _StrokeState? last;
    for (final stroke in room.strokes) {
      if (stroke.playerId == player.playerId) last = stroke;
    }
    if (last == null) {
      throw RoomException(
        error: RoomErrorCode.nothingToUndo,
        message: 'There is no own stroke to undo.',
      );
    }

    room.strokes.remove(last);
    room.strokeMap.remove(_strokeKey(last.playerId, last.clientStrokeId));
    _touch(room);
    _emit(
      room,
      StrokeUndone(
        seq: _nextSeq(room),
        strokeId: last.strokeId,
        playerId: last.playerId,
      ),
    );
    return last.strokeId;
  }

  /// Removes every stroke. Host only on the shared canvas; in pick-and-guess
  /// only the current drawer may clear while drawing.
  void clearCanvas({required String code, required String token}) {
    final room = _requireRoom(code);
    final player = _requirePlayer(room, token);
    if (room.mode == GameMode.sharedCanvas) {
      if (player.playerId != room.hostPlayerId) {
        throw RoomException(
          error: RoomErrorCode.notHost,
          message: 'Only the host can perform this action.',
        );
      }
      _requireAcceptingInput(room);
    } else if (room.mode == GameMode.pickAndGuess) {
      _requirePickDrawerDrawing(room, player);
    } else {
      throw RoomException(
        error: RoomErrorCode.invalidRoomState,
        message: 'Solo drawings stay private until the PNG upload at the end.',
      );
    }

    room.strokes.clear();
    room.strokeMap.clear();
    _touch(room);
    _emit(room, CanvasCleared(seq: _nextSeq(room), playerId: player.playerId));
  }

  // ---------------------------------------------------------------------------
  // Solo-canvas rounds (Mode 2)
  // ---------------------------------------------------------------------------

  /// Accepts one player's final PNG during the 5 s upload window after the
  /// Mode 2 deadline. Validates the size limit and PNG magic bytes and accepts
  /// at most one upload per player per round.
  void submitSoloDrawing({
    required String code,
    required String token,
    required ByteData imagePng,
  }) {
    final room = _requireRoom(code);
    final player = _requirePlayer(room, token);
    if (room.mode != GameMode.soloCanvasAi) {
      throw RoomException(
        error: RoomErrorCode.invalidRoomState,
        message: 'PNG uploads are only accepted in solo-canvas mode.',
      );
    }
    final solo = room.solo;
    final uploadEndsAtMs = room.uploadWindowEndsAtMs;
    if (room.phase != RoomPhase.finished ||
        uploadEndsAtMs == null ||
        room.finalizing ||
        room.finalized ||
        _nowMs() >= uploadEndsAtMs) {
      throw RoomException(
        error: RoomErrorCode.uploadClosed,
        message: 'The upload window is closed.',
      );
    }
    if (solo == null ||
        !solo.participants.any((p) => p.playerId == player.playerId)) {
      throw RoomException(
        error: RoomErrorCode.invalidRoomState,
        message: 'Only players who were in this round can upload.',
      );
    }
    if (solo.uploads.containsKey(player.playerId)) {
      throw RoomException(
        error: RoomErrorCode.alreadyUploaded,
        message: 'Only one drawing can be uploaded per round.',
      );
    }

    final bytes = imagePng.buffer.asUint8List(
      imagePng.offsetInBytes,
      imagePng.lengthInBytes,
    );
    if (bytes.length > maxSoloPngBytes) {
      throw RoomException(
        error: RoomErrorCode.invalidUpload,
        message: 'PNG must be at most $maxSoloPngBytes bytes.',
      );
    }
    if (!hasPngSignature(bytes)) {
      throw RoomException(
        error: RoomErrorCode.invalidUpload,
        message: 'Upload must be a PNG.',
      );
    }

    solo.uploads[player.playerId] = ByteData.sublistView(
      Uint8List.fromList(bytes),
    );
    _touch(room);
  }

  // ---------------------------------------------------------------------------
  // Pick-and-guess rounds (Mode 3)
  // ---------------------------------------------------------------------------

  /// The current drawer chooses one of their three privately offered words
  /// during the 15 s choice window.
  void choosePickWord({
    required String code,
    required String token,
    required String word,
  }) {
    final room = _requireRoom(code);
    final player = _requirePlayer(room, token);
    final pick = _requirePickGame(room);
    if (player.playerId != pick.currentDrawerId) {
      throw RoomException(
        error: RoomErrorCode.notDrawer,
        message: 'Only the current drawer can choose a word.',
      );
    }
    if (pick.stage != PickAndGuessStage.choosing) {
      throw RoomException(
        error: RoomErrorCode.choiceClosed,
        message: 'The word choice window is closed.',
      );
    }
    if (!pick.offeredWords.contains(word)) {
      throw RoomException(
        error: RoomErrorCode.invalidWordChoice,
        message: 'Choose one of the three offered words.',
      );
    }
    pick.secretWord = word;
    pick.normalizedSecret = normalizeGuess(word);
    _touch(room);
    _beginPickDrawing(room, pick, _nowMs(), autoPicked: false);
  }

  /// Returns the three offered words. Only the current drawer may call this
  /// during the choice window; the words are never put in a broadcast event.
  List<String> getWordChoices({required String code, required String token}) {
    final room = _requireRoom(code);
    final player = _requirePlayer(room, token);
    final pick = _requirePickGame(room);
    if (player.playerId != pick.currentDrawerId) {
      throw RoomException(
        error: RoomErrorCode.notDrawer,
        message: 'Only the current drawer can see the word choices.',
      );
    }
    if (room.phase != RoomPhase.playing ||
        pick.stage != PickAndGuessStage.choosing) {
      throw RoomException(
        error: RoomErrorCode.choiceClosed,
        message: 'The word choice window is closed.',
      );
    }
    return List<String>.unmodifiable(pick.offeredWords);
  }

  /// Returns the chosen word only to the current drawer. Auto-picked words
  /// reach the drawer through this endpoint after `PickWordChosen`, so the
  /// word never has to be broadcast to other clients.
  String getDrawerWord({required String code, required String token}) {
    final room = _requireRoom(code);
    final player = _requirePlayer(room, token);
    final pick = _requirePickGame(room);
    if (player.playerId != pick.currentDrawerId) {
      throw RoomException(
        error: RoomErrorCode.notDrawer,
        message: 'Only the current drawer can see the word.',
      );
    }
    final secret = pick.secretWord;
    if (secret == null) {
      throw RoomException(
        error: RoomErrorCode.invalidRoomState,
        message: 'No word has been chosen yet.',
      );
    }
    return secret;
  }

  /// Handles a guesser's guess on the server and returns whether it matched
  /// the secret word. Guesses are max 1 per second per player and at most
  /// [maxGuessLength] characters.
  ///
  /// A correct guess is announced through `PickGuessCorrect`, which carries
  /// no guess text and no secret word. Only a wrong guess is broadcast, as
  /// `PickGuessWrong` with profanity masked and length capped. A guess that
  /// normalizes to the secret word always takes the correct branch, so it can
  /// never be published as a wrong guess.
  bool submitGuess({
    required String code,
    required String token,
    required String guess,
  }) {
    final room = _requireRoom(code);
    final player = _requirePlayer(room, token);
    final pick = _requirePickGame(room);
    if (room.phase != RoomPhase.playing ||
        pick.stage != PickAndGuessStage.drawing) {
      throw RoomException(
        error: RoomErrorCode.roundClosed,
        message: 'Guesses are only accepted while the drawer is drawing.',
      );
    }
    if (player.playerId == pick.currentDrawerId) {
      throw RoomException(
        error: RoomErrorCode.cannotGuess,
        message: 'The drawer cannot guess their own word.',
      );
    }
    if (pick.correctPlayerIds.contains(player.playerId)) {
      throw RoomException(
        error: RoomErrorCode.cannotGuess,
        message: 'You already guessed correctly this round.',
      );
    }
    if (guess.length > maxGuessLength || guess.trim().isEmpty) {
      throw RoomException(
        error: RoomErrorCode.invalidGuess,
        message: 'A guess must be 1 to $maxGuessLength characters.',
      );
    }
    final normalized = normalizeGuess(guess);
    if (normalized.isEmpty) {
      throw RoomException(
        error: RoomErrorCode.invalidGuess,
        message: 'A guess must contain a letter or number.',
      );
    }

    final nowMs = _nowMs();
    final lastGuessMs = pick.lastGuessAtMs[player.playerId];
    if (lastGuessMs != null &&
        nowMs - lastGuessMs < guessRateLimitWindow.inMilliseconds) {
      throw RoomException(
        error: RoomErrorCode.rateLimited,
        message: 'Wait a second before guessing again.',
      );
    }
    pick.lastGuessAtMs[player.playerId] = nowMs;

    if (normalized == pick.normalizedSecret) {
      pick.correctPlayerIds.add(player.playerId);
      final elapsedMs = nowMs - (pick.drawingStartedAtMs ?? nowMs);
      pick.scores[player.playerId] =
          (pick.scores[player.playerId] ?? 0) +
          PickAndGuessScoring.guessPoints(
            elapsedMs: elapsedMs,
            roundDurationMs: room.durationSeconds * 1000,
          );
      final drawerId = pick.currentDrawerId;
      if (drawerId != null && pick.scores.containsKey(drawerId)) {
        pick.scores[drawerId] =
            pick.scores[drawerId]! +
            PickAndGuessScoring.drawerPointsPerCorrectGuess;
      }
      _touch(room);
      // Correct: only who guessed it is broadcast. Never the guess text.
      _emit(
        room,
        PickGuessCorrect(
          seq: _nextSeq(room),
          playerId: player.playerId,
          nickname: player.nickname,
        ),
      );
      if (_allActiveGuessersCorrect(room, pick)) {
        _endPickRound(room, pick, nowMs, PickRoundEndReason.everyoneGuessed);
      }
      return true;
    }

    // Wrong guesses are broadcast after profanity masking and capping.
    final text = sanitizeWrongGuess(guess, maxLength: maxGuessLength);
    _touch(room);
    _emit(
      room,
      PickGuessWrong(
        seq: _nextSeq(room),
        playerId: player.playerId,
        nickname: player.nickname,
        text: text,
      ),
    );
    return false;
  }

  // ---------------------------------------------------------------------------
  // Server-owned round clock
  // ---------------------------------------------------------------------------

  void _scheduleTimer(_RoomState room) {
    room.timer?.cancel();
    room.timer = null;
    if (!enableTimers) return;
    final soloUploading =
        room.mode == GameMode.soloCanvasAi &&
        room.phase == RoomPhase.finished &&
        room.uploadWindowEndsAtMs != null &&
        !room.finalizing &&
        !room.finalized;
    if (room.phase != RoomPhase.playing && !soloUploading) return;
    room.timer = Timer.periodic(timerSyncInterval, (_) => _onTimerTick(room));
  }

  void _onTimerTick(_RoomState room) {
    if (_rooms[room.code] != room) {
      room.timer?.cancel();
      room.timer = null;
      return;
    }
    final nowMs = _nowMs();

    if (room.mode == GameMode.pickAndGuess) {
      if (room.phase != RoomPhase.playing) {
        room.timer?.cancel();
        room.timer = null;
        return;
      }
      _settlePickClock(room);
      if (room.phase != RoomPhase.playing) {
        room.timer?.cancel();
        room.timer = null;
        return;
      }
      final endsAtMs = room.endsAtServerTimeMs;
      if (endsAtMs == null) return;
      _emit(
        room,
        TimerSync(
          seq: _nextSeq(room),
          endsAtServerTimeMs: endsAtMs,
          remainingMs: endsAtMs - nowMs,
          serverTimeMs: nowMs,
        ),
      );
      return;
    }

    if (room.mode == GameMode.soloCanvasAi) {
      if (room.phase == RoomPhase.finished) {
        final uploadEndsAtMs = room.uploadWindowEndsAtMs;
        if (uploadEndsAtMs == null || room.finalizing || room.finalized) {
          room.timer?.cancel();
          room.timer = null;
          return;
        }
        if (nowMs >= uploadEndsAtMs) {
          _startSoloFinalization(room);
          return;
        }
        _emit(
          room,
          TimerSync(
            seq: _nextSeq(room),
            endsAtServerTimeMs: uploadEndsAtMs,
            remainingMs: uploadEndsAtMs - nowMs,
            serverTimeMs: nowMs,
          ),
        );
        return;
      }
      if (room.phase != RoomPhase.playing) {
        room.timer?.cancel();
        room.timer = null;
        return;
      }
      final endsAtMs = room.endsAtServerTimeMs;
      if (endsAtMs == null) return;
      if (nowMs >= endsAtMs) {
        _finishSoloRound(room, endsAtMs, nowMs);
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
      return;
    }

    if (room.phase != RoomPhase.playing) {
      room.timer?.cancel();
      room.timer = null;
      return;
    }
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

  /// Settles the round clock against [_clock]: moving to `finished` at the
  /// deadline and starting finalization once the grace period has passed.
  /// Called by every room operation, so no background timer is required for
  /// correctness.
  void _settleGameClock(_RoomState room) {
    if (room.mode == GameMode.pickAndGuess) {
      _settlePickClock(room);
      return;
    }
    if (room.mode == GameMode.soloCanvasAi) {
      _settleSoloClock(room);
      return;
    }
    if (room.phase == RoomPhase.playing) {
      final endsAtMs = room.endsAtServerTimeMs;
      if (endsAtMs != null && _nowMs() >= endsAtMs) {
        _finishGame(room, _nowMs());
      }
    }
    if (room.phase == RoomPhase.finished &&
        !room.finalizing &&
        !room.finalized) {
      final closeAtMs = room.strokeWindowEndsAtMs;
      if (closeAtMs != null && _nowMs() >= closeAtMs) {
        _startFinalization(room);
      }
    }
  }

  void _settleSoloClock(_RoomState room) {
    if (room.phase == RoomPhase.playing) {
      final endsAtMs = room.endsAtServerTimeMs;
      if (endsAtMs != null && _nowMs() >= endsAtMs) {
        _finishSoloRound(room, endsAtMs, _nowMs());
      }
    }
    if (room.phase == RoomPhase.finished &&
        room.uploadWindowEndsAtMs != null &&
        !room.finalizing &&
        !room.finalized &&
        _nowMs() >= room.uploadWindowEndsAtMs!) {
      _startSoloFinalization(room);
    }
  }

  void _finishSoloRound(_RoomState room, int endsAtMs, int nowMs) {
    if (room.phase != RoomPhase.playing) return;
    final uploadEndsAtMs = endsAtMs + soloUploadWindow.inMilliseconds;
    room.phase = RoomPhase.finished;
    room.endsAtServerTimeMs = null;
    room.uploadWindowEndsAtMs = uploadEndsAtMs;
    room.timer?.cancel();
    room.timer = null;
    _emit(
      room,
      GameEnded(
        seq: _nextSeq(room),
        serverTimeMs: nowMs,
        uploadWindowEndsAtMs: uploadEndsAtMs,
      ),
    );
    _scheduleTimer(room);
    _scheduleSoloFinalizeTimer(room);
  }

  void _scheduleSoloFinalizeTimer(_RoomState room) {
    room.finalizeTimer?.cancel();
    room.finalizeTimer = null;
    if (!enableTimers || room.finalizing || room.finalized) return;
    final closeAtMs = room.uploadWindowEndsAtMs;
    if (closeAtMs == null) return;
    final remainingMs = closeAtMs - _nowMs();
    room.finalizeTimer = Timer(
      Duration(milliseconds: remainingMs < 1 ? 1 : remainingMs),
      () => _onSoloFinalizeTimer(room),
    );
  }

  void _onSoloFinalizeTimer(_RoomState room) {
    room.finalizeTimer = null;
    if (_rooms[room.code] != room || room.finalizing || room.finalized) {
      return;
    }
    final closeAtMs = room.uploadWindowEndsAtMs;
    if (closeAtMs == null) return;
    if (_nowMs() < closeAtMs) {
      _scheduleSoloFinalizeTimer(room);
      return;
    }
    _startSoloFinalization(room);
  }

  void _startSoloFinalization(_RoomState room) {
    if (room.finalizing || room.finalized) return;
    final solo = room.solo;
    if (room.phase != RoomPhase.finished || solo == null) return;
    room.finalizing = true;
    room.finalizeTimer?.cancel();
    room.finalizeTimer = null;
    room.timer?.cancel();
    room.timer = null;
    room.uploadWindowEndsAtMs = null;
    _emit(room, SoloScoringStarted(seq: _nextSeq(room)));
    unawaited(_finalizeSoloRound(room, solo, room.word ?? ''));
  }

  Future<void> _finalizeSoloRound(
    _RoomState room,
    _SoloGameState solo,
    String word,
  ) async {
    final participants = List<_SoloParticipant>.of(solo.participants);
    final uploads = Map<UuidValue, ByteData>.of(solo.uploads);
    final scored = <({int index, SoloGalleryEntry entry})>[];
    for (var i = 0; i < participants.length; i++) {
      final participant = participants[i];
      final png = uploads[participant.playerId];
      var score = 0;
      if (png != null) {
        final bytes = png.buffer.asUint8List(
          png.offsetInBytes,
          png.lengthInBytes,
        );
        final judged = await _soloScoring.scoreForRoom(
          roomCode: room.code,
          png: bytes,
          targetWord: word,
        );
        score = judged.score0to100.clamp(0, 100);
      }
      scored.add((
        index: i,
        entry: SoloGalleryEntry(
          playerId: participant.playerId,
          nickname: participant.nickname,
          score: score,
          imagePng: png,
          noSubmission: png == null,
        ),
      ));
    }
    scored.sort((a, b) {
      final byScore = a.entry.score.compareTo(b.entry.score);
      return byScore != 0 ? byScore : a.index.compareTo(b.index);
    });
    final entries = List<SoloGalleryEntry>.unmodifiable([
      for (final item in scored) item.entry,
    ]);
    if (_rooms[room.code] != room || !room.finalizing) return;
    room.finalizing = false;
    room.finalized = true;
    room.gallery = entries;
    _emit(room, SoloGalleryReady(seq: _nextSeq(room), entries: entries));
  }

  // ---------------------------------------------------------------------------
  // Pick-and-guess internals (Mode 3)
  // ---------------------------------------------------------------------------

  /// Fisher-Yates shuffle using the dedicated turn RNG, called once per game.
  List<UuidValue> _shuffledTurnOrder(List<_PlayerState> players) {
    final order = [for (final player in players) player.playerId];
    for (var i = order.length - 1; i > 0; i--) {
      final j = _turnRandom.nextInt(i + 1);
      final swap = order[i];
      order[i] = order[j];
      order[j] = swap;
    }
    return List<UuidValue>.unmodifiable(order);
  }

  /// Picks three distinct words that were never picked earlier in this room
  /// and records all three through the room-scoped word picker.
  List<String> _pickPickWords(_RoomState room, _PickAndGuessState pick) =>
      _wordPicker.pick(
        roomCode: room.code,
        count: pickWordChoicesPerTurn,
        random: _wordRandom,
      );

  /// Resets the round canvas and enters the 15 s choice window for the turn
  /// currently pointed at by [pick]. Does not emit an event.
  void _preparePickChoice(
    _RoomState room,
    _PickAndGuessState pick,
    int nowMs,
  ) {
    pick.stage = PickAndGuessStage.choosing;
    pick.currentDrawerId = pick.turnOrder[pick.orderIndex];
    pick.offeredWords = _pickPickWords(room, pick);
    pick.secretWord = null;
    pick.normalizedSecret = null;
    pick.correctPlayerIds.clear();
    pick.lastGuessAtMs.clear();
    pick.drawingStartedAtMs = null;
    pick.stageEndsAtMs = nowMs + pickChoiceWindow.inMilliseconds;
    pick.turnNumber++;
    room.word = null;
    room.endsAtServerTimeMs = pick.stageEndsAtMs;
    room.phase = RoomPhase.playing;
    room.strokes.clear();
    room.strokeMap.clear();
    room.strokeCounter = 0;
  }

  void _beginPickChoice(
    _RoomState room,
    _PickAndGuessState pick,
    int nowMs,
  ) {
    _preparePickChoice(room, pick, nowMs);
    final choiceMs = pickChoiceWindow.inMilliseconds;
    _emit(
      room,
      PickChoiceStarted(
        seq: _nextSeq(room),
        turn: pick.toModel(),
        remainingMs: choiceMs,
        serverTimeMs: nowMs,
      ),
    );
  }

  void _autoPickPickWord(
    _RoomState room,
    _PickAndGuessState pick,
    int nowMs,
  ) {
    final index = _wordRandom.nextInt(pick.offeredWords.length);
    final word = pick.offeredWords[index];
    pick.secretWord = word;
    pick.normalizedSecret = normalizeGuess(word);
    _beginPickDrawing(room, pick, nowMs, autoPicked: true);
  }

  void _beginPickDrawing(
    _RoomState room,
    _PickAndGuessState pick,
    int nowMs, {
    required bool autoPicked,
  }) {
    final durationMs = room.durationSeconds * 1000;
    pick.stage = PickAndGuessStage.drawing;
    pick.stageEndsAtMs = nowMs + durationMs;
    pick.drawingStartedAtMs = nowMs;
    pick.correctPlayerIds.clear();
    pick.lastGuessAtMs.clear();
    room.word = pick.secretWord;
    room.endsAtServerTimeMs = pick.stageEndsAtMs;
    _emit(
      room,
      PickWordChosen(
        seq: _nextSeq(room),
        turn: pick.toModel(),
        autoPicked: autoPicked,
        remainingMs: durationMs,
        serverTimeMs: nowMs,
      ),
    );
  }

  void _endPickRound(
    _RoomState room,
    _PickAndGuessState pick,
    int nowMs,
    PickRoundEndReason reason,
  ) {
    if (pick.stage != PickAndGuessStage.drawing) {
      // Leaving while choosing has no chosen word; skip straight ahead.
      if (reason == PickRoundEndReason.drawerLeft) {
        _startFollowingPickTurn(room, pick, nowMs);
      }
      return;
    }
    final secret = pick.secretWord;
    if (secret == null) return;
    final revealMs = pickRevealDuration.inMilliseconds;
    pick.stage = PickAndGuessStage.reveal;
    pick.stageEndsAtMs = nowMs + revealMs;
    room.word = secret;
    room.endsAtServerTimeMs = pick.stageEndsAtMs;
    _emit(
      room,
      PickRoundEnded(
        seq: _nextSeq(room),
        turn: pick.toModel(),
        word: secret,
        reason: reason,
        scores: _scoresFor(room, pick),
        remainingMs: revealMs,
        serverTimeMs: nowMs,
      ),
    );
  }

  void _finishPickGame(
    _RoomState room,
    _PickAndGuessState pick,
    int nowMs,
  ) {
    pick.stage = PickAndGuessStage.finished;
    pick.stageEndsAtMs = null;
    room.phase = RoomPhase.finished;
    room.endsAtServerTimeMs = null;
    room.word = pick.secretWord;
    room.timer?.cancel();
    room.timer = null;
    _emit(
      room,
      PickGameEnded(
        seq: _nextSeq(room),
        turn: pick.toModel(),
        scores: _scoresFor(room, pick),
        serverTimeMs: nowMs,
      ),
    );
  }

  /// Moves the cursor to the next player who is still in the room, advancing
  /// to the next cycle when the current pass over the fixed turn order ends.
  /// Returns false when all cycles are complete.
  bool _moveToNextActiveTurn(_RoomState room, _PickAndGuessState pick) {
    final active = {for (final player in room.players) player.playerId};
    final order = pick.turnOrder;
    for (var i = pick.orderIndex + 1; i < order.length; i++) {
      if (active.contains(order[i])) {
        pick.orderIndex = i;
        return true;
      }
    }
    while (pick.cycleIndex + 1 < pick.totalCycles) {
      pick.cycleIndex++;
      for (var i = 0; i < order.length; i++) {
        if (active.contains(order[i])) {
          pick.orderIndex = i;
          return true;
        }
      }
    }
    return false;
  }

  void _startFollowingPickTurn(
    _RoomState room,
    _PickAndGuessState pick,
    int nowMs,
  ) {
    if (_moveToNextActiveTurn(room, pick)) {
      _beginPickChoice(room, pick, nowMs);
    } else {
      _finishPickGame(room, pick, nowMs);
    }
  }

  void _settlePickClock(_RoomState room) {
    final pick = room.pickAndGuessState;
    if (pick == null || room.phase != RoomPhase.playing) return;
    final deadline = pick.stageEndsAtMs;
    final nowMs = _nowMs();
    if (deadline == null || nowMs < deadline) return;
    switch (pick.stage) {
      case PickAndGuessStage.choosing:
        _autoPickPickWord(room, pick, nowMs);
      case PickAndGuessStage.drawing:
        _endPickRound(room, pick, nowMs, PickRoundEndReason.timer);
      case PickAndGuessStage.reveal:
        _startFollowingPickTurn(room, pick, nowMs);
      case PickAndGuessStage.finished:
        break;
    }
  }

  bool _allActiveGuessersCorrect(_RoomState room, _PickAndGuessState pick) {
    final drawerId = pick.currentDrawerId;
    final guessers = [
      for (final player in room.players)
        if (player.playerId != drawerId) player.playerId,
    ];
    return guessers.every(pick.correctPlayerIds.contains);
  }

  List<PlayerScore> _scoresFor(_RoomState room, _PickAndGuessState pick) => [
    for (final player in room.players)
      PlayerScore(
        playerId: player.playerId,
        nickname: player.nickname,
        score: pick.scores[player.playerId] ?? 0,
      ),
  ];

  _PickAndGuessState _requirePickGame(_RoomState room) {
    final pick = room.pickAndGuessState;
    if (room.mode != GameMode.pickAndGuess ||
        room.phase != RoomPhase.playing ||
        pick == null) {
      throw RoomException(
        error: RoomErrorCode.invalidRoomState,
        message: 'No pick-and-guess game is running.',
      );
    }
    return pick;
  }

  void _requirePickDrawerDrawing(_RoomState room, _PlayerState player) {
    final pick = _requirePickGame(room);
    if (player.playerId != pick.currentDrawerId) {
      throw RoomException(
        error: RoomErrorCode.notDrawer,
        message: 'Only the current drawer can draw.',
      );
    }
    if (pick.stage != PickAndGuessStage.drawing) {
      throw RoomException(
        error: RoomErrorCode.roundClosed,
        message: 'The drawing stage is closed.',
      );
    }
  }

  /// Transitions a running round to finished when the server clock reaches
  /// the deadline. Safe to call repeatedly.
  void _finishGame(_RoomState room, int nowMs) {
    if (room.phase != RoomPhase.playing) return;
    final endsAtMs = room.endsAtServerTimeMs;
    room.phase = RoomPhase.finished;
    // Late strokes are still accepted (append-only) during the grace period.
    room.strokeWindowEndsAtMs =
        (endsAtMs ?? nowMs) + gracePeriod.inMilliseconds;
    room.endsAtServerTimeMs = null;
    room.timer?.cancel();
    room.timer = null;
    _emit(room, GameEnded(seq: _nextSeq(room), serverTimeMs: nowMs));
    _scheduleFinalizeTimer(room);
  }

  void _scheduleFinalizeTimer(_RoomState room) {
    room.finalizeTimer?.cancel();
    room.finalizeTimer = null;
    if (!enableTimers || room.finalizing || room.finalized) return;
    final closeAtMs = room.strokeWindowEndsAtMs;
    if (closeAtMs == null) return;
    final remainingMs = closeAtMs - _nowMs();
    room.finalizeTimer = Timer(
      Duration(milliseconds: remainingMs < 1 ? 1 : remainingMs),
      () => _onFinalizeTimer(room),
    );
  }

  void _onFinalizeTimer(_RoomState room) {
    room.finalizeTimer = null;
    if (_rooms[room.code] != room || room.finalizing || room.finalized) return;
    final closeAtMs = room.strokeWindowEndsAtMs;
    if (closeAtMs == null) return;
    if (_nowMs() < closeAtMs) {
      // Woke up early (clock granularity); wait out the remainder.
      _scheduleFinalizeTimer(room);
      return;
    }
    _startFinalization(room);
  }

  /// Hard-closes the canvas and scores it. From this point on every stroke,
  /// undo and clear is rejected with `roundClosed`.
  void _startFinalization(_RoomState room) {
    if (room.finalizing || room.finalized) return;
    room.finalizing = true;
    room.finalizeTimer?.cancel();
    room.finalizeTimer = null;
    final word = room.word ?? '';
    final strokes = List<CanvasStroke>.unmodifiable([
      for (final stroke in room.strokes) stroke.toModel(),
    ]);
    unawaited(_finalizeRound(room, word, strokes));
  }

  Future<void> _finalizeRound(
    _RoomState room,
    String word,
    List<CanvasStroke> strokes,
  ) async {
    final result = await _buildResult(room.code, word, strokes);
    // The room may have ended (or expired) while scoring was in flight.
    if (_rooms[room.code] != room || !room.finalizing) return;
    room.finalizing = false;
    room.finalized = true;
    room.result = result;
    _emit(room, RoundScored(seq: _nextSeq(room), result: result));
  }

  Future<RoundResult> _buildResult(
    String roomCode,
    String word,
    List<CanvasStroke> strokes,
  ) async {
    RenderedArtwork artwork;
    try {
      artwork = renderFinalArtwork(strokes);
    } catch (_) {
      // A rendering failure must never block the round from ending.
      artwork = renderFinalArtwork(const []);
    }

    final judged = await _sharedScoring.scoreForRoom(
      roomCode: roomCode,
      png: artwork.png,
      targetWord: word,
    );
    final clamped = judged.score0to100.clamp(0, 100);
    return RoundResult(
      score: clamped,
      comment: singleLineComment(judged.comment, word: word, score: clamped),
      imagePng: ByteData.sublistView(artwork.png),
      imageWidth: artwork.width,
      imageHeight: artwork.height,
    );
  }

  // ---------------------------------------------------------------------------
  // Internals
  // ---------------------------------------------------------------------------

  RoomSnapshot _snapshotFor(_RoomState room, _PlayerState viewer) {
    final pick = room.pickAndGuessState;
    var visibleWord = room.word;
    var choices = const <String>[];
    var correctPlayerIds = const <UuidValue>[];
    var scores = const <PlayerScore>[];

    if (room.mode == GameMode.pickAndGuess) {
      if (pick != null) scores = _scoresFor(room, pick);
      if (room.phase == RoomPhase.lobby || pick == null) {
        visibleWord = null;
      } else {
        switch (pick.stage) {
          case PickAndGuessStage.choosing:
            visibleWord = null;
            if (viewer.playerId == pick.currentDrawerId) {
              choices = List<String>.unmodifiable(pick.offeredWords);
            }
          case PickAndGuessStage.drawing:
            visibleWord = viewer.playerId == pick.currentDrawerId
                ? pick.secretWord
                : null;
            correctPlayerIds = List<UuidValue>.unmodifiable(
              pick.correctPlayerIds,
            );
          case PickAndGuessStage.reveal:
            visibleWord = pick.secretWord;
            correctPlayerIds = List<UuidValue>.unmodifiable(
              pick.correctPlayerIds,
            );
          case PickAndGuessStage.finished:
            visibleWord = pick.secretWord;
        }
      }
    }

    return RoomSnapshot(
      seq: room.seq,
      room: room.toModel(),
      serverTimeMs: _nowMs(),
      word: visibleWord,
      strokes: List<CanvasStroke>.unmodifiable([
        for (final stroke in room.strokes) stroke.toModel(),
      ]),
      result: room.result,
      gallery: List<SoloGalleryEntry>.unmodifiable(room.gallery),
      wordChoices: choices,
      scores: scores,
      correctPlayerIds: correctPlayerIds,
    );
  }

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

  _PlayerState _requirePlayer(_RoomState room, String token) {
    final player = room.playerByToken(token);
    if (player == null) {
      throw RoomException(
        error: RoomErrorCode.invalidToken,
        message: 'The player token is not valid for this room.',
      );
    }
    return player;
  }

  _PlayerState _requireHost(_RoomState room, String token) {
    final player = _requirePlayer(room, token);
    if (player.playerId != room.hostPlayerId) {
      throw RoomException(
        error: RoomErrorCode.notHost,
        message: 'Only the host can perform this action.',
      );
    }
    return player;
  }

  void _requireStrokeInput(_RoomState room, _PlayerState player) {
    if (room.mode == GameMode.sharedCanvas) {
      _requireAcceptingInput(room);
      return;
    }
    if (room.mode == GameMode.pickAndGuess) {
      _requirePickDrawerDrawing(room, player);
      return;
    }
    throw RoomException(
      error: RoomErrorCode.invalidRoomState,
      message: 'Solo drawings stay private until the PNG upload at the end.',
    );
  }

  void _requireLobby(_RoomState room, {required String action}) {
    if (room.phase != RoomPhase.lobby) {
      throw RoomException(
        error: RoomErrorCode.invalidRoomState,
        message: 'Cannot $action after the game has started.',
      );
    }
  }

  /// Drawing, undo and clear are allowed while the round is playing and
  /// during the grace period after the deadline. Once finalization starts the
  /// canvas is frozen.
  void _requireAcceptingInput(_RoomState room) {
    if (room.phase == RoomPhase.lobby) {
      throw RoomException(
        error: RoomErrorCode.invalidRoomState,
        message: 'The round has not started yet.',
      );
    }
    if (room.phase == RoomPhase.finished &&
        (room.finalizing || room.finalized)) {
      throw RoomException(
        error: RoomErrorCode.roundClosed,
        message: 'The canvas is frozen; the round no longer accepts changes.',
      );
    }
  }

  void _validateBatch(StrokeBatchInput batch) {
    if (batch.strokeId.isEmpty || batch.strokeId.length > maxStrokeIdLength) {
      throw _invalidStroke(
        'Stroke id must be 1 to $maxStrokeIdLength characters.',
      );
    }
    if (!batch.width.isFinite ||
        batch.width <= 0 ||
        batch.width > maxStrokeWidth) {
      throw _invalidStroke(
        'Stroke width must be greater than 0 and at most $maxStrokeWidth.',
      );
    }
    if (batch.points.length > maxStrokePointsPerBatch) {
      throw _invalidStroke(
        'A batch may carry at most $maxStrokePointsPerBatch points.',
      );
    }
    for (final point in batch.points) {
      if (!point.x.isFinite ||
          !point.y.isFinite ||
          point.x < 0 ||
          point.x > 1 ||
          point.y < 0 ||
          point.y > 1) {
        throw _invalidStroke(
          'Stroke points must be finite and within 0..1.',
        );
      }
    }
  }

  RoomException _invalidStroke(String message) =>
      RoomException(error: RoomErrorCode.invalidStroke, message: message);

  String _strokeKey(UuidValue playerId, String clientStrokeId) =>
      '${playerId.uuid}\u0000$clientStrokeId';

  String _pickWord(_RoomState room) => _wordPicker
      .pick(roomCode: room.code, count: 1, random: _wordRandom)
      .single;

  int _allocateTintIndex(_RoomState room) {
    for (var i = 0; i < playerTintCount; i++) {
      if (!room.players.any((player) => player.tintIndex == i)) return i;
    }
    // Unreachable while maxPlayersPerRoom <= playerTintCount.
    return room.players.length % playerTintCount;
  }

  bool _isExpired(_RoomState room, DateTime now) =>
      now.difference(room.lastActivityAt) >= inactivityTimeout;

  void _touch(_RoomState room) {
    room.lastActivityAt = _clock();
  }

  void _removeRoom(_RoomState room) {
    _rooms.remove(room.code);
    room.timer?.cancel();
    room.timer = null;
    room.finalizeTimer?.cancel();
    room.finalizeTimer = null;
    _sharedScoring.forgetRoom(room.code);
    _soloScoring.forgetRoom(room.code);
    _wordPicker.forgetRoom(room.code);
  }

  void _expireRoom(_RoomState room) {
    if (_rooms[room.code] != room) return;
    _removeRoom(room);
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
/// player id used to detect when this watcher is kicked or leaves.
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
    required this.tintIndex,
  });

  final UuidValue playerId;
  final String nickname;
  final String token;
  final int tintIndex;

  Player toModel({required bool isHost}) => Player(
    playerId: playerId,
    nickname: nickname,
    isHost: isHost,
    tintIndex: tintIndex,
  );
}

class _StrokeState {
  _StrokeState({
    required this.strokeId,
    required this.clientStrokeId,
    required this.playerId,
    required this.tintIndex,
    required this.tool,
    required this.width,
  });

  final String strokeId;
  final String clientStrokeId;
  final UuidValue playerId;
  final int tintIndex;
  final StrokeTool tool;
  final double width;
  final List<StrokePoint> points = [];
  bool isFinal = false;

  CanvasStroke toModel() => CanvasStroke(
    strokeId: strokeId,
    playerId: playerId,
    tintIndex: tintIndex,
    tool: tool,
    width: width,
    points: List<StrokePoint>.unmodifiable(points),
  );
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
  UuidValue hostPlayerId;
  RoomPhase phase;
  GameMode mode;
  final int durationSeconds;
  final DateTime createdAt;
  DateTime lastActivityAt;
  final List<_PlayerState> players;
  int seq = 0;
  int? endsAtServerTimeMs;
  Timer? timer;

  // Round state for Mode 1 (shared canvas) and Mode 2 (solo canvas).
  String? word;
  List<_StrokeState> strokes = [];
  final Map<String, _StrokeState> strokeMap = {};
  int strokeCounter = 0;
  RoundResult? result;
  int? strokeWindowEndsAtMs;
  bool finalizing = false;
  bool finalized = false;
  Timer? finalizeTimer;
  int? uploadWindowEndsAtMs;
  _SoloGameState? solo;
  List<SoloGalleryEntry> gallery = const [];
  int pickAndGuessCycles = 1;
  _PickAndGuessState? pickAndGuessState;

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
    uploadWindowEndsAtServerTimeMs:
        mode == GameMode.soloCanvasAi && phase == RoomPhase.finished
        ? uploadWindowEndsAtMs
        : null,
    pickAndGuessCycles: mode == GameMode.pickAndGuess
        ? pickAndGuessCycles
        : null,
    pickAndGuess: pickAndGuessState?.toModel(),
  );

  RoomSession sessionFor(_PlayerState player) => RoomSession(
    room: toModel(),
    playerId: player.playerId,
    playerToken: player.token,
  );
}

class _SoloParticipant {
  const _SoloParticipant(this.playerId, this.nickname);

  final UuidValue playerId;
  final String nickname;
}

class _SoloGameState {
  _SoloGameState({required this.participants});

  final List<_SoloParticipant> participants;
  final Map<UuidValue, ByteData> uploads = {};
}

class _PickAndGuessState {
  _PickAndGuessState({required this.turnOrder, required this.totalCycles});

  final List<UuidValue> turnOrder;
  final int totalCycles;
  final Map<UuidValue, int> scores = {};
  final List<UuidValue> correctPlayerIds = [];
  final Map<UuidValue, int> lastGuessAtMs = {};

  int cycleIndex = 0;
  int orderIndex = 0;
  int turnNumber = 0;
  PickAndGuessStage stage = PickAndGuessStage.choosing;
  UuidValue? currentDrawerId;
  List<String> offeredWords = const [];
  String? secretWord;
  String? normalizedSecret;
  int? stageEndsAtMs;
  int? drawingStartedAtMs;

  PickAndGuessTurn toModel() => PickAndGuessTurn(
    drawerPlayerId: currentDrawerId!,
    turnOrder: turnOrder,
    cycleIndex: cycleIndex,
    totalCycles: totalCycles,
    turnNumber: turnNumber,
    stage: stage,
    stageEndsAtServerTimeMs: stageEndsAtMs,
  );
}
