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

/// The server clock reached the round deadline.
abstract class GameEnded extends _il2as5qe.RoomEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  GameEnded._({
    required super.seq,
    required this.serverTimeMs,
    this.uploadWindowEndsAtMs,
  });

  factory GameEnded({
    required int seq,
    required int serverTimeMs,
    int? uploadWindowEndsAtMs,
  }) = _GameEndedImpl;

  factory GameEnded.fromJson(Map<String, dynamic> jsonSerialization) {
    return GameEnded(
      seq: jsonSerialization['seq'] as int,
      serverTimeMs: jsonSerialization['serverTimeMs'] as int,
      uploadWindowEndsAtMs: jsonSerialization['uploadWindowEndsAtMs'] as int?,
    );
  }

  int serverTimeMs;

  /// Mode 2: end of the 5 s PNG upload window; null in other modes.
  int? uploadWindowEndsAtMs;

  /// Returns a shallow copy of this [GameEnded]
  /// with some or all fields replaced by the given arguments.
  @override
  @_isc.useResult
  GameEnded copyWith({
    int? seq,
    int? serverTimeMs,
    int? uploadWindowEndsAtMs,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'GameEnded',
      'seq': seq,
      'serverTimeMs': serverTimeMs,
      if (uploadWindowEndsAtMs != null)
        'uploadWindowEndsAtMs': uploadWindowEndsAtMs,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'GameEnded',
      'seq': seq,
      'serverTimeMs': serverTimeMs,
      if (uploadWindowEndsAtMs != null)
        'uploadWindowEndsAtMs': uploadWindowEndsAtMs,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _GameEndedImpl extends GameEnded {
  _GameEndedImpl({
    required int seq,
    required int serverTimeMs,
    int? uploadWindowEndsAtMs,
  }) : super._(
         seq: seq,
         serverTimeMs: serverTimeMs,
         uploadWindowEndsAtMs: uploadWindowEndsAtMs,
       );

  /// Returns a shallow copy of this [GameEnded]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  GameEnded copyWith({
    int? seq,
    int? serverTimeMs,
    Object? uploadWindowEndsAtMs = _Undefined,
  }) {
    return GameEnded(
      seq: seq ?? this.seq,
      serverTimeMs: serverTimeMs ?? this.serverTimeMs,
      uploadWindowEndsAtMs: uploadWindowEndsAtMs is int?
          ? uploadWindowEndsAtMs
          : this.uploadWindowEndsAtMs,
    );
  }
}
