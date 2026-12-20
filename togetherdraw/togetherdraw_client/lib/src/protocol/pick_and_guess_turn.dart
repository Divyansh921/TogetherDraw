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
import 'pick_and_guess_stage.dart' as _i5llsg4c;

/// Server-owned state of the current pick-and-guess turn. Contains no secret
/// word and no word choices: those are delivered privately to the drawer.
abstract class PickAndGuessTurn
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PickAndGuessTurn._({
    required this.drawerPlayerId,
    required this.turnOrder,
    required this.cycleIndex,
    required this.totalCycles,
    required this.turnNumber,
    required this.stage,
    this.stageEndsAtServerTimeMs,
  });

  factory PickAndGuessTurn({
    required _isc.UuidValue drawerPlayerId,
    required List<_isc.UuidValue> turnOrder,
    required int cycleIndex,
    required int totalCycles,
    required int turnNumber,
    required _i5llsg4c.PickAndGuessStage stage,
    int? stageEndsAtServerTimeMs,
  }) = _PickAndGuessTurnImpl;

  factory PickAndGuessTurn.fromJson(Map<String, dynamic> jsonSerialization) {
    return PickAndGuessTurn(
      drawerPlayerId: _isc.UuidValueJsonExtension.fromJson(
        jsonSerialization['drawerPlayerId'],
      ),
      turnOrder: _ig07gvvq.Protocol().deserialize<List<_isc.UuidValue>>(
        jsonSerialization['turnOrder'],
      ),
      cycleIndex: jsonSerialization['cycleIndex'] as int,
      totalCycles: jsonSerialization['totalCycles'] as int,
      turnNumber: jsonSerialization['turnNumber'] as int,
      stage: _i5llsg4c.PickAndGuessStage.fromJson(
        (jsonSerialization['stage'] as String),
      ),
      stageEndsAtServerTimeMs:
          jsonSerialization['stageEndsAtServerTimeMs'] as int?,
    );
  }

  /// Player who draws this turn (or drew the just-finished round).
  _isc.UuidValue drawerPlayerId;

  /// Turn order shuffled once when the game started.
  List<_isc.UuidValue> turnOrder;

  /// Zero-based cycle number, from 0 to totalCycles - 1.
  int cycleIndex;

  /// Number of cycles the host chose, 1 to 3.
  int totalCycles;

  /// One-based number of this turn across the whole game.
  int turnNumber;

  _i5llsg4c.PickAndGuessStage stage;

  /// Server epoch milliseconds when the current stage ends; null when the
  /// game is finished.
  int? stageEndsAtServerTimeMs;

  /// Returns a shallow copy of this [PickAndGuessTurn]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PickAndGuessTurn copyWith({
    _isc.UuidValue? drawerPlayerId,
    List<_isc.UuidValue>? turnOrder,
    int? cycleIndex,
    int? totalCycles,
    int? turnNumber,
    _i5llsg4c.PickAndGuessStage? stage,
    int? stageEndsAtServerTimeMs,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PickAndGuessTurn',
      'drawerPlayerId': drawerPlayerId.toJson(),
      'turnOrder': turnOrder.toJson(valueToJson: (v) => v.toJson()),
      'cycleIndex': cycleIndex,
      'totalCycles': totalCycles,
      'turnNumber': turnNumber,
      'stage': stage.toJson(),
      if (stageEndsAtServerTimeMs != null)
        'stageEndsAtServerTimeMs': stageEndsAtServerTimeMs,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PickAndGuessTurn',
      'drawerPlayerId': drawerPlayerId.toJson(),
      'turnOrder': turnOrder.toJson(valueToJson: (v) => v.toJson()),
      'cycleIndex': cycleIndex,
      'totalCycles': totalCycles,
      'turnNumber': turnNumber,
      'stage': stage.toJson(),
      if (stageEndsAtServerTimeMs != null)
        'stageEndsAtServerTimeMs': stageEndsAtServerTimeMs,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _PickAndGuessTurnImpl extends PickAndGuessTurn {
  _PickAndGuessTurnImpl({
    required _isc.UuidValue drawerPlayerId,
    required List<_isc.UuidValue> turnOrder,
    required int cycleIndex,
    required int totalCycles,
    required int turnNumber,
    required _i5llsg4c.PickAndGuessStage stage,
    int? stageEndsAtServerTimeMs,
  }) : super._(
         drawerPlayerId: drawerPlayerId,
         turnOrder: turnOrder,
         cycleIndex: cycleIndex,
         totalCycles: totalCycles,
         turnNumber: turnNumber,
         stage: stage,
         stageEndsAtServerTimeMs: stageEndsAtServerTimeMs,
       );

  /// Returns a shallow copy of this [PickAndGuessTurn]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PickAndGuessTurn copyWith({
    _isc.UuidValue? drawerPlayerId,
    List<_isc.UuidValue>? turnOrder,
    int? cycleIndex,
    int? totalCycles,
    int? turnNumber,
    _i5llsg4c.PickAndGuessStage? stage,
    Object? stageEndsAtServerTimeMs = _Undefined,
  }) {
    return PickAndGuessTurn(
      drawerPlayerId: drawerPlayerId ?? this.drawerPlayerId,
      turnOrder: turnOrder ?? this.turnOrder.map((e0) => e0).toList(),
      cycleIndex: cycleIndex ?? this.cycleIndex,
      totalCycles: totalCycles ?? this.totalCycles,
      turnNumber: turnNumber ?? this.turnNumber,
      stage: stage ?? this.stage,
      stageEndsAtServerTimeMs: stageEndsAtServerTimeMs is int?
          ? stageEndsAtServerTimeMs
          : this.stageEndsAtServerTimeMs,
    );
  }
}
