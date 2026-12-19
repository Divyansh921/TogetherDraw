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
  });

  factory Room({
    required String code,
    required _isc.UuidValue hostPlayerId,
    required _ih14k0ra.RoomPhase phase,
    required _idsugxt8.GameMode mode,
    required int durationSeconds,
    required List<_imuqra0a.Player> players,
    int? endsAtServerTimeMs,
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
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _RoomImpl extends Room {
  _RoomImpl({
    required String code,
    required _isc.UuidValue hostPlayerId,
    required _ih14k0ra.RoomPhase phase,
    required _idsugxt8.GameMode mode,
    required int durationSeconds,
    required List<_imuqra0a.Player> players,
    int? endsAtServerTimeMs,
  }) : super._(
         code: code,
         hostPlayerId: hostPlayerId,
         phase: phase,
         mode: mode,
         durationSeconds: durationSeconds,
         players: players,
         endsAtServerTimeMs: endsAtServerTimeMs,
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
    );
  }
}
