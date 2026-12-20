import 'package:serverpod/serverpod.dart' show Uuid;
import 'package:test/test.dart';
import 'package:togetherdraw_server/src/generated/protocol.dart';
import 'package:togetherdraw_server/src/rooms/room_service.dart';

import '../support/test_support.dart';
import 'test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod('Given the room endpoints', (sessionBuilder, endpoints) {
    setUp(RoomService.instance.reset);
    tearDown(RoomService.instance.reset);

    Future<RoomSession> createRoom({
      String nickname = 'Host',
      GameMode mode = GameMode.sharedCanvas,
      int durationSeconds = 90,
    }) => endpoints.room.createRoom(
      sessionBuilder,
      nickname,
      mode,
      durationSeconds,
    );

    Future<RoomSession> joinRoom(
      String code, {
      String nickname = 'Guest',
      String? playerToken,
    }) => endpoints.room.joinRoom(
      sessionBuilder,
      code,
      nickname,
      playerToken: playerToken,
    );

    group('createRoom', () {
      test(
        'when the host creates a room then a code, player token and host snapshot are returned',
        () async {
          final session = await createRoom(
            nickname: '  Alice\u0007 ',
            mode: GameMode.pickAndGuess,
            durationSeconds: 120,
          );

          expect(RegExp(r'^[0-9]{6}$').hasMatch(session.room.code), isTrue);
          expect(session.playerToken, isNotEmpty);
          expect(session.room.hostPlayerId, session.playerId);
          expect(session.room.phase, RoomPhase.lobby);
          expect(session.room.mode, GameMode.pickAndGuess);
          expect(session.room.durationSeconds, 120);
          expect(session.room.players.single.nickname, 'Alice');
          expect(session.room.players.single.isHost, isTrue);
        },
      );

      test(
        'when the duration is not one of the allowed options then the server rejects it',
        () async {
          for (final duration in const [
            0,
            30,
            59,
            61,
            89,
            91,
            119,
            121,
            149,
            151,
            179,
            181,
            300,
            -60,
          ]) {
            await expectLater(
              createRoom(durationSeconds: duration),
              throwsRoomError(RoomErrorCode.invalidDuration),
              reason: 'duration $duration must be rejected',
            );
          }
          expect(RoomService.instance.activeRoomCount, 0);
        },
      );

      test(
        'when the duration is one of the allowed options then the room is created',
        () async {
          for (final duration in const [60, 90, 120, 150, 180]) {
            final session = await createRoom(durationSeconds: duration);
            expect(session.room.durationSeconds, duration);
          }
        },
      );

      test(
        'when the nickname is invalid then the server rejects the room',
        () async {
          for (final nickname in [
            '',
            '   ',
            '\u0000\u0007',
            '12345678901234567',
          ]) {
            await expectLater(
              createRoom(nickname: nickname),
              throwsRoomError(RoomErrorCode.invalidNickname),
            );
          }
          expect(RoomService.instance.activeRoomCount, 0);
        },
      );
    });

    group('joinRoom', () {
      test(
        'when a player joins with the code then they receive their own token and the room grows',
        () async {
          final host = await createRoom();
          final guest = await joinRoom(
            host.room.code,
            nickname: '  Bob\u0000 ',
          );

          expect(guest.playerToken, isNot(host.playerToken));
          expect(guest.playerId, isNot(host.playerId));
          expect(guest.room.players, hasLength(2));
          expect(guest.room.players.last.nickname, 'Bob');
          expect(guest.room.players.last.isHost, isFalse);
          expect(guest.room.hostPlayerId, host.playerId);
        },
      );

      test(
        'when the nickname is already taken then it is auto-suffixed',
        () async {
          final host = await createRoom(nickname: 'Sam');
          final second = await joinRoom(host.room.code, nickname: 'Sam');
          final third = await joinRoom(host.room.code, nickname: 'Sam');

          expect(second.room.players.last.nickname, 'Sam 2');
          expect(third.room.players.last.nickname, 'Sam 3');
        },
      );

      test('when the code is malformed then the server rejects it', () async {
        await createRoom();
        for (final code in ['', '12345', '1234567', 'abcdef', ' 123456']) {
          await expectLater(
            joinRoom(code),
            throwsRoomError(RoomErrorCode.invalidRoomCode),
          );
        }
      });

      test('when the code is unknown then the server rejects it', () async {
        await createRoom();
        await expectLater(
          joinRoom('999999'),
          throwsRoomError(RoomErrorCode.roomNotFound),
        );
      });

      test(
        'when the game already started then a join without a token is rejected',
        () async {
          final host = await createRoom();
          await endpoints.room.startGame(
            sessionBuilder,
            host.room.code,
            host.playerToken,
          );

          await expectLater(
            joinRoom(host.room.code, nickname: 'Late'),
            throwsRoomError(RoomErrorCode.gameAlreadyStarted),
          );
        },
      );

      test(
        'when the game already started then rejoining with a valid token succeeds',
        () async {
          final host = await createRoom();
          final guest = await joinRoom(host.room.code, nickname: 'Guest');
          await endpoints.room.startGame(
            sessionBuilder,
            host.room.code,
            host.playerToken,
          );

          final rejoin = await joinRoom(
            host.room.code,
            nickname: 'Ignored',
            playerToken: guest.playerToken,
          );

          expect(rejoin.playerId, guest.playerId);
          expect(rejoin.playerToken, guest.playerToken);
          expect(rejoin.room.phase, RoomPhase.playing);
          expect(rejoin.room.players, hasLength(2));
        },
      );

      test(
        'when the token is not valid for the room then the server rejects it',
        () async {
          final host = await createRoom();
          final otherHost = await createRoom(nickname: 'Other');

          await expectLater(
            joinRoom(host.room.code, nickname: 'Mallory', playerToken: 'bogus'),
            throwsRoomError(RoomErrorCode.invalidToken),
          );
          await expectLater(
            joinRoom(
              host.room.code,
              nickname: 'Mallory',
              playerToken: otherHost.playerToken,
            ),
            throwsRoomError(RoomErrorCode.invalidToken),
          );
        },
      );

      test(
        'when 12 players are in the room then the 13th join is rejected as roomFull',
        () async {
          final host = await createRoom(nickname: 'P0');
          for (var i = 1; i < 12; i++) {
            await joinRoom(host.room.code, nickname: 'P$i');
          }

          await expectLater(
            joinRoom(host.room.code, nickname: 'P12'),
            throwsRoomError(RoomErrorCode.roomFull),
          );

          final snapshot = await joinRoom(
            host.room.code,
            nickname: '',
            playerToken: host.playerToken,
          );
          expect(snapshot.room.players, hasLength(12));
        },
      );

      test('when the nickname is invalid then the join is rejected', () async {
        final host = await createRoom();

        await expectLater(
          joinRoom(host.room.code, nickname: '   '),
          throwsRoomError(RoomErrorCode.invalidNickname),
        );
        await expectLater(
          joinRoom(host.room.code, nickname: '12345678901234567'),
          throwsRoomError(RoomErrorCode.invalidNickname),
        );
      });
    });

    group('host-only actions', () {
      test(
        'when a non-host calls host-only actions then the server rejects them',
        () async {
          final host = await createRoom();
          final guest = await joinRoom(host.room.code, nickname: 'Guest');
          final code = host.room.code;

          await expectLater(
            endpoints.room.startGame(sessionBuilder, code, guest.playerToken),
            throwsRoomError(RoomErrorCode.notHost),
          );
          await expectLater(
            endpoints.room.changeMode(
              sessionBuilder,
              code,
              guest.playerToken,
              GameMode.pickAndGuess,
            ),
            throwsRoomError(RoomErrorCode.notHost),
          );
          await expectLater(
            endpoints.room.kickPlayer(
              sessionBuilder,
              code,
              guest.playerToken,
              host.playerId,
            ),
            throwsRoomError(RoomErrorCode.notHost),
          );
          await expectLater(
            endpoints.room.endRoom(sessionBuilder, code, guest.playerToken),
            throwsRoomError(RoomErrorCode.notHost),
          );
          await expectLater(
            endpoints.room.clearCanvas(sessionBuilder, code, guest.playerToken),
            throwsRoomError(RoomErrorCode.notHost),
          );
          await expectLater(
            endpoints.room.setPickAndGuessCycles(
              sessionBuilder,
              code,
              guest.playerToken,
              2,
            ),
            throwsRoomError(RoomErrorCode.notHost),
          );

          final snapshot = await joinRoom(
            code,
            nickname: '',
            playerToken: host.playerToken,
          );
          expect(snapshot.room.phase, RoomPhase.lobby);
          expect(snapshot.room.mode, GameMode.sharedCanvas);
          expect(snapshot.room.players, hasLength(2));
        },
      );

      test(
        'when the token is forged then host actions are rejected as invalidToken',
        () async {
          final host = await createRoom();
          final code = host.room.code;

          await expectLater(
            endpoints.room.startGame(sessionBuilder, code, 'forged-token'),
            throwsRoomError(RoomErrorCode.invalidToken),
          );
          await expectLater(
            endpoints.room.endRoom(sessionBuilder, code, ''),
            throwsRoomError(RoomErrorCode.invalidToken),
          );
          await expectLater(
            endpoints.room.clearCanvas(
              sessionBuilder,
              code,
              'forged-token',
            ),
            throwsRoomError(RoomErrorCode.invalidToken),
          );
          await expectLater(
            endpoints.room.setPickAndGuessCycles(
              sessionBuilder,
              code,
              'forged-token',
              2,
            ),
            throwsRoomError(RoomErrorCode.invalidToken),
          );
        },
      );

      test(
        'when the host starts the game then the phase becomes playing and later changes are rejected',
        () async {
          final host = await createRoom();
          final code = host.room.code;

          final room = await endpoints.room.startGame(
            sessionBuilder,
            code,
            host.playerToken,
          );
          expect(room.phase, RoomPhase.playing);

          await expectLater(
            endpoints.room.startGame(sessionBuilder, code, host.playerToken),
            throwsRoomError(RoomErrorCode.invalidRoomState),
          );
          await expectLater(
            endpoints.room.changeMode(
              sessionBuilder,
              code,
              host.playerToken,
              GameMode.sharedCanvas,
            ),
            throwsRoomError(RoomErrorCode.invalidRoomState),
          );
        },
      );

      test(
        'when the host changes the mode in the lobby then the room is updated',
        () async {
          final host = await createRoom(mode: GameMode.sharedCanvas);

          final room = await endpoints.room.changeMode(
            sessionBuilder,
            host.room.code,
            host.playerToken,
            GameMode.soloCanvasAi,
          );

          expect(room.mode, GameMode.soloCanvasAi);
        },
      );

      test(
        'when the host kicks a player then the player is removed and their token is invalidated',
        () async {
          final host = await createRoom();
          final guest = await joinRoom(host.room.code, nickname: 'Guest');

          final room = await endpoints.room.kickPlayer(
            sessionBuilder,
            host.room.code,
            host.playerToken,
            guest.playerId,
          );

          expect(room.players.map((p) => p.playerId), [host.playerId]);
          await expectLater(
            joinRoom(
              host.room.code,
              nickname: 'Guest',
              playerToken: guest.playerToken,
            ),
            throwsRoomError(RoomErrorCode.invalidToken),
          );
        },
      );

      test(
        'when the host kicks then unknown targets, the host and started games are rejected',
        () async {
          final host = await createRoom();
          final guest = await joinRoom(host.room.code, nickname: 'Guest');
          final code = host.room.code;

          await expectLater(
            endpoints.room.kickPlayer(
              sessionBuilder,
              code,
              host.playerToken,
              const Uuid().v4obj(),
            ),
            throwsRoomError(RoomErrorCode.playerNotFound),
          );
          await expectLater(
            endpoints.room.kickPlayer(
              sessionBuilder,
              code,
              host.playerToken,
              host.playerId,
            ),
            throwsRoomError(RoomErrorCode.cannotKickHost),
          );

          await endpoints.room.startGame(
            sessionBuilder,
            code,
            host.playerToken,
          );
          await expectLater(
            endpoints.room.kickPlayer(
              sessionBuilder,
              code,
              host.playerToken,
              guest.playerId,
            ),
            throwsRoomError(RoomErrorCode.invalidRoomState),
          );
        },
      );

      test(
        'when the host ends the room then the code and tokens stop working',
        () async {
          final host = await createRoom();
          final guest = await joinRoom(host.room.code, nickname: 'Guest');
          final code = host.room.code;

          await endpoints.room.endRoom(sessionBuilder, code, host.playerToken);

          await expectLater(
            joinRoom(code, nickname: 'New'),
            throwsRoomError(RoomErrorCode.roomNotFound),
          );
          await expectLater(
            joinRoom(code, nickname: '', playerToken: guest.playerToken),
            throwsRoomError(RoomErrorCode.roomNotFound),
          );
          await expectLater(
            endpoints.room.startGame(sessionBuilder, code, host.playerToken),
            throwsRoomError(RoomErrorCode.roomNotFound),
          );
        },
      );
    });

    group('rate limiting', () {
      test(
        'when one IP exceeds the join attempt limit then further joins are rate limited',
        () async {
          final host = await createRoom();

          // Test sessions have no HTTP request, so every call shares the
          // 'unknown' fallback IP bucket.
          for (var i = 0; i < 20; i++) {
            await expectLater(
              joinRoom('999999', nickname: 'Guest'),
              throwsRoomError(RoomErrorCode.roomNotFound),
              reason: 'attempt ${i + 1} should be processed',
            );
          }

          await expectLater(
            joinRoom(host.room.code, nickname: 'Guest'),
            throwsA(
              isA<RoomException>()
                  .having((e) => e.error, 'error', RoomErrorCode.rateLimited)
                  .having(
                    (e) => e.retryAfterSeconds,
                    'retryAfterSeconds',
                    greaterThan(0),
                  ),
            ),
          );

          // The blocked attempt did not change the room. (A host action is used
          // to read the room because join calls from this IP are now limited.)
          final room = await endpoints.room.changeMode(
            sessionBuilder,
            host.room.code,
            host.playerToken,
            GameMode.sharedCanvas,
          );
          expect(room.players, hasLength(1));
        },
      );
    });
  });
}
