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

/// A player undid their own last stroke.
abstract class StrokeUndone extends _il2as5qe.RoomEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  StrokeUndone._({
    required super.seq,
    required this.strokeId,
    required this.playerId,
  });

  factory StrokeUndone({
    required int seq,
    required String strokeId,
    required _isc.UuidValue playerId,
  }) = _StrokeUndoneImpl;

  factory StrokeUndone.fromJson(Map<String, dynamic> jsonSerialization) {
    return StrokeUndone(
      seq: jsonSerialization['seq'] as int,
      strokeId: jsonSerialization['strokeId'] as String,
      playerId: _isc.UuidValueJsonExtension.fromJson(
        jsonSerialization['playerId'],
      ),
    );
  }

  String strokeId;

  _isc.UuidValue playerId;

  /// Returns a shallow copy of this [StrokeUndone]
  /// with some or all fields replaced by the given arguments.
  @override
  @_isc.useResult
  StrokeUndone copyWith({
    int? seq,
    String? strokeId,
    _isc.UuidValue? playerId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StrokeUndone',
      'seq': seq,
      'strokeId': strokeId,
      'playerId': playerId.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'StrokeUndone',
      'seq': seq,
      'strokeId': strokeId,
      'playerId': playerId.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _StrokeUndoneImpl extends StrokeUndone {
  _StrokeUndoneImpl({
    required int seq,
    required String strokeId,
    required _isc.UuidValue playerId,
  }) : super._(
         seq: seq,
         strokeId: strokeId,
         playerId: playerId,
       );

  /// Returns a shallow copy of this [StrokeUndone]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  StrokeUndone copyWith({
    int? seq,
    String? strokeId,
    _isc.UuidValue? playerId,
  }) {
    return StrokeUndone(
      seq: seq ?? this.seq,
      strokeId: strokeId ?? this.strokeId,
      playerId: playerId ?? this.playerId,
    );
  }
}
