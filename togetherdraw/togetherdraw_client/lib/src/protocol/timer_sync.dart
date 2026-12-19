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

/// Periodic server-clock update while a round is running.
abstract class TimerSync extends _il2as5qe.RoomEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  TimerSync._({
    required super.seq,
    required this.endsAtServerTimeMs,
    required this.remainingMs,
    required this.serverTimeMs,
  });

  factory TimerSync({
    required int seq,
    required int endsAtServerTimeMs,
    required int remainingMs,
    required int serverTimeMs,
  }) = _TimerSyncImpl;

  factory TimerSync.fromJson(Map<String, dynamic> jsonSerialization) {
    return TimerSync(
      seq: jsonSerialization['seq'] as int,
      endsAtServerTimeMs: jsonSerialization['endsAtServerTimeMs'] as int,
      remainingMs: jsonSerialization['remainingMs'] as int,
      serverTimeMs: jsonSerialization['serverTimeMs'] as int,
    );
  }

  int endsAtServerTimeMs;

  int remainingMs;

  int serverTimeMs;

  /// Returns a shallow copy of this [TimerSync]
  /// with some or all fields replaced by the given arguments.
  @override
  @_isc.useResult
  TimerSync copyWith({
    int? seq,
    int? endsAtServerTimeMs,
    int? remainingMs,
    int? serverTimeMs,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'TimerSync',
      'seq': seq,
      'endsAtServerTimeMs': endsAtServerTimeMs,
      'remainingMs': remainingMs,
      'serverTimeMs': serverTimeMs,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'TimerSync',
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

class _TimerSyncImpl extends TimerSync {
  _TimerSyncImpl({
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

  /// Returns a shallow copy of this [TimerSync]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  TimerSync copyWith({
    int? seq,
    int? endsAtServerTimeMs,
    int? remainingMs,
    int? serverTimeMs,
  }) {
    return TimerSync(
      seq: seq ?? this.seq,
      endsAtServerTimeMs: endsAtServerTimeMs ?? this.endsAtServerTimeMs,
      remainingMs: remainingMs ?? this.remainingMs,
      serverTimeMs: serverTimeMs ?? this.serverTimeMs,
    );
  }
}
