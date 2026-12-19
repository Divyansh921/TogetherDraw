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

/// The room was ended by the host or expired. The stream closes after this event.
abstract class RoomEnded extends _il2as5qe.RoomEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  RoomEnded._({required super.seq});

  factory RoomEnded({required int seq}) = _RoomEndedImpl;

  factory RoomEnded.fromJson(Map<String, dynamic> jsonSerialization) {
    return RoomEnded(seq: jsonSerialization['seq'] as int);
  }

  /// Returns a shallow copy of this [RoomEnded]
  /// with some or all fields replaced by the given arguments.
  @override
  @_isc.useResult
  RoomEnded copyWith({int? seq});
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RoomEnded',
      'seq': seq,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'RoomEnded',
      'seq': seq,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _RoomEndedImpl extends RoomEnded {
  _RoomEndedImpl({required int seq}) : super._(seq: seq);

  /// Returns a shallow copy of this [RoomEnded]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  RoomEnded copyWith({int? seq}) {
    return RoomEnded(seq: seq ?? this.seq);
  }
}
