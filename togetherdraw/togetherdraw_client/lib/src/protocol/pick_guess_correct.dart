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

/// A guesser was correct. Carries only who guessed it: the guess text and the
/// secret word are never part of this event, so other players see only
/// "<nickname> guessed it" and the guesser sees their own "Correct" state.
abstract class PickGuessCorrect extends _il2as5qe.RoomEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PickGuessCorrect._({
    required super.seq,
    required this.playerId,
    required this.nickname,
  });

  factory PickGuessCorrect({
    required int seq,
    required _isc.UuidValue playerId,
    required String nickname,
  }) = _PickGuessCorrectImpl;

  factory PickGuessCorrect.fromJson(Map<String, dynamic> jsonSerialization) {
    return PickGuessCorrect(
      seq: jsonSerialization['seq'] as int,
      playerId: _isc.UuidValueJsonExtension.fromJson(
        jsonSerialization['playerId'],
      ),
      nickname: jsonSerialization['nickname'] as String,
    );
  }

  _isc.UuidValue playerId;

  String nickname;

  /// Returns a shallow copy of this [PickGuessCorrect]
  /// with some or all fields replaced by the given arguments.
  @override
  @_isc.useResult
  PickGuessCorrect copyWith({
    int? seq,
    _isc.UuidValue? playerId,
    String? nickname,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PickGuessCorrect',
      'seq': seq,
      'playerId': playerId.toJson(),
      'nickname': nickname,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PickGuessCorrect',
      'seq': seq,
      'playerId': playerId.toJson(),
      'nickname': nickname,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _PickGuessCorrectImpl extends PickGuessCorrect {
  _PickGuessCorrectImpl({
    required int seq,
    required _isc.UuidValue playerId,
    required String nickname,
  }) : super._(
         seq: seq,
         playerId: playerId,
         nickname: nickname,
       );

  /// Returns a shallow copy of this [PickGuessCorrect]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PickGuessCorrect copyWith({
    int? seq,
    _isc.UuidValue? playerId,
    String? nickname,
  }) {
    return PickGuessCorrect(
      seq: seq ?? this.seq,
      playerId: playerId ?? this.playerId,
      nickname: nickname ?? this.nickname,
    );
  }
}
