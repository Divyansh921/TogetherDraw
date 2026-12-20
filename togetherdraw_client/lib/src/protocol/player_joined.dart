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

/// A new player joined the lobby.
abstract class PlayerJoined extends _il2as5qe.RoomEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PlayerJoined._({
    required super.seq,
    required this.player,
  });

  factory PlayerJoined({
    required int seq,
    required _imuqra0a.Player player,
  }) = _PlayerJoinedImpl;

  factory PlayerJoined.fromJson(Map<String, dynamic> jsonSerialization) {
    return PlayerJoined(
      seq: jsonSerialization['seq'] as int,
      player: _ig07gvvq.Protocol().deserialize<_imuqra0a.Player>(
        jsonSerialization['player'],
      ),
    );
  }

  _imuqra0a.Player player;

  /// Returns a shallow copy of this [PlayerJoined]
  /// with some or all fields replaced by the given arguments.
  @override
  @_isc.useResult
  PlayerJoined copyWith({
    int? seq,
    _imuqra0a.Player? player,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PlayerJoined',
      'seq': seq,
      'player': player.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PlayerJoined',
      'seq': seq,
      'player': player.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _PlayerJoinedImpl extends PlayerJoined {
  _PlayerJoinedImpl({
    required int seq,
    required _imuqra0a.Player player,
  }) : super._(
         seq: seq,
         player: player,
       );

  /// Returns a shallow copy of this [PlayerJoined]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PlayerJoined copyWith({
    int? seq,
    _imuqra0a.Player? player,
  }) {
    return PlayerJoined(
      seq: seq ?? this.seq,
      player: player ?? this.player.copyWith(),
    );
  }
}
