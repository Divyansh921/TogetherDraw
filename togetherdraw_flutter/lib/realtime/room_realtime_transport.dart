import 'dart:typed_data';

import 'package:togetherdraw_client/togetherdraw_client.dart';

/// Thin transport boundary around the generated Serverpod client so realtime
/// reconnect logic can be tested without a live WebSocket.
///
/// A dropped Serverpod WebSocket closes every streaming call on that client.
/// Each [watchRoom] call is therefore a fresh subscription that starts with a
/// `RoomSnapshot` and must be re-opened after any connection loss.
abstract interface class RoomRealtimeTransport {
  Stream<RoomEvent> watchRoom(String code, String playerToken);

  Future<RoomSession> createRoom(
    String nickname,
    GameMode mode,
    int durationSeconds,
  );

  Future<RoomSession> joinRoom(
    String code,
    String nickname, {
    String? playerToken,
  });

  Future<Room> startGame(String code, String playerToken);

  Future<Room> changeMode(String code, String playerToken, GameMode mode);

  Future<Room> kickPlayer(
    String code,
    String playerToken,
    UuidValue targetPlayerId,
  );

  Future<void> endRoom(String code, String playerToken);

  /// Submits one batch of raw stroke points for the shared canvas.
  Future<void> submitStrokeBatch(
    String code,
    String playerToken,
    StrokeBatchInput batch,
  );

  /// Undoes this player's own last stroke; resolves to its server stroke id.
  Future<String> undoStroke(String code, String playerToken);

  /// Clears the shared canvas (host only on the server).
  Future<void> clearCanvas(String code, String playerToken);

  /// Uploads this player's final PNG in the 5 s Mode 2 upload window.
  Future<void> submitSoloDrawing(
    String code,
    String playerToken,
    ByteData imagePng,
  );

  /// Host-only lobby setting for the number of pick-and-guess cycles.
  Future<Room> setPickAndGuessCycles(
    String code,
    String playerToken,
    int cycles,
  );

  /// Current drawer picks one of the three privately offered words.
  Future<void> choosePickWord(String code, String playerToken, String word);

  /// Returns the three offered words only to the current drawer.
  Future<List<String>> getWordChoices(String code, String playerToken);

  /// Returns the chosen word only to the current drawer.
  Future<String> getDrawerWord(String code, String playerToken);

  /// Submits a guess; resolves to true when it matched the secret word.
  Future<bool> submitGuess(String code, String playerToken, String guess);

  /// Leaves the room; the server migrates the host if needed.
  Future<void> leaveRoom(String code, String playerToken);
}

/// Production transport backed by the generated Serverpod client.
class ServerpodRoomTransport implements RoomRealtimeTransport {
  ServerpodRoomTransport(this._client);

  final Client _client;

  @override
  Stream<RoomEvent> watchRoom(String code, String playerToken) =>
      _client.room.watchRoom(code, playerToken);

  @override
  Future<RoomSession> createRoom(
    String nickname,
    GameMode mode,
    int durationSeconds,
  ) => _client.room.createRoom(nickname, mode, durationSeconds);

  @override
  Future<RoomSession> joinRoom(
    String code,
    String nickname, {
    String? playerToken,
  }) => _client.room.joinRoom(code, nickname, playerToken: playerToken);

  @override
  Future<Room> startGame(String code, String playerToken) =>
      _client.room.startGame(code, playerToken);

  @override
  Future<Room> changeMode(String code, String playerToken, GameMode mode) =>
      _client.room.changeMode(code, playerToken, mode);

  @override
  Future<Room> kickPlayer(
    String code,
    String playerToken,
    UuidValue targetPlayerId,
  ) => _client.room.kickPlayer(code, playerToken, targetPlayerId);

  @override
  Future<void> endRoom(String code, String playerToken) =>
      _client.room.endRoom(code, playerToken);

  @override
  Future<void> submitStrokeBatch(
    String code,
    String playerToken,
    StrokeBatchInput batch,
  ) => _client.room.submitStrokeBatch(code, playerToken, batch);

  @override
  Future<String> undoStroke(String code, String playerToken) =>
      _client.room.undoStroke(code, playerToken);

  @override
  Future<void> clearCanvas(String code, String playerToken) =>
      _client.room.clearCanvas(code, playerToken);

  @override
  Future<void> submitSoloDrawing(
    String code,
    String playerToken,
    ByteData imagePng,
  ) => _client.room.submitSoloDrawing(code, playerToken, imagePng);

  @override
  Future<Room> setPickAndGuessCycles(
    String code,
    String playerToken,
    int cycles,
  ) => _client.room.setPickAndGuessCycles(code, playerToken, cycles);

  @override
  Future<void> choosePickWord(
    String code,
    String playerToken,
    String word,
  ) => _client.room.choosePickWord(code, playerToken, word);

  @override
  Future<List<String>> getWordChoices(String code, String playerToken) =>
      _client.room.getWordChoices(code, playerToken);

  @override
  Future<String> getDrawerWord(String code, String playerToken) =>
      _client.room.getDrawerWord(code, playerToken);

  @override
  Future<bool> submitGuess(String code, String playerToken, String guess) =>
      _client.room.submitGuess(code, playerToken, guess);

  @override
  Future<void> leaveRoom(String code, String playerToken) =>
      _client.room.leaveRoom(code, playerToken);
}
