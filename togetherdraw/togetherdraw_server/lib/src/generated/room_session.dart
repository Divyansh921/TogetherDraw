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
import 'package:serverpod/serverpod.dart' as _is;
import 'package:togetherdraw_server/src/generated/protocol.dart' as _inumj1gi;
import 'room.dart' as _ieflxecy;

/// Returned only to the player who created or joined the room.
abstract class RoomSession
    implements _is.SerializableModel, _is.ProtocolSerialization {
  RoomSession._({
    required this.room,
    required this.playerId,
    required this.playerToken,
  });

  factory RoomSession({
    required _ieflxecy.Room room,
    required _is.UuidValue playerId,
    required String playerToken,
  }) = _RoomSessionImpl;

  factory RoomSession.fromJson(Map<String, dynamic> jsonSerialization) {
    return RoomSession(
      room: _inumj1gi.Protocol().deserialize<_ieflxecy.Room>(
        jsonSerialization['room'],
      ),
      playerId: _is.UuidValueJsonExtension.fromJson(
        jsonSerialization['playerId'],
      ),
      playerToken: jsonSerialization['playerToken'] as String,
    );
  }

  _ieflxecy.Room room;

  _is.UuidValue playerId;

  String playerToken;

  /// Returns a shallow copy of this [RoomSession]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  RoomSession copyWith({
    _ieflxecy.Room? room,
    _is.UuidValue? playerId,
    String? playerToken,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RoomSession',
      'room': room.toJson(),
      'playerId': playerId.toJson(),
      'playerToken': playerToken,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'RoomSession',
      'room': room.toJsonForProtocol(),
      'playerId': playerId.toJson(),
      'playerToken': playerToken,
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _RoomSessionImpl extends RoomSession {
  _RoomSessionImpl({
    required _ieflxecy.Room room,
    required _is.UuidValue playerId,
    required String playerToken,
  }) : super._(
         room: room,
         playerId: playerId,
         playerToken: playerToken,
       );

  /// Returns a shallow copy of this [RoomSession]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  RoomSession copyWith({
    _ieflxecy.Room? room,
    _is.UuidValue? playerId,
    String? playerToken,
  }) {
    return RoomSession(
      room: room ?? this.room.copyWith(),
      playerId: playerId ?? this.playerId,
      playerToken: playerToken ?? this.playerToken,
    );
  }
}
