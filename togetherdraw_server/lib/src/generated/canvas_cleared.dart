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

/// The host cleared the shared canvas.
abstract class CanvasCleared extends _il2as5qe.RoomEvent
    implements _is.SerializableModel, _is.ProtocolSerialization {
  CanvasCleared._({
    required super.seq,
    required this.playerId,
  });

  factory CanvasCleared({
    required int seq,
    required _is.UuidValue playerId,
  }) = _CanvasClearedImpl;

  factory CanvasCleared.fromJson(Map<String, dynamic> jsonSerialization) {
    return CanvasCleared(
      seq: jsonSerialization['seq'] as int,
      playerId: _is.UuidValueJsonExtension.fromJson(
        jsonSerialization['playerId'],
      ),
    );
  }

  _is.UuidValue playerId;

  /// Returns a shallow copy of this [CanvasCleared]
  /// with some or all fields replaced by the given arguments.
  @override
  @_is.useResult
  CanvasCleared copyWith({
    int? seq,
    _is.UuidValue? playerId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'CanvasCleared',
      'seq': seq,
      'playerId': playerId.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'CanvasCleared',
      'seq': seq,
      'playerId': playerId.toJson(),
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _CanvasClearedImpl extends CanvasCleared {
  _CanvasClearedImpl({
    required int seq,
    required _is.UuidValue playerId,
  }) : super._(
         seq: seq,
         playerId: playerId,
       );

  /// Returns a shallow copy of this [CanvasCleared]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  CanvasCleared copyWith({
    int? seq,
    _is.UuidValue? playerId,
  }) {
    return CanvasCleared(
      seq: seq ?? this.seq,
      playerId: playerId ?? this.playerId,
    );
  }
}
