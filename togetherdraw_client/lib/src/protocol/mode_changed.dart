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

/// The host changed the game mode in the lobby.
abstract class ModeChanged extends _il2as5qe.RoomEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ModeChanged._({
    required super.seq,
    required this.mode,
  });

  factory ModeChanged({
    required int seq,
    required _idsugxt8.GameMode mode,
  }) = _ModeChangedImpl;

  factory ModeChanged.fromJson(Map<String, dynamic> jsonSerialization) {
    return ModeChanged(
      seq: jsonSerialization['seq'] as int,
      mode: _idsugxt8.GameMode.fromJson((jsonSerialization['mode'] as String)),
    );
  }

  _idsugxt8.GameMode mode;

  /// Returns a shallow copy of this [ModeChanged]
  /// with some or all fields replaced by the given arguments.
  @override
  @_isc.useResult
  ModeChanged copyWith({
    int? seq,
    _idsugxt8.GameMode? mode,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ModeChanged',
      'seq': seq,
      'mode': mode.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ModeChanged',
      'seq': seq,
      'mode': mode.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ModeChangedImpl extends ModeChanged {
  _ModeChangedImpl({
    required int seq,
    required _idsugxt8.GameMode mode,
  }) : super._(
         seq: seq,
         mode: mode,
       );

  /// Returns a shallow copy of this [ModeChanged]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ModeChanged copyWith({
    int? seq,
    _idsugxt8.GameMode? mode,
  }) {
    return ModeChanged(
      seq: seq ?? this.seq,
      mode: mode ?? this.mode,
    );
  }
}
