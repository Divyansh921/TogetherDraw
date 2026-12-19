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

/// First event on every `watchRoom` subscription: the full authoritative room.
abstract class RoomSnapshot extends _il2as5qe.RoomEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  RoomSnapshot._({
    required super.seq,
    required this.room,
    required this.serverTimeMs,
  });

  factory RoomSnapshot({
    required int seq,
    required _ieflxecy.Room room,
    required int serverTimeMs,
  }) = _RoomSnapshotImpl;

  factory RoomSnapshot.fromJson(Map<String, dynamic> jsonSerialization) {
    return RoomSnapshot(
      seq: jsonSerialization['seq'] as int,
      room: _ig07gvvq.Protocol().deserialize<_ieflxecy.Room>(
        jsonSerialization['room'],
      ),
      serverTimeMs: jsonSerialization['serverTimeMs'] as int,
    );
  }

  _ieflxecy.Room room;

  /// Server epoch milliseconds when this snapshot was produced.
  int serverTimeMs;

  /// Returns a shallow copy of this [RoomSnapshot]
  /// with some or all fields replaced by the given arguments.
  @override
  @_isc.useResult
  RoomSnapshot copyWith({
    int? seq,
    _ieflxecy.Room? room,
    int? serverTimeMs,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RoomSnapshot',
      'seq': seq,
      'room': room.toJson(),
      'serverTimeMs': serverTimeMs,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'RoomSnapshot',
      'seq': seq,
      'room': room.toJsonForProtocol(),
      'serverTimeMs': serverTimeMs,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _RoomSnapshotImpl extends RoomSnapshot {
  _RoomSnapshotImpl({
    required int seq,
    required _ieflxecy.Room room,
    required int serverTimeMs,
  }) : super._(
         seq: seq,
         room: room,
         serverTimeMs: serverTimeMs,
       );

  /// Returns a shallow copy of this [RoomSnapshot]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  RoomSnapshot copyWith({
    int? seq,
    _ieflxecy.Room? room,
    int? serverTimeMs,
  }) {
    return RoomSnapshot(
      seq: seq ?? this.seq,
      room: room ?? this.room.copyWith(),
      serverTimeMs: serverTimeMs ?? this.serverTimeMs,
    );
  }
}
