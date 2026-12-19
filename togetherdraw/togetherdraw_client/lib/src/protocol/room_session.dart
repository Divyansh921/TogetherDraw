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
import 'package:togetherdraw_client/src/protocol/protocol.dart' as _ig07gvvq;
import 'room.dart' as _ieflxecy;

/// Returned only to the player who created or joined the room.
abstract class RoomSession
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  RoomSession._({
    required this.room,
    required this.playerId,
    required this.playerToken,
  });

  factory RoomSession({
    required _ieflxecy.Room room,
    required _isc.UuidValue playerId,
    required String playerToken,
  }) = _RoomSessionImpl;

  factory RoomSession.fromJson(Map<String, dynamic> jsonSerialization) {
    return RoomSession(
      room: _ig07gvvq.Protocol().deserialize<_ieflxecy.Room>(
        jsonSerialization['room'],
      ),
      playerId: _isc.UuidValueJsonExtension.fromJson(
        jsonSerialization['playerId'],
      ),
      playerToken: jsonSerialization['playerToken'] as String,
    );
  }

  _ieflxecy.Room room;

  _isc.UuidValue playerId;

  String playerToken;

  /// Returns a shallow copy of this [RoomSession]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  RoomSession copyWith({
    _ieflxecy.Room? room,
    _isc.UuidValue? playerId,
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
    return _isc.SerializationManager.encode(this);
  }
}

class _RoomSessionImpl extends RoomSession {
  _RoomSessionImpl({
    required _ieflxecy.Room room,
    required _isc.UuidValue playerId,
    required String playerToken,
  }) : super._(
         room: room,
         playerId: playerId,
         playerToken: playerToken,
       );

  /// Returns a shallow copy of this [RoomSession]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  RoomSession copyWith({
    _ieflxecy.Room? room,
    _isc.UuidValue? playerId,
    String? playerToken,
  }) {
    return RoomSession(
      room: room ?? this.room.copyWith(),
      playerId: playerId ?? this.playerId,
      playerToken: playerToken ?? this.playerToken,
    );
  }
}
