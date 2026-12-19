import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import 'client_ip.dart';
import 'room_service.dart';

/// Anonymous identity and room management.
///
/// Host-only actions take the caller's `playerToken` and the host check is
/// always performed on the server; no endpoint accepts a client-sent host
/// flag.
class RoomEndpoint extends Endpoint {
  Future<RoomSession> createRoom(
    Session session,
    String nickname,
    GameMode mode,
    int durationSeconds,
  ) async {
    return RoomService.instance.createRoom(
      nickname: nickname,
      mode: mode,
      durationSeconds: durationSeconds,
    );
  }

  /// Joins [code] as [nickname]. Pass [playerToken] to rejoin an existing
  /// player (the only way back in once the game has started).
  Future<RoomSession> joinRoom(
    Session session,
    String code,
    String nickname, {
    String? playerToken,
  }) async {
    return RoomService.instance.joinRoom(
      code: code,
      nickname: nickname,
      clientIp: clientIpFromSession(session),
      playerToken: playerToken,
    );
  }

  /// First event is always a full [RoomSnapshot] ([seq] = current room
  /// sequence), followed by incremental events with strictly increasing [seq].
  /// Reconnecting simply calls this method again to get a fresh snapshot.
  Stream<RoomEvent> watchRoom(
    Session session,
    String code,
    String playerToken,
  ) {
    return RoomService.instance.watchRoom(
      session,
      code: code,
      token: playerToken,
    );
  }

  Future<Room> startGame(
    Session session,
    String code,
    String playerToken,
  ) async {
    return RoomService.instance.startGame(code: code, token: playerToken);
  }

  Future<Room> changeMode(
    Session session,
    String code,
    String playerToken,
    GameMode mode,
  ) async {
    return RoomService.instance.changeMode(
      code: code,
      token: playerToken,
      mode: mode,
    );
  }

  Future<Room> kickPlayer(
    Session session,
    String code,
    String playerToken,
    UuidValue targetPlayerId,
  ) async {
    return RoomService.instance.kickPlayer(
      code: code,
      token: playerToken,
      targetPlayerId: targetPlayerId,
    );
  }

  Future<void> endRoom(
    Session session,
    String code,
    String playerToken,
  ) async {
    RoomService.instance.endRoom(code: code, token: playerToken);
  }
}
