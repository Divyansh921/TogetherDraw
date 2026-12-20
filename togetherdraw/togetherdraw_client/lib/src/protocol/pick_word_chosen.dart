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

/// The drawer's word was chosen (manually or auto-picked at the 15 s deadline)
/// and drawing started. The word itself is never in this broadcast; only the
/// drawer can fetch it from the server.
abstract class PickWordChosen extends _il2as5qe.RoomEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PickWordChosen._({
    required super.seq,
    required this.turn,
    required this.autoPicked,
    required this.remainingMs,
    required this.serverTimeMs,
  });

  factory PickWordChosen({
    required int seq,
    required _iju03hql.PickAndGuessTurn turn,
    required bool autoPicked,
    required int remainingMs,
    required int serverTimeMs,
  }) = _PickWordChosenImpl;

  factory PickWordChosen.fromJson(Map<String, dynamic> jsonSerialization) {
    return PickWordChosen(
      seq: jsonSerialization['seq'] as int,
      turn: _ig07gvvq.Protocol().deserialize<_iju03hql.PickAndGuessTurn>(
        jsonSerialization['turn'],
      ),
      autoPicked: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['autoPicked'],
      ),
      remainingMs: jsonSerialization['remainingMs'] as int,
      serverTimeMs: jsonSerialization['serverTimeMs'] as int,
    );
  }

  _iju03hql.PickAndGuessTurn turn;

  /// True when the server auto-picked at the choice deadline.
  bool autoPicked;

  int remainingMs;

  int serverTimeMs;

  /// Returns a shallow copy of this [PickWordChosen]
  /// with some or all fields replaced by the given arguments.
  @override
  @_isc.useResult
  PickWordChosen copyWith({
    int? seq,
    _iju03hql.PickAndGuessTurn? turn,
    bool? autoPicked,
    int? remainingMs,
    int? serverTimeMs,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PickWordChosen',
      'seq': seq,
      'turn': turn.toJson(),
      'autoPicked': autoPicked,
      'remainingMs': remainingMs,
      'serverTimeMs': serverTimeMs,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PickWordChosen',
      'seq': seq,
      'turn': turn.toJsonForProtocol(),
      'autoPicked': autoPicked,
      'remainingMs': remainingMs,
      'serverTimeMs': serverTimeMs,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _PickWordChosenImpl extends PickWordChosen {
  _PickWordChosenImpl({
    required int seq,
    required _iju03hql.PickAndGuessTurn turn,
    required bool autoPicked,
    required int remainingMs,
    required int serverTimeMs,
  }) : super._(
         seq: seq,
         turn: turn,
         autoPicked: autoPicked,
         remainingMs: remainingMs,
         serverTimeMs: serverTimeMs,
       );

  /// Returns a shallow copy of this [PickWordChosen]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PickWordChosen copyWith({
    int? seq,
    _iju03hql.PickAndGuessTurn? turn,
    bool? autoPicked,
    int? remainingMs,
    int? serverTimeMs,
  }) {
    return PickWordChosen(
      seq: seq ?? this.seq,
      turn: turn ?? this.turn.copyWith(),
      autoPicked: autoPicked ?? this.autoPicked,
      remainingMs: remainingMs ?? this.remainingMs,
      serverTimeMs: serverTimeMs ?? this.serverTimeMs,
    );
  }
}
