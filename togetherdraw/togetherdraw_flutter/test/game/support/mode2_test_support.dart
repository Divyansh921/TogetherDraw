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

/// A valid 1x1 PNG used as gallery artwork in widget tests.
final Uint8List testPngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

ByteData testPngByteData() => ByteData.sublistView(testPngBytes);

List<Player> defaultPlayers() => [
  Player(playerId: hostId, nickname: 'Host', isHost: true, tintIndex: 0),
  Player(playerId: guestId, nickname: 'Guest', isHost: false, tintIndex: 1),
];

/// In-memory fake of the Mode 2 server side behind a [RoomRealtimeTransport].
class Mode2FakeServer {
  Mode2FakeServer({List<Player>? players, this.durationSeconds = 60})
    : room = Room(
        code: roomCode,
        hostPlayerId: hostId,
        phase: RoomPhase.lobby,
        mode: GameMode.soloCanvasAi,
        durationSeconds: durationSeconds,
        players: players ?? defaultPlayers(),
        endsAtServerTimeMs: null,
      );

  final int durationSeconds;
  Room room;
  int seq = 0;
  int serverNowMs = 1000000;
  String? word;
  int? uploadWindowEndsAtMs;
  List<SoloGalleryEntry> gallery = [];

  final List<_FakeWatcher> _active = [];
  final List<String> actions = [];
  final List<({String token, ByteData imagePng})> uploads = [];
  final Map<String, int> uploadCounts = {};

  /// When set, the next transport action throws this error.
  Object? errorToThrow;

  /// When true, `leaveRoom` broadcasts this player's `PlayerLeft` on the server.
  bool emitLeaveOnTransportLeave = false;

  int get activeWatcherCount => _active.length;

  int nextSeq() => ++seq;

  RoomSnapshot snapshot(String token) => RoomSnapshot(
    seq: seq,
    room: room.copyWith(),
    serverTimeMs: serverNowMs,
    word: word,
    strokes: const [],
    result: null,
    gallery: List<SoloGalleryEntry>.unmodifiable(gallery),
    wordChoices: const [],
    scores: const [],
    correctPlayerIds: const [],
  );

  Stream<RoomEvent> openWatch(String code, String token) {
    late final _FakeWatcher watcher;
    late final StreamController<RoomEvent> controller;
    controller = StreamController<RoomEvent>(
      onListen: () {
        controller.add(snapshot(token));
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
    uploadWindowEndsAtMs = null;
    gallery = [];
    uploads.clear();
    uploadCounts.clear();
    room = room.copyWith(
      phase: RoomPhase.playing,
      endsAtServerTimeMs: endsAt,
      uploadWindowEndsAtServerTimeMs: null,
    );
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
    uploadWindowEndsAtMs = serverNowMs + 5000;
    room = room.copyWith(
      phase: RoomPhase.finished,
      endsAtServerTimeMs: null,
      uploadWindowEndsAtServerTimeMs: uploadWindowEndsAtMs,
    );
    broadcast(
      GameEnded(
        seq: nextSeq(),
        serverTimeMs: serverNowMs,
        uploadWindowEndsAtMs: uploadWindowEndsAtMs,
      ),
    );
  }

  void emitScoringStarted() {
    uploadWindowEndsAtMs = null;
    room = room.copyWith(uploadWindowEndsAtServerTimeMs: null);
    broadcast(SoloScoringStarted(seq: nextSeq()));
  }

  void emitGallery(List<SoloGalleryEntry> entries) {
    uploadWindowEndsAtMs = null;
    gallery = List<SoloGalleryEntry>.of(entries);
    room = room.copyWith(uploadWindowEndsAtServerTimeMs: null);
    broadcast(SoloGalleryReady(seq: nextSeq(), entries: gallery));
  }

  void emitSelfLeave(String token) {
    final playerId = switch (token) {
      hostToken => hostId,
      guestToken => guestId,
      thirdToken => thirdId,
      _ => throw ArgumentError.value(token, 'token'),
    };
    room = room.copyWith(
      players: [
        for (final p in room.players)
          if (p.playerId != playerId) p,
      ],
    );
    broadcast(PlayerLeft(seq: nextSeq(), playerId: playerId));
  }
}

class _FakeWatcher {
  _FakeWatcher(this.controller, this.token);

  final StreamController<RoomEvent> controller;
  final String token;

  void add(RoomEvent event) {
    if (!controller.isClosed) controller.add(event);
  }
}

class Mode2FakeTransport implements RoomRealtimeTransport {
  Mode2FakeTransport(this.server);

  final Mode2FakeServer server;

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
  Future<void> submitSoloDrawing(
    String code,
    String playerToken,
    ByteData imagePng,
  ) async {
    server.actions.add('submitSoloDrawing');
    server.uploads.add((token: playerToken, imagePng: imagePng));
    server.uploadCounts[playerToken] =
        (server.uploadCounts[playerToken] ?? 0) + 1;
    _maybeThrow();
  }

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
}

RoomRealtimeClient mode2Client(
  Mode2FakeServer server, {
  bool host = true,
}) => RoomRealtimeClient(
  transport: Mode2FakeTransport(server),
  roomCode: roomCode,
  playerId: host ? hostId : guestId,
  playerToken: host ? hostToken : guestToken,
  initialReconnectDelay: const Duration(milliseconds: 1),
  maxReconnectDelay: const Duration(milliseconds: 5),
  delay: (_) async {},
);
