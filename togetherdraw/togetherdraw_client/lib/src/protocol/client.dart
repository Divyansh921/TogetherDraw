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
import 'dart:async' as _ida;
import 'package:http/http.dart' as _i85jenna;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import 'package:togetherdraw_client/src/protocol/game_mode.dart' as _il575qto;
import 'package:togetherdraw_client/src/protocol/room.dart' as _ixhog28m;
import 'package:togetherdraw_client/src/protocol/room_event.dart' as _ifs9r8mb;
import 'package:togetherdraw_client/src/protocol/room_session.dart'
    as _i3n5g8v3;
import 'protocol.dart' as _il2as5qe;

/// Anonymous identity and room management.
///
/// Host-only actions take the caller's `playerToken` and the host check is
/// always performed on the server; no endpoint accepts a client-sent host
/// flag.
/// {@category Endpoint}
class EndpointRoom extends _isc.EndpointRef {
  EndpointRoom(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'room';

  _ida.Future<_i3n5g8v3.RoomSession> createRoom(
    String nickname,
    _il575qto.GameMode mode,
    int durationSeconds,
  ) => caller.callServerEndpoint<_i3n5g8v3.RoomSession>(
    'room',
    'createRoom',
    {
      'nickname': nickname,
      'mode': mode,
      'durationSeconds': durationSeconds,
    },
  );

  /// Joins [code] as [nickname]. Pass [playerToken] to rejoin an existing
  /// player (the only way back in once the game has started).
  _ida.Future<_i3n5g8v3.RoomSession> joinRoom(
    String code,
    String nickname, {
    String? playerToken,
  }) => caller.callServerEndpoint<_i3n5g8v3.RoomSession>(
    'room',
    'joinRoom',
    {
      'code': code,
      'nickname': nickname,
      'playerToken': playerToken,
    },
  );

  /// First event is always a full [RoomSnapshot] ([seq] = current room
  /// sequence), followed by incremental events with strictly increasing [seq].
  /// Reconnecting simply calls this method again to get a fresh snapshot.
  _ida.Stream<_ifs9r8mb.RoomEvent> watchRoom(
    String code,
    String playerToken,
  ) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_ifs9r8mb.RoomEvent>,
        _ifs9r8mb.RoomEvent
      >(
        'room',
        'watchRoom',
        {
          'code': code,
          'playerToken': playerToken,
        },
        {},
      );

  _ida.Future<_ixhog28m.Room> startGame(
    String code,
    String playerToken,
  ) => caller.callServerEndpoint<_ixhog28m.Room>(
    'room',
    'startGame',
    {
      'code': code,
      'playerToken': playerToken,
    },
  );

  _ida.Future<_ixhog28m.Room> changeMode(
    String code,
    String playerToken,
    _il575qto.GameMode mode,
  ) => caller.callServerEndpoint<_ixhog28m.Room>(
    'room',
    'changeMode',
    {
      'code': code,
      'playerToken': playerToken,
      'mode': mode,
    },
  );

  _ida.Future<_ixhog28m.Room> kickPlayer(
    String code,
    String playerToken,
    _isc.UuidValue targetPlayerId,
  ) => caller.callServerEndpoint<_ixhog28m.Room>(
    'room',
    'kickPlayer',
    {
      'code': code,
      'playerToken': playerToken,
      'targetPlayerId': targetPlayerId,
    },
  );

  _ida.Future<void> endRoom(
    String code,
    String playerToken,
  ) => caller.callServerEndpoint<void>(
    'room',
    'endRoom',
    {
      'code': code,
      'playerToken': playerToken,
    },
  );
}

class Client extends _isc.ServerpodClientShared {
  Client(
    String host, {
    dynamic securityContext,
    Duration? streamingConnectionTimeout,
    Duration? connectionTimeout,
    Function(
      _isc.MethodCallContext,
      Object,
      StackTrace,
    )?
    onFailedCall,
    Function(_isc.MethodCallContext)? onSucceededCall,
    bool? disconnectStreamsOnLostInternetConnection,
    _i85jenna.Client? httpClientOverride,
  }) : super(
         host,
         _il2as5qe.Protocol(),
         securityContext: securityContext,
         streamingConnectionTimeout: streamingConnectionTimeout,
         connectionTimeout: connectionTimeout,
         onFailedCall: onFailedCall,
         onSucceededCall: onSucceededCall,
         disconnectStreamsOnLostInternetConnection:
             disconnectStreamsOnLostInternetConnection,
         httpClientOverride: httpClientOverride,
       );

  late final EndpointRoom room = EndpointRoom(this);

  @override
  Map<String, _isc.EndpointRef> get endpointRefLookup => {'room': room};

  @override
  Map<String, _isc.ModuleEndpointCaller> get moduleLookup => {};
}
