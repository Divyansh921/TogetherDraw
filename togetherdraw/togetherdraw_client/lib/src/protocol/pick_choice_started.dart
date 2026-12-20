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

/// The next pick-and-guess drawer is choosing from three private words.
abstract class PickChoiceStarted extends _il2as5qe.RoomEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PickChoiceStarted._({
    required super.seq,
    required this.turn,
    required this.remainingMs,
    required this.serverTimeMs,
  });

  factory PickChoiceStarted({
    required int seq,
    required _iju03hql.PickAndGuessTurn turn,
    required int remainingMs,
    required int serverTimeMs,
  }) = _PickChoiceStartedImpl;

  factory PickChoiceStarted.fromJson(Map<String, dynamic> jsonSerialization) {
    return PickChoiceStarted(
      seq: jsonSerialization['seq'] as int,
      turn: _ig07gvvq.Protocol().deserialize<_iju03hql.PickAndGuessTurn>(
        jsonSerialization['turn'],
      ),
      remainingMs: jsonSerialization['remainingMs'] as int,
      serverTimeMs: jsonSerialization['serverTimeMs'] as int,
    );
  }

  _iju03hql.PickAndGuessTurn turn;

  /// Remaining time in the 15 s choice window.
  int remainingMs;

  int serverTimeMs;

  /// Returns a shallow copy of this [PickChoiceStarted]
  /// with some or all fields replaced by the given arguments.
  @override
  @_isc.useResult
  PickChoiceStarted copyWith({
    int? seq,
    _iju03hql.PickAndGuessTurn? turn,
    int? remainingMs,
    int? serverTimeMs,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PickChoiceStarted',
      'seq': seq,
      'turn': turn.toJson(),
      'remainingMs': remainingMs,
      'serverTimeMs': serverTimeMs,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PickChoiceStarted',
      'seq': seq,
      'turn': turn.toJsonForProtocol(),
      'remainingMs': remainingMs,
      'serverTimeMs': serverTimeMs,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _PickChoiceStartedImpl extends PickChoiceStarted {
  _PickChoiceStartedImpl({
    required int seq,
    required _iju03hql.PickAndGuessTurn turn,
    required int remainingMs,
    required int serverTimeMs,
  }) : super._(
         seq: seq,
         turn: turn,
         remainingMs: remainingMs,
         serverTimeMs: serverTimeMs,
       );

  /// Returns a shallow copy of this [PickChoiceStarted]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PickChoiceStarted copyWith({
    int? seq,
    _iju03hql.PickAndGuessTurn? turn,
    int? remainingMs,
    int? serverTimeMs,
  }) {
    return PickChoiceStarted(
      seq: seq ?? this.seq,
      turn: turn ?? this.turn.copyWith(),
      remainingMs: remainingMs ?? this.remainingMs,
      serverTimeMs: serverTimeMs ?? this.serverTimeMs,
    );
  }
}
