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
import 'package:togetherdraw_client/src/protocol/protocol.dart' as _ig07gvvq;
import 'game_mode.dart' as _idsugxt8;
import 'pick_and_guess_turn.dart' as _iju03hql;
import 'player.dart' as _imuqra0a;
import 'room_phase.dart' as _ih14k0ra;

/// Authoritative room state sent to clients.
abstract class Room
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  Room._({
    required this.code,
    required this.hostPlayerId,
    required this.phase,
    required this.mode,
    required this.durationSeconds,
    required this.players,
    this.endsAtServerTimeMs,
    this.uploadWindowEndsAtServerTimeMs,
    this.pickAndGuessCycles,
    this.pickAndGuess,
  });

  factory Room({
    required String code,
    required _isc.UuidValue hostPlayerId,
    required _ih14k0ra.RoomPhase phase,
    required _idsugxt8.GameMode mode,
    required int durationSeconds,
    required List<_imuqra0a.Player> players,
    int? endsAtServerTimeMs,
    int? uploadWindowEndsAtServerTimeMs,
    int? pickAndGuessCycles,
    _iju03hql.PickAndGuessTurn? pickAndGuess,
  }) = _RoomImpl;

  factory Room.fromJson(Map<String, dynamic> jsonSerialization) {
    return Room(
      code: jsonSerialization['code'] as String,
      hostPlayerId: _isc.UuidValueJsonExtension.fromJson(
        jsonSerialization['hostPlayerId'],
      ),
      phase: _ih14k0ra.RoomPhase.fromJson(
        (jsonSerialization['phase'] as String),
      ),
      mode: _idsugxt8.GameMode.fromJson((jsonSerialization['mode'] as String)),
      durationSeconds: jsonSerialization['durationSeconds'] as int,
      players: _ig07gvvq.Protocol().deserialize<List<_imuqra0a.Player>>(
        jsonSerialization['players'],
      ),
      endsAtServerTimeMs: jsonSerialization['endsAtServerTimeMs'] as int?,
      uploadWindowEndsAtServerTimeMs:
          jsonSerialization['uploadWindowEndsAtServerTimeMs'] as int?,
      pickAndGuessCycles: jsonSerialization['pickAndGuessCycles'] as int?,
      pickAndGuess: jsonSerialization['pickAndGuess'] == null
          ? null
          : _ig07gvvq.Protocol().deserialize<_iju03hql.PickAndGuessTurn>(
              jsonSerialization['pickAndGuess'],
            ),
    );
  }

  String code;

  _isc.UuidValue hostPlayerId;

  _ih14k0ra.RoomPhase phase;

  _idsugxt8.GameMode mode;

  int durationSeconds;

  List<_imuqra0a.Player> players;

  /// Server epoch milliseconds when the current round ends. Null outside an active round.
  int? endsAtServerTimeMs;

  /// End of the Mode 2 upload window, in server epoch milliseconds. Set only
  /// after the deadline while PNG uploads are still accepted.
  int? uploadWindowEndsAtServerTimeMs;

  /// Number of pick-and-guess cycles chosen by the host (1 to 3); set only in
  /// pick-and-guess rooms.
  int? pickAndGuessCycles;

  /// Current pick-and-guess turn; null outside an active or finished
  /// pick-and-guess game.
  _iju03hql.PickAndGuessTurn? pickAndGuess;

  /// Returns a shallow copy of this [Room]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  Room copyWith({
    String? code,
    _isc.UuidValue? hostPlayerId,
    _ih14k0ra.RoomPhase? phase,
    _idsugxt8.GameMode? mode,
    int? durationSeconds,
    List<_imuqra0a.Player>? players,
    int? endsAtServerTimeMs,
    int? uploadWindowEndsAtServerTimeMs,
    int? pickAndGuessCycles,
    _iju03hql.PickAndGuessTurn? pickAndGuess =
        const _UndefinedRoom$pickAndGuess(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Room',
      'code': code,
      'hostPlayerId': hostPlayerId.toJson(),
      'phase': phase.toJson(),
      'mode': mode.toJson(),
      'durationSeconds': durationSeconds,
      'players': players.toJson(valueToJson: (v) => v.toJson()),
      if (endsAtServerTimeMs != null) 'endsAtServerTimeMs': endsAtServerTimeMs,
      if (uploadWindowEndsAtServerTimeMs != null)
        'uploadWindowEndsAtServerTimeMs': uploadWindowEndsAtServerTimeMs,
      if (pickAndGuessCycles != null) 'pickAndGuessCycles': pickAndGuessCycles,
      if (pickAndGuess != null) 'pickAndGuess': pickAndGuess?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'Room',
      'code': code,
      'hostPlayerId': hostPlayerId.toJson(),
      'phase': phase.toJson(),
      'mode': mode.toJson(),
      'durationSeconds': durationSeconds,
      'players': players.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (endsAtServerTimeMs != null) 'endsAtServerTimeMs': endsAtServerTimeMs,
      if (uploadWindowEndsAtServerTimeMs != null)
        'uploadWindowEndsAtServerTimeMs': uploadWindowEndsAtServerTimeMs,
      if (pickAndGuessCycles != null) 'pickAndGuessCycles': pickAndGuessCycles,
      if (pickAndGuess != null)
        'pickAndGuess': pickAndGuess?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedRoom$pickAndGuess extends _isc.UndefinedSentinel
    implements _iju03hql.PickAndGuessTurn {
  const _UndefinedRoom$pickAndGuess();
}

class _RoomImpl extends Room {
  _RoomImpl({
    required String code,
    required _isc.UuidValue hostPlayerId,
    required _ih14k0ra.RoomPhase phase,
    required _idsugxt8.GameMode mode,
    required int durationSeconds,
    required List<_imuqra0a.Player> players,
    int? endsAtServerTimeMs,
    int? uploadWindowEndsAtServerTimeMs,
    int? pickAndGuessCycles,
    _iju03hql.PickAndGuessTurn? pickAndGuess,
  }) : super._(
         code: code,
         hostPlayerId: hostPlayerId,
         phase: phase,
         mode: mode,
         durationSeconds: durationSeconds,
         players: players,
         endsAtServerTimeMs: endsAtServerTimeMs,
         uploadWindowEndsAtServerTimeMs: uploadWindowEndsAtServerTimeMs,
         pickAndGuessCycles: pickAndGuessCycles,
         pickAndGuess: pickAndGuess,
       );

  /// Returns a shallow copy of this [Room]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  Room copyWith({
    String? code,
    _isc.UuidValue? hostPlayerId,
    _ih14k0ra.RoomPhase? phase,
    _idsugxt8.GameMode? mode,
    int? durationSeconds,
    List<_imuqra0a.Player>? players,
    Object? endsAtServerTimeMs = _Undefined,
    Object? uploadWindowEndsAtServerTimeMs = _Undefined,
    Object? pickAndGuessCycles = _Undefined,
    _iju03hql.PickAndGuessTurn? pickAndGuess =
        const _UndefinedRoom$pickAndGuess(),
  }) {
    return Room(
      code: code ?? this.code,
      hostPlayerId: hostPlayerId ?? this.hostPlayerId,
      phase: phase ?? this.phase,
      mode: mode ?? this.mode,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      players: players ?? this.players.map((e0) => e0.copyWith()).toList(),
      endsAtServerTimeMs: endsAtServerTimeMs is int?
          ? endsAtServerTimeMs
          : this.endsAtServerTimeMs,
      uploadWindowEndsAtServerTimeMs: uploadWindowEndsAtServerTimeMs is int?
          ? uploadWindowEndsAtServerTimeMs
          : this.uploadWindowEndsAtServerTimeMs,
      pickAndGuessCycles: pickAndGuessCycles is int?
          ? pickAndGuessCycles
          : this.pickAndGuessCycles,
      pickAndGuess: pickAndGuess is _isc.UndefinedSentinel
          ? this.pickAndGuess?.copyWith()
          : pickAndGuess,
    );
  }
}
