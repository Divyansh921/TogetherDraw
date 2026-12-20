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

/// The 5 s upload window closed and the server started scoring the uploaded
/// drawings. No more uploads are accepted; `SoloGalleryReady` follows.
abstract class SoloScoringStarted extends _il2as5qe.RoomEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  SoloScoringStarted._({required super.seq});

  factory SoloScoringStarted({required int seq}) = _SoloScoringStartedImpl;

  factory SoloScoringStarted.fromJson(Map<String, dynamic> jsonSerialization) {
    return SoloScoringStarted(seq: jsonSerialization['seq'] as int);
  }

  /// Returns a shallow copy of this [SoloScoringStarted]
  /// with some or all fields replaced by the given arguments.
  @override
  @_isc.useResult
  SoloScoringStarted copyWith({int? seq});
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SoloScoringStarted',
      'seq': seq,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'SoloScoringStarted',
      'seq': seq,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _SoloScoringStartedImpl extends SoloScoringStarted {
  _SoloScoringStartedImpl({required int seq}) : super._(seq: seq);

  /// Returns a shallow copy of this [SoloScoringStarted]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  SoloScoringStarted copyWith({int? seq}) {
    return SoloScoringStarted(seq: seq ?? this.seq);
  }
}
