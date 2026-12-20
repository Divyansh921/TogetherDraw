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

/// A player inside a room, as sent to clients. Never contains the player token.
abstract class Player
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  Player._({
    required this.playerId,
    required this.nickname,
    required this.isHost,
    required this.tintIndex,
  });

  factory Player({
    required _isc.UuidValue playerId,
    required String nickname,
    required bool isHost,
    required int tintIndex,
  }) = _PlayerImpl;

  factory Player.fromJson(Map<String, dynamic> jsonSerialization) {
    return Player(
      playerId: _isc.UuidValueJsonExtension.fromJson(
        jsonSerialization['playerId'],
      ),
      nickname: jsonSerialization['nickname'] as String,
      isHost: _isc.BoolJsonExtension.fromJson(jsonSerialization['isHost']),
      tintIndex: jsonSerialization['tintIndex'] as int,
    );
  }

  _isc.UuidValue playerId;

  String nickname;

  bool isHost;

  /// Index into the shared player tint palette, assigned by the server.
  int tintIndex;

  /// Returns a shallow copy of this [Player]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  Player copyWith({
    _isc.UuidValue? playerId,
    String? nickname,
    bool? isHost,
    int? tintIndex,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Player',
      'playerId': playerId.toJson(),
      'nickname': nickname,
      'isHost': isHost,
      'tintIndex': tintIndex,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'Player',
      'playerId': playerId.toJson(),
      'nickname': nickname,
      'isHost': isHost,
      'tintIndex': tintIndex,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _PlayerImpl extends Player {
  _PlayerImpl({
    required _isc.UuidValue playerId,
    required String nickname,
    required bool isHost,
    required int tintIndex,
  }) : super._(
         playerId: playerId,
         nickname: nickname,
         isHost: isHost,
         tintIndex: tintIndex,
       );

  /// Returns a shallow copy of this [Player]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  Player copyWith({
    _isc.UuidValue? playerId,
    String? nickname,
    bool? isHost,
    int? tintIndex,
  }) {
    return Player(
      playerId: playerId ?? this.playerId,
      nickname: nickname ?? this.nickname,
      isHost: isHost ?? this.isHost,
      tintIndex: tintIndex ?? this.tintIndex,
    );
  }
}
