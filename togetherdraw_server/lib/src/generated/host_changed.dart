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

/// The host migrated to the oldest remaining player after the previous host left.
abstract class HostChanged extends _il2as5qe.RoomEvent
    implements _is.SerializableModel, _is.ProtocolSerialization {
  HostChanged._({
    required super.seq,
    required this.hostPlayerId,
  });

  factory HostChanged({
    required int seq,
    required _is.UuidValue hostPlayerId,
  }) = _HostChangedImpl;

  factory HostChanged.fromJson(Map<String, dynamic> jsonSerialization) {
    return HostChanged(
      seq: jsonSerialization['seq'] as int,
      hostPlayerId: _is.UuidValueJsonExtension.fromJson(
        jsonSerialization['hostPlayerId'],
      ),
    );
  }

  _is.UuidValue hostPlayerId;

  /// Returns a shallow copy of this [HostChanged]
  /// with some or all fields replaced by the given arguments.
  @override
  @_is.useResult
  HostChanged copyWith({
    int? seq,
    _is.UuidValue? hostPlayerId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'HostChanged',
      'seq': seq,
      'hostPlayerId': hostPlayerId.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'HostChanged',
      'seq': seq,
      'hostPlayerId': hostPlayerId.toJson(),
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _HostChangedImpl extends HostChanged {
  _HostChangedImpl({
    required int seq,
    required _is.UuidValue hostPlayerId,
  }) : super._(
         seq: seq,
         hostPlayerId: hostPlayerId,
       );

  /// Returns a shallow copy of this [HostChanged]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  HostChanged copyWith({
    int? seq,
    _is.UuidValue? hostPlayerId,
  }) {
    return HostChanged(
      seq: seq ?? this.seq,
      hostPlayerId: hostPlayerId ?? this.hostPlayerId,
    );
  }
}
