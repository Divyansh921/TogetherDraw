/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

part of 'room_event.dart';

/// The host removed a player from the lobby.
abstract class PlayerKicked extends _il2as5qe.RoomEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PlayerKicked._({
    required super.seq,
    required this.playerId,
  });

  factory PlayerKicked({
    required int seq,
    required _isc.UuidValue playerId,
  }) = _PlayerKickedImpl;

  factory PlayerKicked.fromJson(Map<String, dynamic> jsonSerialization) {
    return PlayerKicked(
      seq: jsonSerialization['seq'] as int,
      playerId: _isc.UuidValueJsonExtension.fromJson(
        jsonSerialization['playerId'],
      ),
    );
  }

  _isc.UuidValue playerId;

  /// Returns a shallow copy of this [PlayerKicked]
  /// with some or all fields replaced by the given arguments.
  @override
  @_isc.useResult
  PlayerKicked copyWith({
    int? seq,
    _isc.UuidValue? playerId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PlayerKicked',
      'seq': seq,
      'playerId': playerId.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PlayerKicked',
      'seq': seq,
      'playerId': playerId.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _PlayerKickedImpl extends PlayerKicked {
  _PlayerKickedImpl({
    required int seq,
    required _isc.UuidValue playerId,
  }) : super._(
         seq: seq,
         playerId: playerId,
       );

  /// Returns a shallow copy of this [PlayerKicked]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PlayerKicked copyWith({
    int? seq,
    _isc.UuidValue? playerId,
  }) {
    return PlayerKicked(
      seq: seq ?? this.seq,
      playerId: playerId ?? this.playerId,
    );
  }
}
