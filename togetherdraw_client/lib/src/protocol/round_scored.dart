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

/// The round was scored: carries the team score, comment and final artwork.
abstract class RoundScored extends _il2as5qe.RoomEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  RoundScored._({
    required super.seq,
    required this.result,
  });

  factory RoundScored({
    required int seq,
    required _ikbnicmm.RoundResult result,
  }) = _RoundScoredImpl;

  factory RoundScored.fromJson(Map<String, dynamic> jsonSerialization) {
    return RoundScored(
      seq: jsonSerialization['seq'] as int,
      result: _ig07gvvq.Protocol().deserialize<_ikbnicmm.RoundResult>(
        jsonSerialization['result'],
      ),
    );
  }

  _ikbnicmm.RoundResult result;

  /// Returns a shallow copy of this [RoundScored]
  /// with some or all fields replaced by the given arguments.
  @override
  @_isc.useResult
  RoundScored copyWith({
    int? seq,
    _ikbnicmm.RoundResult? result,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RoundScored',
      'seq': seq,
      'result': result.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'RoundScored',
      'seq': seq,
      'result': result.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _RoundScoredImpl extends RoundScored {
  _RoundScoredImpl({
    required int seq,
    required _ikbnicmm.RoundResult result,
  }) : super._(
         seq: seq,
         result: result,
       );

  /// Returns a shallow copy of this [RoundScored]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  RoundScored copyWith({
    int? seq,
    _ikbnicmm.RoundResult? result,
  }) {
    return RoundScored(
      seq: seq ?? this.seq,
      result: result ?? this.result.copyWith(),
    );
  }
}
