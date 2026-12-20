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

/// The host changed the number of pick-and-guess cycles in the lobby.
abstract class PickCyclesChanged extends _il2as5qe.RoomEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PickCyclesChanged._({
    required super.seq,
    required this.cycles,
  });

  factory PickCyclesChanged({
    required int seq,
    required int cycles,
  }) = _PickCyclesChangedImpl;

  factory PickCyclesChanged.fromJson(Map<String, dynamic> jsonSerialization) {
    return PickCyclesChanged(
      seq: jsonSerialization['seq'] as int,
      cycles: jsonSerialization['cycles'] as int,
    );
  }

  /// Number of cycles, 1 to 3.
  int cycles;

  /// Returns a shallow copy of this [PickCyclesChanged]
  /// with some or all fields replaced by the given arguments.
  @override
  @_isc.useResult
  PickCyclesChanged copyWith({
    int? seq,
    int? cycles,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PickCyclesChanged',
      'seq': seq,
      'cycles': cycles,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PickCyclesChanged',
      'seq': seq,
      'cycles': cycles,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _PickCyclesChangedImpl extends PickCyclesChanged {
  _PickCyclesChangedImpl({
    required int seq,
    required int cycles,
  }) : super._(
         seq: seq,
         cycles: cycles,
       );

  /// Returns a shallow copy of this [PickCyclesChanged]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PickCyclesChanged copyWith({
    int? seq,
    int? cycles,
  }) {
    return PickCyclesChanged(
      seq: seq ?? this.seq,
      cycles: cycles ?? this.cycles,
    );
  }
}
