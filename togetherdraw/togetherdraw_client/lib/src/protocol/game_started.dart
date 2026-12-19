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

/// The host started the round. The server owns the deadline and remaining time.
abstract class GameStarted extends _il2as5qe.RoomEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  GameStarted._({
    required super.seq,
    required this.endsAtServerTimeMs,
    required this.remainingMs,
    required this.serverTimeMs,
  });

  factory GameStarted({
    required int seq,
    required int endsAtServerTimeMs,
    required int remainingMs,
    required int serverTimeMs,
  }) = _GameStartedImpl;

  factory GameStarted.fromJson(Map<String, dynamic> jsonSerialization) {
    return GameStarted(
      seq: jsonSerialization['seq'] as int,
      endsAtServerTimeMs: jsonSerialization['endsAtServerTimeMs'] as int,
      remainingMs: jsonSerialization['remainingMs'] as int,
      serverTimeMs: jsonSerialization['serverTimeMs'] as int,
    );
  }

  int endsAtServerTimeMs;

  int remainingMs;

  int serverTimeMs;

  /// Returns a shallow copy of this [GameStarted]
  /// with some or all fields replaced by the given arguments.
  @override
  @_isc.useResult
  GameStarted copyWith({
    int? seq,
    int? endsAtServerTimeMs,
    int? remainingMs,
    int? serverTimeMs,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'GameStarted',
      'seq': seq,
      'endsAtServerTimeMs': endsAtServerTimeMs,
      'remainingMs': remainingMs,
      'serverTimeMs': serverTimeMs,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'GameStarted',
      'seq': seq,
      'endsAtServerTimeMs': endsAtServerTimeMs,
      'remainingMs': remainingMs,
      'serverTimeMs': serverTimeMs,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _GameStartedImpl extends GameStarted {
  _GameStartedImpl({
    required int seq,
    required int endsAtServerTimeMs,
    required int remainingMs,
    required int serverTimeMs,
  }) : super._(
         seq: seq,
         endsAtServerTimeMs: endsAtServerTimeMs,
         remainingMs: remainingMs,
         serverTimeMs: serverTimeMs,
       );

  /// Returns a shallow copy of this [GameStarted]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  GameStarted copyWith({
    int? seq,
    int? endsAtServerTimeMs,
    int? remainingMs,
    int? serverTimeMs,
  }) {
    return GameStarted(
      seq: seq ?? this.seq,
      endsAtServerTimeMs: endsAtServerTimeMs ?? this.endsAtServerTimeMs,
      remainingMs: remainingMs ?? this.remainingMs,
      serverTimeMs: serverTimeMs ?? this.serverTimeMs,
    );
  }
}
