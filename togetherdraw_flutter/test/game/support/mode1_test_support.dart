import 'dart:async';
import 'dart:convert';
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

/// A valid 1x1 PNG used as final artwork in widget tests.
final Uint8List testPngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

ByteData testPngByteData() => ByteData.sublistView(testPngBytes);

StrokePoint point(double x, double y) => StrokePoint(x: x, y: y);

CanvasStroke canvasStroke({
  required String strokeId,
  required UuidValue playerId,
  int tintIndex = 0,
  StrokeTool tool = StrokeTool.pen,
  double width = 0.016,
  List<StrokePoint>? points,
}) => CanvasStroke(
  strokeId: strokeId,
  playerId: playerId,
  tintIndex: tintIndex,
  tool: tool,
  width: width,
  points: points ?? [point(0.2, 0.2), point(0.8, 0.8)],
);

List<Player> defaultPlayers() => [
  Player(playerId: hostId, nickname: 'Host', isHost: true, tintIndex: 0),
  Player(playerId: guestId, nickname: 'Guest', isHost: false, tintIndex: 1),
];

/// In-memory fake of the Mode 1 server side behind a [RoomRealtimeTransport].
///
/// Tests can drive it manually (`emitStrokeBatch`, `emitUndo`, ...) or let the
/// transport record client actions into [actions] and [submittedBatches].
class Mode1FakeServer {
  Mode1FakeServer({List<Player>? players, this.durationSeconds = 60})
    : room = Room(
        code: roomCode,
        hostPlayerId: hostId,
        phase: RoomPhase.lobby,
        mode: GameMode.sharedCanvas,
        durationSeconds: durationSeconds,
        players: players ?? defaultPlayers(),
        endsAtServerTimeMs: null,
      );

  final int durationSeconds;
  Room room;
  int seq = 0;
  int serverNowMs = 1000000;
  String? word;
  List<CanvasStroke> strokes = [];
  RoundResult? result;

  final List<_FakeWatcher> _active = [];
  final List<String> actions = [];
  final List<StrokeBatchInput> submittedBatches = [];

  /// When set, the next transport action throws this error.
  Object? errorToThrow;

  /// When true, `leaveRoom` makes this player leave on the server.
  bool emitLeaveOnTransportLeave = false;

  int get activeWatcherCount => _active.length;

  int nextSeq() => ++seq;

  RoomSnapshot snapshot() => RoomSnapshot(
    seq: seq,
    room: room.copyWith(),
    serverTimeMs: serverNowMs,
    word: word,
    strokes: List<CanvasStroke>.unmodifiable(strokes),
    result: result,
    gallery: const [],
    wordChoices: const [],
    scores: const [],
    correctPlayerIds: const [],
  );

  Stream<RoomEvent> openWatch(String code, String token) {
    late final _FakeWatcher watcher;
    late final StreamController<RoomEvent> controller;
    controller = StreamController<RoomEvent>(
      onListen: () {
        controller.add(snapshot());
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

  void startGame({String word = 'moon'}) {
    final durationMs = durationSeconds * 1000;
    final endsAt = serverNowMs + durationMs;
    this.word = word;
    strokes = [];
    result = null;
    room = room.copyWith(phase: RoomPhase.playing, endsAtServerTimeMs: endsAt);
    broadcast(
      GameStarted(
        seq: nextSeq(),
        word: word,
        endsAtServerTimeMs: endsAt,
        remainingMs: durationMs,
        serverTimeMs: serverNowMs,
      ),
    );
  }

  void emitTimerSync(int remainingMs) {
    final endsAt = room.endsAtServerTimeMs!;
    serverNowMs = endsAt - remainingMs;
    broadcast(
      TimerSync(
        seq: nextSeq(),
        endsAtServerTimeMs: endsAt,
        remainingMs: remainingMs,
        serverTimeMs: serverNowMs,
      ),
    );
  }

  void endGame() {
    serverNowMs += 1000;
    room = room.copyWith(phase: RoomPhase.finished, endsAtServerTimeMs: null);
    broadcast(GameEnded(seq: nextSeq(), serverTimeMs: serverNowMs));
  }

  void emitStrokeBatch({
    required String strokeId,
    required UuidValue playerId,
    required int tintIndex,
    required List<StrokePoint> points,
    bool isFirst = true,
    bool isFinal = true,
    StrokeTool tool = StrokeTool.pen,
    double width = 0.016,
  }) {
    if (isFirst) {
      strokes = List<CanvasStroke>.of(strokes)
        ..add(
          CanvasStroke(
            strokeId: strokeId,
            playerId: playerId,
            tintIndex: tintIndex,
            tool: tool,
            width: width,
            points: List<StrokePoint>.of(points),
          ),
        );
    } else {
      final index = strokes.indexWhere((s) => s.strokeId == strokeId);
      if (index >= 0) {
        final existing = strokes[index];
        final next = List<CanvasStroke>.of(strokes);
        next[index] = CanvasStroke(
          strokeId: existing.strokeId,
          playerId: existing.playerId,
          tintIndex: existing.tintIndex,
          tool: existing.tool,
          width: existing.width,
          points: [...existing.points, ...points],
        );
        strokes = next;
      }
    }
    broadcast(
      StrokeBatchApplied(
        seq: nextSeq(),
        strokeId: strokeId,
        playerId: playerId,
        tintIndex: tintIndex,
        tool: tool,
        width: width,
        points: points,
        isFirst: isFirst,
        isFinal: isFinal,
      ),
    );
  }

  void emitUndo(String strokeId, UuidValue playerId) {
    strokes = [
      for (final stroke in strokes)
        if (stroke.strokeId != strokeId) stroke,
    ];
    broadcast(
      StrokeUndone(seq: nextSeq(), strokeId: strokeId, playerId: playerId),
    );
  }

  void emitClear(UuidValue playerId) {
    strokes = [];
    broadcast(CanvasCleared(seq: nextSeq(), playerId: playerId));
  }

  void score({int score = 82, String comment = 'Great teamwork'}) {
    result = RoundResult(
      score: score,
      comment: comment,
      imagePng: testPngByteData(),
      imageWidth: 512,
      imageHeight: 512,
    );
    broadcast(RoundScored(seq: nextSeq(), result: result!));
  }

  /// Removes the current host; if players remain, migrates host to the oldest
  /// remaining player and broadcasts PlayerLeft then HostChanged.
  void hostLeaves() {
    final oldHost = room.players.firstWhere(
      (player) => player.playerId == room.hostPlayerId,
    );
    final remaining = [
      for (final player in room.players)
        if (player.playerId != oldHost.playerId) player,
    ];
    room = room.copyWith(players: remaining);
    broadcast(PlayerLeft(seq: nextSeq(), playerId: oldHost.playerId));
    if (remaining.isEmpty) {
      room = room.copyWith(endsAtServerTimeMs: null);
      broadcast(RoomEnded(seq: nextSeq()));
      return;
    }
    final newHost = remaining.first;
    room = room.copyWith(
      hostPlayerId: newHost.playerId,
      players: [
        for (final player in remaining)
          player.copyWith(isHost: player.playerId == newHost.playerId),
      ],
    );
    broadcast(HostChanged(seq: nextSeq(), hostPlayerId: newHost.playerId));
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

  Player playerForToken(String token) {
    final playerId = switch (token) {
      hostToken => hostId,
      guestToken => guestId,
      thirdToken => thirdId,
      _ => throw ArgumentError.value(token, 'token'),
    };
    return room.players.firstWhere((player) => player.playerId == playerId);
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

class Mode1FakeTransport implements RoomRealtimeTransport {
  Mode1FakeTransport(this.server);

  final Mode1FakeServer server;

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
  Future<void> submitStrokeBatch(
    String code,
    String playerToken,
    StrokeBatchInput batch,
  ) async {
    server.actions.add('submitStrokeBatch');
    server.submittedBatches.add(batch);
    _maybeThrow();
  }

  @override
  Future<String> undoStroke(String code, String playerToken) async {
    server.actions.add('undo');
    _maybeThrow();
    return server.strokes.isEmpty ? '' : server.strokes.last.strokeId;
  }

  @override
  Future<void> clearCanvas(String code, String playerToken) async {
    server.actions.add('clear');
    _maybeThrow();
  }

  @override
  Future<void> leaveRoom(String code, String playerToken) async {
    server.actions.add('leave');
    _maybeThrow();
    if (server.emitLeaveOnTransportLeave) {
      server.emitSelfLeave(playerToken);
    }
  }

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

RoomRealtimeClient mode1Client(
  Mode1FakeServer server, {
  required bool host,
  Future<void> Function(Duration)? delay,
}) => RoomRealtimeClient(
  transport: Mode1FakeTransport(server),
  roomCode: roomCode,
  playerId: host ? hostId : guestId,
  playerToken: host ? hostToken : guestToken,
  initialReconnectDelay: const Duration(milliseconds: 1),
  maxReconnectDelay: const Duration(milliseconds: 5),
  delay: delay ?? (_) async {},
);
