/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:serverpod_client/serverpod_client.dart' as _isc;

/// Machine-readable reason a room request was rejected.
enum RoomErrorCode implements _isc.SerializableModel {
  invalidNickname,
  invalidDuration,
  invalidRoomCode,
  roomNotFound,
  roomFull,
  gameAlreadyStarted,
  invalidToken,
  notHost,
  playerNotFound,
  cannotKickHost,
  invalidRoomState,
  rateLimited;

  static RoomErrorCode fromJson(String name) {
    switch (name) {
      case 'invalidNickname':
        return RoomErrorCode.invalidNickname;
      case 'invalidDuration':
        return RoomErrorCode.invalidDuration;
      case 'invalidRoomCode':
        return RoomErrorCode.invalidRoomCode;
      case 'roomNotFound':
        return RoomErrorCode.roomNotFound;
      case 'roomFull':
        return RoomErrorCode.roomFull;
      case 'gameAlreadyStarted':
        return RoomErrorCode.gameAlreadyStarted;
      case 'invalidToken':
        return RoomErrorCode.invalidToken;
      case 'notHost':
        return RoomErrorCode.notHost;
      case 'playerNotFound':
        return RoomErrorCode.playerNotFound;
      case 'cannotKickHost':
        return RoomErrorCode.cannotKickHost;
      case 'invalidRoomState':
        return RoomErrorCode.invalidRoomState;
      case 'rateLimited':
        return RoomErrorCode.rateLimited;
      default:
        throw ArgumentError(
          'Value "$name" cannot be converted to "RoomErrorCode"',
        );
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
