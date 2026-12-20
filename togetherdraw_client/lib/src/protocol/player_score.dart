/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:serverpod_client/serverpod_client.dart' as _isc;

/// A player's cumulative pick-and-guess score.
abstract class PlayerScore
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PlayerScore._({
    required this.playerId,
    required this.nickname,
    required this.score,
  });

  factory PlayerScore({
    required _isc.UuidValue playerId,
    required String nickname,
    required int score,
  }) = _PlayerScoreImpl;

  factory PlayerScore.fromJson(Map<String, dynamic> jsonSerialization) {
    return PlayerScore(
      playerId: _isc.UuidValueJsonExtension.fromJson(
        jsonSerialization['playerId'],
      ),
      nickname: jsonSerialization['nickname'] as String,
      score: jsonSerialization['score'] as int,
    );
  }

  _isc.UuidValue playerId;

  String nickname;

  int score;

  /// Returns a shallow copy of this [PlayerScore]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PlayerScore copyWith({
    _isc.UuidValue? playerId,
    String? nickname,
    int? score,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PlayerScore',
      'playerId': playerId.toJson(),
      'nickname': nickname,
      'score': score,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PlayerScore',
      'playerId': playerId.toJson(),
      'nickname': nickname,
      'score': score,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _PlayerScoreImpl extends PlayerScore {
  _PlayerScoreImpl({
    required _isc.UuidValue playerId,
    required String nickname,
    required int score,
  }) : super._(
         playerId: playerId,
         nickname: nickname,
         score: score,
       );

  /// Returns a shallow copy of this [PlayerScore]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PlayerScore copyWith({
    _isc.UuidValue? playerId,
    String? nickname,
    int? score,
  }) {
    return PlayerScore(
      playerId: playerId ?? this.playerId,
      nickname: nickname ?? this.nickname,
      score: score ?? this.score,
    );
  }
}
