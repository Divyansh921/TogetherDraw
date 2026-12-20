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
import 'dart:typed_data' as _idt;
import 'package:http/http.dart' as _i85jenna;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import 'package:togetherdraw_client/src/protocol/game_mode.dart' as _il575qto;
import 'package:togetherdraw_client/src/protocol/room.dart' as _ixhog28m;
import 'package:togetherdraw_client/src/protocol/room_event.dart' as _ifs9r8mb;
import 'package:togetherdraw_client/src/protocol/room_session.dart'
    as _i3n5g8v3;
import 'package:togetherdraw_client/src/protocol/stroke_batch_input.dart'
    as _i02vlo8p;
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

  /// Submits one batch of raw stroke points for the shared canvas. The server
  /// validates the batch, assigns the stroke its order and broadcasts it to
  /// every watcher. Batches arriving after the round deadline are accepted
  /// only during the 500 ms grace period, then rejected with `roundClosed`.
  _ida.Future<void> submitStrokeBatch(
    String code,
    String playerToken,
    _i02vlo8p.StrokeBatchInput batch,
  ) => caller.callServerEndpoint<void>(
    'room',
    'submitStrokeBatch',
    {
      'code': code,
      'playerToken': playerToken,
      'batch': batch,
    },
  );

  /// Undoes the caller's own last stroke and returns its server stroke id.
  /// Other players' strokes are never affected.
  _ida.Future<String> undoStroke(
    String code,
    String playerToken,
  ) => caller.callServerEndpoint<String>(
    'room',
    'undoStroke',
    {
      'code': code,
      'playerToken': playerToken,
    },
  );

  /// Clears the shared canvas. Host only; the host check uses the token.
  _ida.Future<void> clearCanvas(
    String code,
    String playerToken,
  ) => caller.callServerEndpoint<void>(
    'room',
    'clearCanvas',
    {
      'code': code,
      'playerToken': playerToken,
    },
  );

  /// Uploads this player's final PNG for a Mode 2 solo-canvas round. Accepted
  /// only during the 5 s window after the deadline; the server checks the PNG
  /// magic bytes and 256 KiB size limit and allows one upload per player.
  _ida.Future<void> submitSoloDrawing(
    String code,
    String playerToken,
    _idt.ByteData imagePng,
  ) => caller.callServerEndpoint<void>(
    'room',
    'submitSoloDrawing',
    {
      'code': code,
      'playerToken': playerToken,
      'imagePng': imagePng,
    },
  );

  /// Host-only lobby setting for pick-and-guess: number of complete drawing
  /// cycles (1 to 3). Each cycle every player draws once.
  _ida.Future<_ixhog28m.Room> setPickAndGuessCycles(
    String code,
    String playerToken,
    int cycles,
  ) => caller.callServerEndpoint<_ixhog28m.Room>(
    'room',
    'setPickAndGuessCycles',
    {
      'code': code,
      'playerToken': playerToken,
      'cycles': cycles,
    },
  );

  /// The current pick-and-guess drawer chooses one of the three privately
  /// offered words during the 15 s choice window.
  _ida.Future<void> choosePickWord(
    String code,
    String playerToken,
    String word,
  ) => caller.callServerEndpoint<void>(
    'room',
    'choosePickWord',
    {
      'code': code,
      'playerToken': playerToken,
      'word': word,
    },
  );

  /// Returns the three offered words only to the current pick-and-guess
  /// drawer during the choice window.
  _ida.Future<List<String>> getWordChoices(
    String code,
    String playerToken,
  ) => caller.callServerEndpoint<List<String>>(
    'room',
    'getWordChoices',
    {
      'code': code,
      'playerToken': playerToken,
    },
  );

  /// Returns the chosen word only to the current pick-and-guess drawer.
  _ida.Future<String> getDrawerWord(
    String code,
    String playerToken,
  ) => caller.callServerEndpoint<String>(
    'room',
    'getDrawerWord',
    {
      'code': code,
      'playerToken': playerToken,
    },
  );

  /// Submits a guess. Only wrong guesses are broadcast (masked and capped);
  /// a correct guess is announced without the guess text or secret word.
  _ida.Future<bool> submitGuess(
    String code,
    String playerToken,
    String guess,
  ) => caller.callServerEndpoint<bool>(
    'room',
    'submitGuess',
    {
      'code': code,
      'playerToken': playerToken,
      'guess': guess,
    },
  );

  /// Leaves the room. If the host leaves, host status migrates to the oldest
  /// remaining player; if nobody is left, the room ends.
  _ida.Future<void> leaveRoom(
    String code,
    String playerToken,
  ) => caller.callServerEndpoint<void>(
    'room',
    'leaveRoom',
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
