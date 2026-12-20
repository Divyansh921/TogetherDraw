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
import 'dart:typed_data' as _idt;
import 'package:serverpod/serverpod.dart' as _is;
import 'package:togetherdraw_server/src/generated/game_mode.dart' as _itd87v9u;
import 'package:togetherdraw_server/src/generated/stroke_batch_input.dart'
    as _iowqrt8a;
import '../rooms/room_endpoint.dart' as _idkvzxf4;

class Endpoints extends _is.EndpointDispatch {
  @override
  void initializeEndpoints(_is.Server server) {
    initializeOwnEndpoints(server);
  }

  @override
  void initializeOwnEndpoints(_is.Server server) {
    var endpoints = <String, _is.Endpoint>{
      'room': _idkvzxf4.RoomEndpoint()
        ..initialize(
          server,
          'room',
          null,
        ),
    };
    connectors['room'] = _is.EndpointConnector(
      name: 'room',
      endpoint: endpoints['room']!,
      methodConnectors: {
        'createRoom': _is.MethodConnector(
          name: 'createRoom',
          params: {
            'nickname': _is.ParameterDescription(
              name: 'nickname',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'mode': _is.ParameterDescription(
              name: 'mode',
              type: _is.getType<_itd87v9u.GameMode>(),
              nullable: false,
            ),
            'durationSeconds': _is.ParameterDescription(
              name: 'durationSeconds',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['room'] as _idkvzxf4.RoomEndpoint).createRoom(
                    session,
                    params['nickname'],
                    params['mode'],
                    params['durationSeconds'],
                  ),
        ),
        'joinRoom': _is.MethodConnector(
          name: 'joinRoom',
          params: {
            'code': _is.ParameterDescription(
              name: 'code',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'nickname': _is.ParameterDescription(
              name: 'nickname',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'playerToken': _is.ParameterDescription(
              name: 'playerToken',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['room'] as _idkvzxf4.RoomEndpoint).joinRoom(
                session,
                params['code'],
                params['nickname'],
                playerToken: params['playerToken'],
              ),
        ),
        'startGame': _is.MethodConnector(
          name: 'startGame',
          params: {
            'code': _is.ParameterDescription(
              name: 'code',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'playerToken': _is.ParameterDescription(
              name: 'playerToken',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['room'] as _idkvzxf4.RoomEndpoint).startGame(
                    session,
                    params['code'],
                    params['playerToken'],
                  ),
        ),
        'changeMode': _is.MethodConnector(
          name: 'changeMode',
          params: {
            'code': _is.ParameterDescription(
              name: 'code',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'playerToken': _is.ParameterDescription(
              name: 'playerToken',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'mode': _is.ParameterDescription(
              name: 'mode',
              type: _is.getType<_itd87v9u.GameMode>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['room'] as _idkvzxf4.RoomEndpoint).changeMode(
                    session,
                    params['code'],
                    params['playerToken'],
                    params['mode'],
                  ),
        ),
        'kickPlayer': _is.MethodConnector(
          name: 'kickPlayer',
          params: {
            'code': _is.ParameterDescription(
              name: 'code',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'playerToken': _is.ParameterDescription(
              name: 'playerToken',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'targetPlayerId': _is.ParameterDescription(
              name: 'targetPlayerId',
              type: _is.getType<_is.UuidValue>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['room'] as _idkvzxf4.RoomEndpoint).kickPlayer(
                    session,
                    params['code'],
                    params['playerToken'],
                    params['targetPlayerId'],
                  ),
        ),
        'endRoom': _is.MethodConnector(
          name: 'endRoom',
          params: {
            'code': _is.ParameterDescription(
              name: 'code',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'playerToken': _is.ParameterDescription(
              name: 'playerToken',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['room'] as _idkvzxf4.RoomEndpoint).endRoom(
                session,
                params['code'],
                params['playerToken'],
              ),
        ),
        'submitStrokeBatch': _is.MethodConnector(
          name: 'submitStrokeBatch',
          params: {
            'code': _is.ParameterDescription(
              name: 'code',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'playerToken': _is.ParameterDescription(
              name: 'playerToken',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'batch': _is.ParameterDescription(
              name: 'batch',
              type: _is.getType<_iowqrt8a.StrokeBatchInput>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['room'] as _idkvzxf4.RoomEndpoint)
                  .submitStrokeBatch(
                    session,
                    params['code'],
                    params['playerToken'],
                    params['batch'],
                  ),
        ),
        'undoStroke': _is.MethodConnector(
          name: 'undoStroke',
          params: {
            'code': _is.ParameterDescription(
              name: 'code',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'playerToken': _is.ParameterDescription(
              name: 'playerToken',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['room'] as _idkvzxf4.RoomEndpoint).undoStroke(
                    session,
                    params['code'],
                    params['playerToken'],
                  ),
        ),
        'clearCanvas': _is.MethodConnector(
          name: 'clearCanvas',
          params: {
            'code': _is.ParameterDescription(
              name: 'code',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'playerToken': _is.ParameterDescription(
              name: 'playerToken',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['room'] as _idkvzxf4.RoomEndpoint).clearCanvas(
                    session,
                    params['code'],
                    params['playerToken'],
                  ),
        ),
        'submitSoloDrawing': _is.MethodConnector(
          name: 'submitSoloDrawing',
          params: {
            'code': _is.ParameterDescription(
              name: 'code',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'playerToken': _is.ParameterDescription(
              name: 'playerToken',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'imagePng': _is.ParameterDescription(
              name: 'imagePng',
              type: _is.getType<_idt.ByteData>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['room'] as _idkvzxf4.RoomEndpoint)
                  .submitSoloDrawing(
                    session,
                    params['code'],
                    params['playerToken'],
                    params['imagePng'],
                  ),
        ),
        'setPickAndGuessCycles': _is.MethodConnector(
          name: 'setPickAndGuessCycles',
          params: {
            'code': _is.ParameterDescription(
              name: 'code',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'playerToken': _is.ParameterDescription(
              name: 'playerToken',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'cycles': _is.ParameterDescription(
              name: 'cycles',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['room'] as _idkvzxf4.RoomEndpoint)
                  .setPickAndGuessCycles(
                    session,
                    params['code'],
                    params['playerToken'],
                    params['cycles'],
                  ),
        ),
        'choosePickWord': _is.MethodConnector(
          name: 'choosePickWord',
          params: {
            'code': _is.ParameterDescription(
              name: 'code',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'playerToken': _is.ParameterDescription(
              name: 'playerToken',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'word': _is.ParameterDescription(
              name: 'word',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['room'] as _idkvzxf4.RoomEndpoint).choosePickWord(
                    session,
                    params['code'],
                    params['playerToken'],
                    params['word'],
                  ),
        ),
        'getWordChoices': _is.MethodConnector(
          name: 'getWordChoices',
          params: {
            'code': _is.ParameterDescription(
              name: 'code',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'playerToken': _is.ParameterDescription(
              name: 'playerToken',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['room'] as _idkvzxf4.RoomEndpoint).getWordChoices(
                    session,
                    params['code'],
                    params['playerToken'],
                  ),
        ),
        'getDrawerWord': _is.MethodConnector(
          name: 'getDrawerWord',
          params: {
            'code': _is.ParameterDescription(
              name: 'code',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'playerToken': _is.ParameterDescription(
              name: 'playerToken',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['room'] as _idkvzxf4.RoomEndpoint).getDrawerWord(
                    session,
                    params['code'],
                    params['playerToken'],
                  ),
        ),
        'submitGuess': _is.MethodConnector(
          name: 'submitGuess',
          params: {
            'code': _is.ParameterDescription(
              name: 'code',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'playerToken': _is.ParameterDescription(
              name: 'playerToken',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'guess': _is.ParameterDescription(
              name: 'guess',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['room'] as _idkvzxf4.RoomEndpoint).submitGuess(
                    session,
                    params['code'],
                    params['playerToken'],
                    params['guess'],
                  ),
        ),
        'leaveRoom': _is.MethodConnector(
          name: 'leaveRoom',
          params: {
            'code': _is.ParameterDescription(
              name: 'code',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'playerToken': _is.ParameterDescription(
              name: 'playerToken',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['room'] as _idkvzxf4.RoomEndpoint).leaveRoom(
                    session,
                    params['code'],
                    params['playerToken'],
                  ),
        ),
        'watchRoom': _is.MethodStreamConnector(
          name: 'watchRoom',
          params: {
            'code': _is.ParameterDescription(
              name: 'code',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'playerToken': _is.ParameterDescription(
              name: 'playerToken',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['room'] as _idkvzxf4.RoomEndpoint).watchRoom(
                session,
                params['code'],
                params['playerToken'],
              ),
        ),
      },
    );
  }
}
