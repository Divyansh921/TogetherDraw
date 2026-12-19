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
}
