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

/// A pick-and-guess round ended because the timer expired, everyone guessed
/// correctly, or the drawer left. The word is revealed to everyone here.
abstract class PickRoundEnded extends _il2as5qe.RoomEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PickRoundEnded._({
    required super.seq,
    required this.turn,
    required this.word,
    required this.reason,
    required this.scores,
    required this.remainingMs,
    required this.serverTimeMs,
  });

  factory PickRoundEnded({
    required int seq,
    required _iju03hql.PickAndGuessTurn turn,
    required String word,
    required _ipti87kk.PickRoundEndReason reason,
    required List<_iy0kuuda.PlayerScore> scores,
    required int remainingMs,
    required int serverTimeMs,
  }) = _PickRoundEndedImpl;

  factory PickRoundEnded.fromJson(Map<String, dynamic> jsonSerialization) {
    return PickRoundEnded(
      seq: jsonSerialization['seq'] as int,
      turn: _ig07gvvq.Protocol().deserialize<_iju03hql.PickAndGuessTurn>(
        jsonSerialization['turn'],
      ),
      word: jsonSerialization['word'] as String,
      reason: _ipti87kk.PickRoundEndReason.fromJson(
        (jsonSerialization['reason'] as String),
      ),
      scores: _ig07gvvq.Protocol().deserialize<List<_iy0kuuda.PlayerScore>>(
        jsonSerialization['scores'],
      ),
      remainingMs: jsonSerialization['remainingMs'] as int,
      serverTimeMs: jsonSerialization['serverTimeMs'] as int,
    );
  }

  _iju03hql.PickAndGuessTurn turn;

  String word;

  _ipti87kk.PickRoundEndReason reason;

  List<_iy0kuuda.PlayerScore> scores;

  /// Remaining time in the reveal stage before the next turn starts.
  int remainingMs;

  int serverTimeMs;

  /// Returns a shallow copy of this [PickRoundEnded]
  /// with some or all fields replaced by the given arguments.
  @override
  @_isc.useResult
  PickRoundEnded copyWith({
    int? seq,
    _iju03hql.PickAndGuessTurn? turn,
    String? word,
    _ipti87kk.PickRoundEndReason? reason,
    List<_iy0kuuda.PlayerScore>? scores,
    int? remainingMs,
    int? serverTimeMs,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PickRoundEnded',
      'seq': seq,
      'turn': turn.toJson(),
      'word': word,
      'reason': reason.toJson(),
      'scores': scores.toJson(valueToJson: (v) => v.toJson()),
      'remainingMs': remainingMs,
      'serverTimeMs': serverTimeMs,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PickRoundEnded',
      'seq': seq,
      'turn': turn.toJsonForProtocol(),
      'word': word,
      'reason': reason.toJson(),
      'scores': scores.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'remainingMs': remainingMs,
      'serverTimeMs': serverTimeMs,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _PickRoundEndedImpl extends PickRoundEnded {
  _PickRoundEndedImpl({
    required int seq,
    required _iju03hql.PickAndGuessTurn turn,
    required String word,
    required _ipti87kk.PickRoundEndReason reason,
    required List<_iy0kuuda.PlayerScore> scores,
    required int remainingMs,
    required int serverTimeMs,
  }) : super._(
         seq: seq,
         turn: turn,
         word: word,
         reason: reason,
         scores: scores,
         remainingMs: remainingMs,
         serverTimeMs: serverTimeMs,
       );

  /// Returns a shallow copy of this [PickRoundEnded]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PickRoundEnded copyWith({
    int? seq,
    _iju03hql.PickAndGuessTurn? turn,
    String? word,
    _ipti87kk.PickRoundEndReason? reason,
    List<_iy0kuuda.PlayerScore>? scores,
    int? remainingMs,
    int? serverTimeMs,
  }) {
    return PickRoundEnded(
      seq: seq ?? this.seq,
      turn: turn ?? this.turn.copyWith(),
      word: word ?? this.word,
      reason: reason ?? this.reason,
      scores: scores ?? this.scores.map((e0) => e0.copyWith()).toList(),
      remainingMs: remainingMs ?? this.remainingMs,
      serverTimeMs: serverTimeMs ?? this.serverTimeMs,
    );
  }
}
