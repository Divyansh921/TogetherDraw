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

/// A wrong guess, broadcast to everyone as plain text after profanity masking
/// and length capping. A guess equal to the secret word never reaches this
/// event.
abstract class PickGuessWrong extends _il2as5qe.RoomEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PickGuessWrong._({
    required super.seq,
    required this.playerId,
    required this.nickname,
    required this.text,
  });

  factory PickGuessWrong({
    required int seq,
    required _isc.UuidValue playerId,
    required String nickname,
    required String text,
  }) = _PickGuessWrongImpl;

  factory PickGuessWrong.fromJson(Map<String, dynamic> jsonSerialization) {
    return PickGuessWrong(
      seq: jsonSerialization['seq'] as int,
      playerId: _isc.UuidValueJsonExtension.fromJson(
        jsonSerialization['playerId'],
      ),
      nickname: jsonSerialization['nickname'] as String,
      text: jsonSerialization['text'] as String,
    );
  }

  _isc.UuidValue playerId;

  String nickname;

  String text;

  /// Returns a shallow copy of this [PickGuessWrong]
  /// with some or all fields replaced by the given arguments.
  @override
  @_isc.useResult
  PickGuessWrong copyWith({
    int? seq,
    _isc.UuidValue? playerId,
    String? nickname,
    String? text,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PickGuessWrong',
      'seq': seq,
      'playerId': playerId.toJson(),
      'nickname': nickname,
      'text': text,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PickGuessWrong',
      'seq': seq,
      'playerId': playerId.toJson(),
      'nickname': nickname,
      'text': text,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _PickGuessWrongImpl extends PickGuessWrong {
  _PickGuessWrongImpl({
    required int seq,
    required _isc.UuidValue playerId,
    required String nickname,
    required String text,
  }) : super._(
         seq: seq,
         playerId: playerId,
         nickname: nickname,
         text: text,
       );

  /// Returns a shallow copy of this [PickGuessWrong]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PickGuessWrong copyWith({
    int? seq,
    _isc.UuidValue? playerId,
    String? nickname,
    String? text,
  }) {
    return PickGuessWrong(
      seq: seq ?? this.seq,
      playerId: playerId ?? this.playerId,
      nickname: nickname ?? this.nickname,
      text: text ?? this.text,
    );
  }
}
