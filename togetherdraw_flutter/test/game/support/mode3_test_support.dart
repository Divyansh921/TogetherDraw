import 'dart:async';
import 'dart:typed_data';

import 'package:togetherdraw/realtime/room_realtime_client.dart';
import 'package:togetherdraw/realtime/room_realtime_transport.dart';
import 'package:togetherdraw_client/togetherdraw_client.dart';

final UuidValue hostId = UuidValue.fromString(
  '00000000-0000-4000-8000-000000000001',
);
final UuidValue guestId = UuidValue.fromString(
  '00000000-0000-4000-8000-000000000002',
);
final UuidValue thirdId = UuidValue.fromString(
  '00000000-0000-4000-8000-000000000003',
);
const String hostToken = 'host-token';
const String guestToken = 'guest-token';
const String thirdToken = 'third-token';
const String roomCode = '000042';

const List<String> defaultOfferedWords = ['apple', 'banana', 'cherry'];

List<Player> defaultMode3Players({bool includeThird = false}) => [
  Player(playerId: hostId, nickname: 'Host', isHost: true, tintIndex: 0),
  Player(playerId: guestId, nickname: 'Guest', isHost: false, tintIndex: 1),
  if (includeThird)
    Player(playerId: thirdId, nickname: 'Third', isHost: false, tintIndex: 2),
];

String normalizeFakeGuess(String raw) => raw
    .trim()
    .toLowerCase()
    .replaceAll(RegExp('[^a-z0-9]+'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// In-memory fake of the Mode 3 pick-and-guess server behind a
/// [RoomRealtimeTransport].
///
/// It mirrors the server's viewer-aware snapshot: the secret word and the
/// offered choices only ever appear for the current drawer, and the secret
/// word reaches guessers only through `PickRoundEnded` (or a later snapshot at
/// the reveal/finished stages).
class Mode3FakeServer {
  Mode3FakeServer({
    List<Player>? players,
    this.totalCycles = 1,
    this.durationSeconds = 60,
    List<UuidValue>? turnOrder,
  }) : room = Room(
         code: roomCode,
         hostPlayerId: hostId,
         phase: RoomPhase.lobby,
         mode: GameMode.pickAndGuess,
         durationSeconds: durationSeconds,
         players: players ?? defaultMode3Players(),
         endsAtServerTimeMs: null,
         pickAndGuessCycles: totalCycles,
       ),
       turnOrder = turnOrder ?? [hostId, guestId];

  final int durationSeconds;
  int totalCycles;
  final List<UuidValue> turnOrder;
  Room room;
  int seq = 0;
  int serverNowMs = 1000000;
  int orderIndex = 0;
  int cycleIndex = 0;
  int turnNumber = 0;
  PickAndGuessStage? stage;
  UuidValue? drawerId;
  int? stageEndsAtMs;
  List<String> offeredWords = const [];
  String? secretWord;
  String? revealedWord;
  Map<UuidValue, int> scores = {};
  List<UuidValue> correctPlayerIds = const [];
  List<CanvasStroke> strokes = const [];

  final List<_FakeWatcher> _active = [];
  final List<String> actions = [];
  final List<StrokeBatchInput> submittedBatches = [];
  int wordChoiceFetches = 0;
  int drawerWordFetches = 0;
  int watchCalls = 0;

  /// When set, the next transport action throws this error once.
  Object? errorToThrow;

  /// When set, the next `submitGuess` throws this error once.
  Object? guessErrorToThrow;

  /// When true, `leaveRoom` broadcasts this player's `PlayerLeft`.
  bool emitLeaveOnTransportLeave = false;

  /// When true, snapshots omit the drawer's private choices/word, forcing the
  /// client to fetch them through the private endpoints after a reconnect.
  bool omitPrivateSnapshotData = false;

  int get activeWatcherCount => _active.length;

  int nextSeq() => ++seq;

  UuidValue playerIdForToken(String token) => switch (token) {
    hostToken => hostId,
    guestToken => guestId,
    thirdToken => thirdId,
    _ => throw ArgumentError.value(token, 'token'),
  };

  Player playerForToken(String token) => room.players.firstWhere(
    (player) => player.playerId == playerIdForToken(token),
  );

  Player playerById(UuidValue id) =>
      room.players.firstWhere((player) => player.playerId == id);

  PickAndGuessTurn? buildTurn() {
    final currentStage = stage;
    final currentDrawer = drawerId;
    if (currentStage == null || currentDrawer == null) return null;
    return PickAndGuessTurn(
      drawerPlayerId: currentDrawer,
      turnOrder: List<UuidValue>.of(turnOrder),
      cycleIndex: cycleIndex,
      totalCycles: totalCycles,
      turnNumber: turnNumber,
      stage: currentStage,
      stageEndsAtServerTimeMs: stageEndsAtMs,
    );
  }

  List<PlayerScore> scoreList() => [
    for (final player in room.players)
      PlayerScore(
        playerId: player.playerId,
        nickname: player.nickname,
        score: scores[player.playerId] ?? 0,
      ),
  ];

  void _syncRoom() {
    final turn = buildTurn();
    final currentStage = stage;
    if (currentStage == null) {
      room = room.copyWith(
        pickAndGuessCycles: totalCycles,
        endsAtServerTimeMs: null,
      );
      return;
    }
    if (currentStage == PickAndGuessStage.finished) {
      room = room.copyWith(
        phase: RoomPhase.finished,
        endsAtServerTimeMs: null,
        pickAndGuessCycles: totalCycles,
        pickAndGuess: turn,
      );
      return;
    }
    room = room.copyWith(
      phase: RoomPhase.playing,
      endsAtServerTimeMs: stageEndsAtMs,
      pickAndGuessCycles: totalCycles,
      pickAndGuess: turn,
    );
  }

  String? snapshotWordFor(UuidValue viewer) {
    final currentStage = stage;
    if (currentStage == null) return null;
    if (currentStage == PickAndGuessStage.reveal ||
        currentStage == PickAndGuessStage.finished) {
      return revealedWord ?? secretWord;
    }
    if (currentStage == PickAndGuessStage.drawing && viewer == drawerId) {
      return secretWord;
    }
    return null;
  }

  RoomSnapshot snapshotForToken(String token) {
    final viewer = playerIdForToken(token);
    final isDrawer = viewer == drawerId;
    final choices =
        !omitPrivateSnapshotData &&
            stage == PickAndGuessStage.choosing &&
            isDrawer
        ? List<String>.unmodifiable(offeredWords)
        : const <String>[];
    final hideWord =
        omitPrivateSnapshotData &&
        isDrawer &&
        (stage == PickAndGuessStage.choosing ||
            stage == PickAndGuessStage.drawing);
    final showCorrect =
        stage == PickAndGuessStage.drawing || stage == PickAndGuessStage.reveal;
    return RoomSnapshot(
      seq: seq,
      room: room.copyWith(),
      serverTimeMs: serverNowMs,
      word: hideWord ? null : snapshotWordFor(viewer),
      strokes: List<CanvasStroke>.unmodifiable(strokes),
      result: null,
      gallery: const [],
      wordChoices: choices,
      scores: stage == null ? const [] : scoreList(),
      correctPlayerIds: showCorrect
          ? List<UuidValue>.unmodifiable(correctPlayerIds)
          : const [],
    );
  }

  Stream<RoomEvent> openWatch(String code, String token) {
    if (code != roomCode) throw ArgumentError.value(code, 'code');
    watchCalls++;
    late final _FakeWatcher watcher;
    late final StreamController<RoomEvent> controller;
    controller = StreamController<RoomEvent>(
      onListen: () {
        controller.add(snapshotForToken(token));
      },
      onCancel: () {
        _active.remove(watcher);
      },
    );
    watcher = _FakeWatcher(controller, token);
    _active.add(watcher);
    return controller.stream;
  }

  void broadcast(RoomEvent event) {
    for (final watcher in List<_FakeWatcher>.of(_active)) {
      watcher.add(event);
    }
  }

  void _prepareChoice(List<String> offers) {
    stage = PickAndGuessStage.choosing;
    drawerId = turnOrder[orderIndex];
    turnNumber += 1;
    offeredWords = List<String>.unmodifiable(offers);
    secretWord = null;
    revealedWord = null;
    correctPlayerIds = const [];
    strokes = const [];
    stageEndsAtMs = serverNowMs + 15000;
    _syncRoom();
  }

  void startGame({List<String>? offeredWords}) {
    orderIndex = 0;
    cycleIndex = 0;
    turnNumber = 0;
    scores = {for (final player in room.players) player.playerId: 0};
    _prepareChoice(offeredWords ?? defaultOfferedWords);
    final choiceMs = 15000;
    broadcast(
      GameStarted(
        seq: nextSeq(),
        word: null,
        endsAtServerTimeMs: stageEndsAtMs!,
        remainingMs: choiceMs,
        serverTimeMs: serverNowMs,
      ),
    );
    broadcast(
      PickChoiceStarted(
        seq: nextSeq(),
        turn: buildTurn()!,
        remainingMs: choiceMs,
        serverTimeMs: serverNowMs,
      ),
    );
  }

  bool isDrawerToken(String token) => playerIdForToken(token) == drawerId;

  void chooseWord(String token, String word) {
    if (!isDrawerToken(token)) {
      throw RoomException(
        error: RoomErrorCode.notDrawer,
        message: 'Only the current drawer can choose a word.',
      );
    }
    if (stage != PickAndGuessStage.choosing) {
      throw RoomException(
        error: RoomErrorCode.choiceClosed,
        message: 'The word choice window is closed.',
      );
    }
    if (!offeredWords.contains(word)) {
      throw RoomException(
        error: RoomErrorCode.invalidWordChoice,
        message: 'Choose one of the three offered words.',
      );
    }
    _beginDrawing(word: word, autoPicked: false);
  }

  void autoPickWord({String? word}) {
    if (stage != PickAndGuessStage.choosing) {
      throw StateError('No choice window is open.');
    }
    _beginDrawing(
      word: word ?? offeredWords.first,
      autoPicked: true,
    );
  }

  void _beginDrawing({required String word, required bool autoPicked}) {
    secretWord = word;
    stage = PickAndGuessStage.drawing;
    stageEndsAtMs = serverNowMs + durationSeconds * 1000;
    correctPlayerIds = const [];
    strokes = const [];
    _syncRoom();
    broadcast(
      PickWordChosen(
        seq: nextSeq(),
        turn: buildTurn()!,
        autoPicked: autoPicked,
        remainingMs: durationSeconds * 1000,
        serverTimeMs: serverNowMs,
      ),
    );
  }

  List<String> getWordChoices(String token) {
    wordChoiceFetches++;
    if (!isDrawerToken(token)) {
      throw RoomException(
        error: RoomErrorCode.notDrawer,
        message: 'Only the current drawer can see the word choices.',
      );
    }
    if (room.phase != RoomPhase.playing ||
        stage != PickAndGuessStage.choosing) {
      throw RoomException(
        error: RoomErrorCode.choiceClosed,
        message: 'The word choice window is closed.',
      );
    }
    return List<String>.unmodifiable(offeredWords);
  }

  String getDrawerWord(String token) {
    drawerWordFetches++;
    if (!isDrawerToken(token)) {
      throw RoomException(
        error: RoomErrorCode.notDrawer,
        message: 'Only the current drawer can see the word.',
      );
    }
    final word = secretWord;
    if (word == null) {
      throw RoomException(
        error: RoomErrorCode.invalidRoomState,
        message: 'No word has been chosen yet.',
      );
    }
    return word;
  }

  bool submitGuess(String token, String guess) {
    final player = playerForToken(token);
    if (stage != PickAndGuessStage.drawing) {
      throw RoomException(
        error: RoomErrorCode.roundClosed,
        message: 'Guesses are only accepted while the drawer is drawing.',
      );
    }
    if (player.playerId == drawerId) {
      throw RoomException(
        error: RoomErrorCode.cannotGuess,
        message: 'The drawer cannot guess their own word.',
      );
    }
    if (correctPlayerIds.contains(player.playerId)) {
      throw RoomException(
        error: RoomErrorCode.cannotGuess,
        message: 'You already guessed correctly this round.',
      );
    }
    if (guess.length > 200 || guess.trim().isEmpty) {
      throw RoomException(
        error: RoomErrorCode.invalidGuess,
        message: 'A guess must be 1 to 200 characters.',
      );
    }
    final normalized = normalizeFakeGuess(guess);
    if (normalized.isEmpty) {
      throw RoomException(
        error: RoomErrorCode.invalidGuess,
        message: 'A guess must contain a letter or number.',
      );
    }
    if (normalized == normalizeFakeGuess(secretWord!)) {
      correctPlayerIds = [...correctPlayerIds, player.playerId];
      scores[player.playerId] = (scores[player.playerId] ?? 0) + 80;
      scores[drawerId!] = (scores[drawerId!] ?? 0) + 50;
      broadcast(
        PickGuessCorrect(
          seq: nextSeq(),
          playerId: player.playerId,
          nickname: player.nickname,
        ),
      );
      final guesserIds = [
        for (final p in room.players)
          if (p.playerId != drawerId) p.playerId,
      ];
      if (guesserIds.every(correctPlayerIds.contains)) {
        endRound(reason: PickRoundEndReason.everyoneGuessed);
      }
      return true;
    }
    final trimmed = guess.trim();
    final text = trimmed.length > 200 ? trimmed.substring(0, 200) : trimmed;
    broadcast(
      PickGuessWrong(
        seq: nextSeq(),
        playerId: player.playerId,
        nickname: player.nickname,
        text: text,
      ),
    );
    return false;
  }

  /// Simulates another player guessing correctly, without revealing any word.
  void emitOtherGuessCorrect(UuidValue playerId, {String? nickname}) {
    if (!correctPlayerIds.contains(playerId)) {
      correctPlayerIds = [...correctPlayerIds, playerId];
    }
    final name = nickname ?? playerById(playerId).nickname;
    broadcast(
      PickGuessCorrect(
        seq: nextSeq(),
        playerId: playerId,
        nickname: name,
      ),
    );
  }

  void endRound({PickRoundEndReason reason = PickRoundEndReason.timer}) {
    if (stage != PickAndGuessStage.drawing || secretWord == null) {
      throw StateError('No drawing round is active.');
    }
    stage = PickAndGuessStage.reveal;
    revealedWord = secretWord;
    stageEndsAtMs = serverNowMs + 5000;
    _syncRoom();
    broadcast(
      PickRoundEnded(
        seq: nextSeq(),
        turn: buildTurn()!,
        word: secretWord!,
        reason: reason,
        scores: scoreList(),
        remainingMs: 5000,
        serverTimeMs: serverNowMs,
      ),
    );
  }

  void finishGame() {
    stage = PickAndGuessStage.finished;
    stageEndsAtMs = null;
    _syncRoom();
    broadcast(
      PickGameEnded(
        seq: nextSeq(),
        turn: buildTurn()!,
        scores: scoreList(),
        serverTimeMs: serverNowMs,
      ),
    );
  }

  /// Advances to the next turn in the fixed shuffled order, or finishes when
  /// every cycle is complete.
  void nextTurn({List<String>? offeredWords}) {
    final active = {for (final player in room.players) player.playerId};
    int? nextIndex;
    for (var i = orderIndex + 1; i < turnOrder.length; i++) {
      if (active.contains(turnOrder[i])) {
        nextIndex = i;
        break;
      }
    }
    if (nextIndex != null) {
      orderIndex = nextIndex;
    } else {
      var advanced = false;
      while (cycleIndex + 1 < totalCycles) {
        cycleIndex++;
        for (var i = 0; i < turnOrder.length; i++) {
          if (active.contains(turnOrder[i])) {
            orderIndex = i;
            advanced = true;
            break;
          }
        }
        if (advanced) break;
      }
      if (!advanced) {
        finishGame();
        return;
      }
    }
    _prepareChoice(offeredWords ?? const ['river', 'pencil', 'tiger']);
    broadcast(
      PickChoiceStarted(
        seq: nextSeq(),
        turn: buildTurn()!,
        remainingMs: 15000,
        serverTimeMs: serverNowMs,
      ),
    );
  }

  void setCycles(int cycles) {
    totalCycles = cycles;
    _syncRoom();
    broadcast(PickCyclesChanged(seq: nextSeq(), cycles: cycles));
  }

  void applyStrokeBatch(String token, StrokeBatchInput batch) {
    final player = playerForToken(token);
    if (batch.isFirst) {
      strokes = [
        ...strokes,
        CanvasStroke(
          strokeId: batch.strokeId,
          playerId: player.playerId,
          tintIndex: player.tintIndex,
          tool: batch.tool,
          width: batch.width,
          points: List<StrokePoint>.of(batch.points),
        ),
      ];
    } else {
      final index = strokes.indexWhere((s) => s.strokeId == batch.strokeId);
      if (index >= 0) {
        final existing = strokes[index];
        final next = List<CanvasStroke>.of(strokes);
        next[index] = CanvasStroke(
          strokeId: existing.strokeId,
          playerId: existing.playerId,
          tintIndex: existing.tintIndex,
          tool: existing.tool,
          width: existing.width,
          points: [...existing.points, ...batch.points],
        );
        strokes = next;
      }
    }
    broadcast(
      StrokeBatchApplied(
        seq: nextSeq(),
        strokeId: batch.strokeId,
        playerId: player.playerId,
        tintIndex: player.tintIndex,
        tool: batch.tool,
        width: batch.width,
        points: batch.points,
        isFirst: batch.isFirst,
        isFinal: batch.isFinal,
      ),
    );
  }

  void emitSelfLeave(String token) {
    final player = playerForToken(token);
    room = room.copyWith(
      players: [
        for (final p in room.players)
          if (p.playerId != player.playerId) p,
      ],
    );
    broadcast(PlayerLeft(seq: nextSeq(), playerId: player.playerId));
  }

  /// Simulates a dropped WebSocket: every watcher stream errors and closes.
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
}

class Mode3FakeTransport implements RoomRealtimeTransport {
  Mode3FakeTransport(this.server);

  final Mode3FakeServer server;

  void _maybeThrow() {
    final error = server.errorToThrow;
    if (error != null) {
      server.errorToThrow = null;
      throw error;
    }
  }

  @override
  Stream<RoomEvent> watchRoom(String code, String playerToken) =>
      server.openWatch(code, playerToken);

  @override
  Future<Room> startGame(String code, String playerToken) async {
    server.actions.add('start');
    _maybeThrow();
    server.startGame();
    return server.room.copyWith();
  }

  @override
  Future<Room> setPickAndGuessCycles(
    String code,
    String playerToken,
    int cycles,
  ) async {
    server.actions.add('setCycles:$cycles');
    _maybeThrow();
    if (cycles < 1 || cycles > 3) {
      throw RoomException(
        error: RoomErrorCode.invalidCycles,
        message: 'Cycles must be between 1 and 3.',
      );
    }
    server.setCycles(cycles);
    return server.room.copyWith();
  }

  @override
  Future<void> choosePickWord(
    String code,
    String playerToken,
    String word,
  ) async {
    server.actions.add('choose:$word');
    _maybeThrow();
    server.chooseWord(playerToken, word);
  }

  @override
  Future<List<String>> getWordChoices(String code, String playerToken) async {
    server.actions.add('getWordChoices');
    return server.getWordChoices(playerToken);
  }

  @override
  Future<String> getDrawerWord(String code, String playerToken) async {
    server.actions.add('getDrawerWord');
    return server.getDrawerWord(playerToken);
  }

  @override
  Future<bool> submitGuess(
    String code,
    String playerToken,
    String guess,
  ) async {
    server.actions.add('guess:$guess');
    final guessError = server.guessErrorToThrow;
    if (guessError != null) {
      server.guessErrorToThrow = null;
      throw guessError;
    }
    _maybeThrow();
    return server.submitGuess(playerToken, guess);
  }

  @override
  Future<void> submitStrokeBatch(
    String code,
    String playerToken,
    StrokeBatchInput batch,
  ) async {
    server.actions.add('strokeBatch');
    server.submittedBatches.add(batch);
    _maybeThrow();
    if (!server.isDrawerToken(playerToken) ||
        server.stage != PickAndGuessStage.drawing) {
      throw RoomException(
        error: RoomErrorCode.notDrawer,
        message: 'Only the current drawer can draw.',
      );
    }
    server.applyStrokeBatch(playerToken, batch);
  }

  @override
  Future<String> undoStroke(String code, String playerToken) async {
    server.actions.add('undo');
    _maybeThrow();
    final mine = [
      for (final stroke in server.strokes)
        if (stroke.playerId == server.playerIdForToken(playerToken))
          stroke.strokeId,
    ];
    return mine.isEmpty ? '' : mine.last;
  }

  @override
  Future<void> clearCanvas(String code, String playerToken) async {
    server.actions.add('clear');
    _maybeThrow();
  }

  @override
  Future<void> submitSoloDrawing(
    String code,
    String playerToken,
    ByteData imagePng,
  ) => throw UnimplementedError();

  @override
  Future<void> leaveRoom(String code, String playerToken) async {
    server.actions.add('leave');
    _maybeThrow();
    if (server.emitLeaveOnTransportLeave) {
      server.emitSelfLeave(playerToken);
    }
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
}

RoomRealtimeClient mode3Client(
  Mode3FakeServer server, {
  String token = hostToken,
  Duration initialReconnectDelay = const Duration(milliseconds: 1),
}) => RoomRealtimeClient(
  transport: Mode3FakeTransport(server),
  roomCode: roomCode,
  playerId: server.playerIdForToken(token),
  playerToken: token,
  initialReconnectDelay: initialReconnectDelay,
  maxReconnectDelay: const Duration(milliseconds: 5),
  delay: (_) async {},
);
