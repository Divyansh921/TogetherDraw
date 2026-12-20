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

/// Every turn of every cycle is over. Carries the final cumulative scores.
abstract class PickGameEnded extends _il2as5qe.RoomEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PickGameEnded._({
    required super.seq,
    required this.turn,
    required this.scores,
    required this.serverTimeMs,
  });

  factory PickGameEnded({
    required int seq,
    required _iju03hql.PickAndGuessTurn turn,
    required List<_iy0kuuda.PlayerScore> scores,
    required int serverTimeMs,
  }) = _PickGameEndedImpl;

  factory PickGameEnded.fromJson(Map<String, dynamic> jsonSerialization) {
    return PickGameEnded(
      seq: jsonSerialization['seq'] as int,
      turn: _ig07gvvq.Protocol().deserialize<_iju03hql.PickAndGuessTurn>(
        jsonSerialization['turn'],
      ),
      scores: _ig07gvvq.Protocol().deserialize<List<_iy0kuuda.PlayerScore>>(
        jsonSerialization['scores'],
      ),
      serverTimeMs: jsonSerialization['serverTimeMs'] as int,
    );
  }

  _iju03hql.PickAndGuessTurn turn;

  List<_iy0kuuda.PlayerScore> scores;

  int serverTimeMs;

  /// Returns a shallow copy of this [PickGameEnded]
  /// with some or all fields replaced by the given arguments.
  @override
  @_isc.useResult
  PickGameEnded copyWith({
    int? seq,
    _iju03hql.PickAndGuessTurn? turn,
    List<_iy0kuuda.PlayerScore>? scores,
    int? serverTimeMs,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PickGameEnded',
      'seq': seq,
      'turn': turn.toJson(),
      'scores': scores.toJson(valueToJson: (v) => v.toJson()),
      'serverTimeMs': serverTimeMs,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PickGameEnded',
      'seq': seq,
      'turn': turn.toJsonForProtocol(),
      'scores': scores.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'serverTimeMs': serverTimeMs,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _PickGameEndedImpl extends PickGameEnded {
  _PickGameEndedImpl({
    required int seq,
    required _iju03hql.PickAndGuessTurn turn,
    required List<_iy0kuuda.PlayerScore> scores,
    required int serverTimeMs,
  }) : super._(
         seq: seq,
         turn: turn,
         scores: scores,
         serverTimeMs: serverTimeMs,
       );

  /// Returns a shallow copy of this [PickGameEnded]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PickGameEnded copyWith({
    int? seq,
    _iju03hql.PickAndGuessTurn? turn,
    List<_iy0kuuda.PlayerScore>? scores,
    int? serverTimeMs,
  }) {
    return PickGameEnded(
      seq: seq ?? this.seq,
      turn: turn ?? this.turn.copyWith(),
      scores: scores ?? this.scores.map((e0) => e0.copyWith()).toList(),
      serverTimeMs: serverTimeMs ?? this.serverTimeMs,
    );
  }
}
