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

/// A player left the room. If they were the host, HostChanged follows.
abstract class PlayerLeft extends _il2as5qe.RoomEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PlayerLeft._({
    required super.seq,
    required this.playerId,
  });

  factory PlayerLeft({
    required int seq,
    required _isc.UuidValue playerId,
  }) = _PlayerLeftImpl;

  factory PlayerLeft.fromJson(Map<String, dynamic> jsonSerialization) {
    return PlayerLeft(
      seq: jsonSerialization['seq'] as int,
      playerId: _isc.UuidValueJsonExtension.fromJson(
        jsonSerialization['playerId'],
      ),
    );
  }

  _isc.UuidValue playerId;

  /// Returns a shallow copy of this [PlayerLeft]
  /// with some or all fields replaced by the given arguments.
  @override
  @_isc.useResult
  PlayerLeft copyWith({
    int? seq,
    _isc.UuidValue? playerId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PlayerLeft',
      'seq': seq,
      'playerId': playerId.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PlayerLeft',
      'seq': seq,
      'playerId': playerId.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _PlayerLeftImpl extends PlayerLeft {
  _PlayerLeftImpl({
    required int seq,
    required _isc.UuidValue playerId,
  }) : super._(
         seq: seq,
         playerId: playerId,
       );

  /// Returns a shallow copy of this [PlayerLeft]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PlayerLeft copyWith({
    int? seq,
    _isc.UuidValue? playerId,
  }) {
    return PlayerLeft(
      seq: seq ?? this.seq,
      playerId: playerId ?? this.playerId,
    );
  }
}
