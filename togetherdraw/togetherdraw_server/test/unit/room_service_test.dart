import 'package:serverpod/serverpod.dart' show Uuid;
import 'package:test/test.dart';
import 'package:togetherdraw_server/src/generated/protocol.dart';
import 'package:togetherdraw_server/src/rooms/join_rate_limiter.dart';
import 'package:togetherdraw_server/src/rooms/room_rules.dart';
import 'package:togetherdraw_server/src/rooms/room_service.dart';

import '../support/test_support.dart';

void main() {
  late FakeClock clock;
  late RoomService service;

  setUp(() {
    clock = FakeClock();
    service = buildService(clock: clock);
  });

  RoomSession createRoom({
    String nickname = 'Host',
    GameMode mode = GameMode.sharedCanvas,
    int durationSeconds = 90,
  }) => service.createRoom(
    nickname: nickname,
    mode: mode,
    durationSeconds: durationSeconds,
  );

  RoomSession joinRoom(
    String code, {
    String nickname = 'Guest',
    String ip = '10.0.0.1',
    String? playerToken,
  }) => service.joinRoom(
    code: code,
    nickname: nickname,
    clientIp: ip,
    playerToken: playerToken,
  );

  group('createRoom', () {
    test('creates a lobby room hosted by the creator', () {
      final session = createRoom(
        nickname: '  Alice\u0007 ',
        mode: GameMode.pickAndGuess,
        durationSeconds: 120,
      );

      expect(RegExp(r'^[0-9]{6}$').hasMatch(session.room.code), isTrue);
      expect(session.room.hostPlayerId, session.playerId);
      expect(session.room.phase, RoomPhase.lobby);
      expect(session.room.mode, GameMode.pickAndGuess);
      expect(session.room.durationSeconds, 120);
      expect(session.room.players, hasLength(1));

      final host = session.room.players.single;
      expect(host.playerId, session.playerId);
      expect(host.nickname, 'Alice');
      expect(host.isHost, isTrue);
      expect(session.playerToken, isNotEmpty);
      expect(service.activeRoomCount, 1);
      expect(service.hasActiveRoom(session.room.code), isTrue);
    });

    test('never exposes the player token inside the Room snapshot', () {
      final session = createRoom();
      expect(
        session.room.toJson().toString(),
        isNot(contains(session.playerToken)),
      );
    });

    test('generates distinct high-entropy tokens per player', () {
      final host = createRoom();
      final guest = joinRoom(host.room.code);

      expect(guest.playerToken, isNot(host.playerToken));
      expect(host.playerToken.length, greaterThanOrEqualTo(40));
      expect(guest.playerToken.length, greaterThanOrEqualTo(40));
      expect(host.playerToken, isNot(contains('=')));
    });

    test('accepts every allowed round duration', () {
      for (final duration in const [60, 90, 120, 150, 180]) {
        final session = createRoom(durationSeconds: duration);
        expect(
          session.room.durationSeconds,
          duration,
          reason: 'duration $duration',
        );
      }
      expect(service.activeRoomCount, 5);
    });

    test('rejects every duration outside the allowed set', () {
      const invalidDurations = [
        0,
        1,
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
        3600,
        -60,
      ];
      for (final duration in invalidDurations) {
        expect(
          () => createRoom(durationSeconds: duration),
          throwsRoomError(RoomErrorCode.invalidDuration),
          reason: 'duration $duration must be rejected',
        );
      }
      expect(service.activeRoomCount, 0);
      expect(allowedRoundDurations, {60, 90, 120, 150, 180});
    });

    test('rejects invalid nicknames without creating a room', () {
      for (final nickname in [
        '',
        '   ',
        '\u0000\u0007\u009F',
        '12345678901234567',
      ]) {
        expect(
          () => createRoom(nickname: nickname),
          throwsRoomError(RoomErrorCode.invalidNickname),
          reason: 'nickname "$nickname" must be rejected',
        );
      }
      expect(service.activeRoomCount, 0);
    });

    test(
      'retries code generation until the code is unique among active rooms',
      () {
        final svc = buildService(
          clock: clock,
          codeRandom: ScriptedRandom([42, 42, 7, 9]),
        );

        final first = svc.createRoom(
          nickname: 'A',
          mode: GameMode.sharedCanvas,
          durationSeconds: 60,
        );
        final second = svc.createRoom(
          nickname: 'B',
          mode: GameMode.sharedCanvas,
          durationSeconds: 60,
        );
        final third = svc.createRoom(
          nickname: 'C',
          mode: GameMode.sharedCanvas,
          durationSeconds: 60,
        );

        expect(first.room.code, '000042');
        expect(second.room.code, '000007');
        expect(third.room.code, '000009');
        expect(svc.activeRoomCount, 3);
      },
    );

    test('keeps leading zeros and treats the code as a String', () {
      final svc = buildService(clock: clock, codeRandom: ScriptedRandom([42]));
      final host = svc.createRoom(
        nickname: 'Host',
        mode: GameMode.sharedCanvas,
        durationSeconds: 60,
      );

      expect(host.room.code, '000042');
      final guest = svc.joinRoom(
        code: '000042',
        nickname: 'Guest',
        clientIp: '10.0.0.1',
      );
      expect(guest.room.code, '000042');
      expect(
        () => svc.joinRoom(code: '42', nickname: 'Guest', clientIp: '10.0.0.2'),
        throwsRoomError(RoomErrorCode.invalidRoomCode),
      );
    });

    test('gives up after repeated code collisions', () {
      final svc = buildService(
        clock: clock,
        codeRandom: ScriptedRandom(List.filled(101, 42)),
      );
      svc.createRoom(
        nickname: 'A',
        mode: GameMode.sharedCanvas,
        durationSeconds: 60,
      );

      expect(
        () => svc.createRoom(
          nickname: 'B',
          mode: GameMode.sharedCanvas,
          durationSeconds: 60,
        ),
        throwsStateError,
      );
      expect(svc.activeRoomCount, 1);
    });
  });

  group('joinRoom', () {
    test('joins an open room as a non-host player', () {
      final host = createRoom(nickname: 'Host');
      final guest = joinRoom(host.room.code, nickname: '  Guest\u0000 ');

      expect(guest.playerId, isNot(host.playerId));
      expect(guest.playerToken, isNot(host.playerToken));
      expect(guest.room.code, host.room.code);
      expect(guest.room.hostPlayerId, host.playerId);
      expect(guest.room.players, hasLength(2));

      final guestPlayer = guest.room.players.firstWhere(
        (p) => p.playerId == guest.playerId,
      );
      expect(guestPlayer.nickname, 'Guest');
      expect(guestPlayer.isHost, isFalse);
      expect(guest.room.players.where((p) => p.isHost), hasLength(1));
    });

    test('auto-suffixes duplicate nicknames with " 2", " 3", ...', () {
      final host = createRoom(nickname: 'Sam');
      final second = joinRoom(host.room.code, nickname: 'Sam');
      final third = joinRoom(host.room.code, nickname: '  Sam  ');
      final fourth = joinRoom(host.room.code, nickname: 'sam');

      expect(second.room.players.last.nickname, 'Sam 2');
      expect(third.room.players.last.nickname, 'Sam 3');
      expect(fourth.room.players.last.nickname, 'sam 4');
      expect(
        [for (final p in fourth.room.players) p.nickname],
        ['Sam', 'Sam 2', 'Sam 3', 'sam 4'],
      );
    });

    test(
      'rejoining with a valid token returns the same player without adding one',
      () {
        final host = createRoom();
        final guest = joinRoom(host.room.code, nickname: 'Guest');

        final rejoin = joinRoom(
          host.room.code,
          nickname: '',
          playerToken: guest.playerToken,
        );

        expect(rejoin.playerId, guest.playerId);
        expect(rejoin.playerToken, guest.playerToken);
        expect(rejoin.room.players, hasLength(2));
        expect(rejoin.room.players.last.nickname, 'Guest');
      },
    );

    test('allows rejoining with a valid token after the game started', () {
      final host = createRoom();
      final guest = joinRoom(host.room.code, nickname: 'Guest');
      service.startGame(code: host.room.code, token: host.playerToken);

      final rejoin = joinRoom(
        host.room.code,
        nickname: 'Ignored',
        playerToken: guest.playerToken,
      );

      expect(rejoin.playerId, guest.playerId);
      expect(rejoin.playerToken, guest.playerToken);
      expect(rejoin.room.phase, RoomPhase.playing);
      expect(rejoin.room.players, hasLength(2));
    });

    test('rejects malformed room codes', () {
      for (final code in [
        '',
        '12345',
        '1234567',
        'abcdef',
        '12 456',
        ' 123456',
        '１２３４５６',
      ]) {
        expect(
          () => joinRoom(code, nickname: 'Guest'),
          throwsRoomError(RoomErrorCode.invalidRoomCode),
          reason: 'code "$code" must be rejected',
        );
      }
    });

    test('rejects unknown room codes', () {
      createRoom();

      expect(
        () => joinRoom('999999', nickname: 'Guest'),
        throwsRoomError(RoomErrorCode.roomNotFound),
      );
      expect(service.activeRoomCount, 1);
    });

    test('rejects joining a started game without a token', () {
      final host = createRoom();
      service.startGame(code: host.room.code, token: host.playerToken);

      expect(
        () => joinRoom(host.room.code, nickname: 'Late'),
        throwsRoomError(RoomErrorCode.gameAlreadyStarted),
      );
    });

    test(
      'rejects an empty or unknown token even while the room is still in the lobby',
      () {
        final host = createRoom();
        service.startGame(code: host.room.code, token: host.playerToken);

        expect(
          () => joinRoom(host.room.code, nickname: 'Late', playerToken: ''),
          throwsRoomError(RoomErrorCode.invalidToken),
        );
        expect(
          () => joinRoom(
            host.room.code,
            nickname: 'Late',
            playerToken: 'not-a-real-token',
          ),
          throwsRoomError(RoomErrorCode.invalidToken),
        );
      },
    );

    test('rejects tokens that belong to a different room', () {
      final hostA = createRoom(nickname: 'HostA');
      final hostB = createRoom(nickname: 'HostB');

      expect(
        () => joinRoom(
          hostA.room.code,
          nickname: 'Mallory',
          playerToken: hostB.playerToken,
        ),
        throwsRoomError(RoomErrorCode.invalidToken),
      );

      final snapshot = joinRoom(
        hostA.room.code,
        nickname: '',
        playerToken: hostA.playerToken,
      );
      expect(snapshot.room.players, hasLength(1));
    });

    test('accepts exactly 12 players and rejects the 13th as roomFull', () {
      expect(maxPlayersPerRoom, 12);
      final host = createRoom(nickname: 'P0');
      String? guestToken;
      for (var i = 1; i < 12; i++) {
        final session = joinRoom(host.room.code, nickname: 'P$i');
        guestToken ??= session.playerToken;
      }

      expect(
        () => joinRoom(host.room.code, nickname: 'P12'),
        throwsRoomError(RoomErrorCode.roomFull),
      );

      final snapshot = joinRoom(
        host.room.code,
        nickname: '',
        playerToken: host.playerToken,
      );
      expect(snapshot.room.players, hasLength(12));
      expect(
        snapshot.room.players.map((p) => p.nickname),
        isNot(contains('P12')),
      );

      // An existing player can still rejoin a full room with a valid token.
      final rejoin = joinRoom(
        host.room.code,
        nickname: '',
        playerToken: guestToken,
      );
      expect(rejoin.room.players, hasLength(12));
    });

    test(
      'reports gameAlreadyStarted before roomFull once a full room starts',
      () {
        final host = createRoom(nickname: 'P0');
        for (var i = 1; i < 12; i++) {
          joinRoom(host.room.code, nickname: 'P$i');
        }
        service.startGame(code: host.room.code, token: host.playerToken);

        expect(
          () => joinRoom(host.room.code, nickname: 'P12'),
          throwsRoomError(RoomErrorCode.gameAlreadyStarted),
        );
      },
    );

    test('rejects invalid nicknames on join without changing the roster', () {
      final host = createRoom();

      for (final nickname in ['', '   ', '\u0000\u0007', '12345678901234567']) {
        expect(
          () => joinRoom(host.room.code, nickname: nickname),
          throwsRoomError(RoomErrorCode.invalidNickname),
          reason: 'nickname "$nickname" must be rejected',
        );
      }

      final snapshot = joinRoom(
        host.room.code,
        nickname: '',
        playerToken: host.playerToken,
      );
      expect(snapshot.room.players, hasLength(1));
    });
  });

  group('host-only actions', () {
    late RoomSession host;
    late RoomSession guest;
    late String code;

    setUp(() {
      host = createRoom(nickname: 'Host');
      guest = joinRoom(host.room.code, nickname: 'Guest');
      code = host.room.code;
    });

    Room currentRoom(String token) =>
        joinRoom(code, nickname: '', playerToken: token).room;

    group('startGame', () {
      test('host can start the game', () {
        final room = service.startGame(code: code, token: host.playerToken);

        expect(room.phase, RoomPhase.playing);
        expect(room.players, hasLength(2));
      });

      test('rejects a non-host token without changing the phase', () {
        expect(
          () => service.startGame(code: code, token: guest.playerToken),
          throwsRoomError(RoomErrorCode.notHost),
        );
        expect(currentRoom(guest.playerToken).phase, RoomPhase.lobby);
      });

      test('rejects unknown, empty and malformed tokens as invalidToken', () {
        for (final token in ['', 'bogus', '${host.playerToken}x']) {
          expect(
            () => service.startGame(code: code, token: token),
            throwsRoomError(RoomErrorCode.invalidToken),
            reason: 'token "$token" must be rejected',
          );
        }
        expect(currentRoom(host.playerToken).phase, RoomPhase.lobby);
      });

      test('rejects a valid token issued for another room', () {
        final otherHost = createRoom(nickname: 'Other');

        expect(
          () => service.startGame(code: code, token: otherHost.playerToken),
          throwsRoomError(RoomErrorCode.invalidToken),
        );
      });

      test('rejects starting an already started game', () {
        service.startGame(code: code, token: host.playerToken);

        expect(
          () => service.startGame(code: code, token: host.playerToken),
          throwsRoomError(RoomErrorCode.invalidRoomState),
        );
      });

      test('rejects malformed and unknown room codes', () {
        expect(
          () => service.startGame(code: '12345', token: host.playerToken),
          throwsRoomError(RoomErrorCode.invalidRoomCode),
        );
        expect(
          () => service.startGame(code: '999999', token: host.playerToken),
          throwsRoomError(RoomErrorCode.roomNotFound),
        );
      });
    });

    group('changeMode', () {
      test('host can change the mode in the lobby', () {
        for (final mode in GameMode.values) {
          final room = service.changeMode(
            code: code,
            token: host.playerToken,
            mode: mode,
          );
          expect(room.mode, mode);
        }
      });

      test('rejects a non-host token without changing the mode', () {
        expect(
          () => service.changeMode(
            code: code,
            token: guest.playerToken,
            mode: GameMode.pickAndGuess,
          ),
          throwsRoomError(RoomErrorCode.notHost),
        );
        expect(currentRoom(host.playerToken).mode, GameMode.sharedCanvas);
      });

      test('rejects invalid tokens', () {
        expect(
          () => service.changeMode(
            code: code,
            token: '',
            mode: GameMode.pickAndGuess,
          ),
          throwsRoomError(RoomErrorCode.invalidToken),
        );
        expect(
          () => service.changeMode(
            code: code,
            token: 'bogus',
            mode: GameMode.pickAndGuess,
          ),
          throwsRoomError(RoomErrorCode.invalidToken),
        );
        expect(currentRoom(host.playerToken).mode, GameMode.sharedCanvas);
      });

      test('rejects changing the mode after the game started', () {
        service.startGame(code: code, token: host.playerToken);

        expect(
          () => service.changeMode(
            code: code,
            token: host.playerToken,
            mode: GameMode.pickAndGuess,
          ),
          throwsRoomError(RoomErrorCode.invalidRoomState),
        );
        expect(currentRoom(host.playerToken).mode, GameMode.sharedCanvas);
      });

      test('checks host status before room state', () {
        service.startGame(code: code, token: host.playerToken);

        expect(
          () => service.changeMode(
            code: code,
            token: guest.playerToken,
            mode: GameMode.pickAndGuess,
          ),
          throwsRoomError(RoomErrorCode.notHost),
        );
      });
    });

    group('kickPlayer', () {
      test('host can remove a player and the kicked token stops working', () {
        final room = service.kickPlayer(
          code: code,
          token: host.playerToken,
          targetPlayerId: guest.playerId,
        );

        expect(room.players.map((p) => p.playerId), [host.playerId]);
        expect(room.players.single.isHost, isTrue);

        expect(
          () => service.startGame(code: code, token: guest.playerToken),
          throwsRoomError(RoomErrorCode.invalidToken),
        );
        expect(
          () =>
              joinRoom(code, nickname: 'Guest', playerToken: guest.playerToken),
          throwsRoomError(RoomErrorCode.invalidToken),
        );
      });

      test('frees the kicked player nickname for a fresh join', () {
        service.kickPlayer(
          code: code,
          token: host.playerToken,
          targetPlayerId: guest.playerId,
        );

        final rejoin = joinRoom(code, nickname: 'Guest');

        expect(rejoin.playerId, isNot(guest.playerId));
        expect(
          [for (final p in rejoin.room.players) p.nickname],
          ['Host', 'Guest'],
        );
      });

      test('rejects a non-host token and keeps the target in the room', () {
        expect(
          () => service.kickPlayer(
            code: code,
            token: guest.playerToken,
            targetPlayerId: host.playerId,
          ),
          throwsRoomError(RoomErrorCode.notHost),
        );
        expect(
          () => service.kickPlayer(
            code: code,
            token: guest.playerToken,
            targetPlayerId: guest.playerId,
          ),
          throwsRoomError(RoomErrorCode.notHost),
        );
        expect(currentRoom(host.playerToken).players, hasLength(2));
      });

      test('rejects invalid tokens', () {
        expect(
          () => service.kickPlayer(
            code: code,
            token: 'bogus',
            targetPlayerId: guest.playerId,
          ),
          throwsRoomError(RoomErrorCode.invalidToken),
        );
        expect(currentRoom(host.playerToken).players, hasLength(2));
      });

      test('rejects an unknown target player', () {
        final unknownId = const Uuid().v4obj();

        expect(
          () => service.kickPlayer(
            code: code,
            token: host.playerToken,
            targetPlayerId: unknownId,
          ),
          throwsRoomError(RoomErrorCode.playerNotFound),
        );
        expect(currentRoom(host.playerToken).players, hasLength(2));
      });

      test('rejects kicking the host', () {
        expect(
          () => service.kickPlayer(
            code: code,
            token: host.playerToken,
            targetPlayerId: host.playerId,
          ),
          throwsRoomError(RoomErrorCode.cannotKickHost),
        );
        expect(currentRoom(host.playerToken).players, hasLength(2));
      });

      test('rejects kicking after the game started', () {
        service.startGame(code: code, token: host.playerToken);

        expect(
          () => service.kickPlayer(
            code: code,
            token: host.playerToken,
            targetPlayerId: guest.playerId,
          ),
          throwsRoomError(RoomErrorCode.invalidRoomState),
        );
        expect(currentRoom(host.playerToken).players, hasLength(2));
      });
    });

    group('endRoom', () {
      test(
        'host can end the room and all tokens and the code stop working',
        () {
          service.endRoom(code: code, token: host.playerToken);

          expect(service.hasActiveRoom(code), isFalse);
          expect(service.activeRoomCount, 0);
          expect(
            () => joinRoom(code, nickname: 'New'),
            throwsRoomError(RoomErrorCode.roomNotFound),
          );
          expect(
            () => joinRoom(code, nickname: '', playerToken: guest.playerToken),
            throwsRoomError(RoomErrorCode.roomNotFound),
          );
          expect(
            () => service.startGame(code: code, token: host.playerToken),
            throwsRoomError(RoomErrorCode.roomNotFound),
          );
        },
      );

      test('rejects a non-host token and keeps the room open', () {
        expect(
          () => service.endRoom(code: code, token: guest.playerToken),
          throwsRoomError(RoomErrorCode.notHost),
        );
        expect(service.hasActiveRoom(code), isTrue);
      });

      test('rejects invalid tokens', () {
        expect(
          () => service.endRoom(code: code, token: 'bogus'),
          throwsRoomError(RoomErrorCode.invalidToken),
        );
        expect(service.hasActiveRoom(code), isTrue);
      });

      test('host can end a room after the game started', () {
        service.startGame(code: code, token: host.playerToken);

        service.endRoom(code: code, token: host.playerToken);

        expect(service.activeRoomCount, 0);
      });

      test('rejects malformed and unknown room codes', () {
        expect(
          () => service.endRoom(code: '12', token: host.playerToken),
          throwsRoomError(RoomErrorCode.invalidRoomCode),
        );
        expect(
          () => service.endRoom(code: '999999', token: host.playerToken),
          throwsRoomError(RoomErrorCode.roomNotFound),
        );
        expect(service.hasActiveRoom(code), isTrue);
      });
    });
  });

  group('inactivity expiry', () {
    test('keeps a room just before 30 minutes of inactivity', () {
      final host = createRoom();
      clock.advance(const Duration(minutes: 29, seconds: 59));

      expect(service.sweepExpiredRooms(), 0);
      expect(service.hasActiveRoom(host.room.code), isTrue);

      final guest = joinRoom(host.room.code, nickname: 'Guest');
      expect(guest.room.players, hasLength(2));
    });

    test('expires a room at exactly 30 minutes of inactivity', () {
      final host = createRoom();
      final guest = joinRoom(host.room.code, nickname: 'Guest');
      clock.advance(const Duration(minutes: 30));

      expect(service.sweepExpiredRooms(), 1);
      expect(service.activeRoomCount, 0);

      expect(
        () => joinRoom(host.room.code, nickname: 'Late'),
        throwsRoomError(RoomErrorCode.roomNotFound),
      );
      expect(
        () => joinRoom(
          host.room.code,
          nickname: '',
          playerToken: guest.playerToken,
        ),
        throwsRoomError(RoomErrorCode.roomNotFound),
      );
      expect(
        () => service.startGame(code: host.room.code, token: host.playerToken),
        throwsRoomError(RoomErrorCode.roomNotFound),
      );
    });

    test('expires lazily on access even before the sweeper runs', () {
      final host = createRoom();
      final code = host.room.code;
      clock.advance(const Duration(minutes: 30));

      expect(service.hasActiveRoom(code), isTrue);
      expect(
        () => service.startGame(code: code, token: host.playerToken),
        throwsRoomError(RoomErrorCode.roomNotFound),
      );
      expect(service.hasActiveRoom(code), isFalse);
    });

    test('successful activity resets the inactivity window', () {
      final host = createRoom(nickname: 'Host');
      clock.advance(const Duration(minutes: 20));
      final guest = joinRoom(host.room.code, nickname: 'Guest');
      expect(guest.room.players, hasLength(2));

      clock.advance(const Duration(minutes: 20));
      expect(service.sweepExpiredRooms(), 0);

      clock.advance(const Duration(minutes: 9, seconds: 59));
      expect(service.sweepExpiredRooms(), 0);
      expect(service.hasActiveRoom(host.room.code), isTrue);

      clock.advance(const Duration(seconds: 1));
      expect(service.sweepExpiredRooms(), 1);
      expect(service.hasActiveRoom(host.room.code), isFalse);
    });

    test('host actions count as activity', () {
      final host = createRoom();
      joinRoom(host.room.code, nickname: 'Guest');
      clock.advance(const Duration(minutes: 25));

      service.changeMode(
        code: host.room.code,
        token: host.playerToken,
        mode: GameMode.pickAndGuess,
      );
      clock.advance(const Duration(minutes: 25));

      expect(service.sweepExpiredRooms(), 0);
      expect(service.hasActiveRoom(host.room.code), isTrue);
    });

    test('failed actions do not count as activity', () {
      final host = createRoom();
      final guest = joinRoom(host.room.code, nickname: 'Guest');
      clock.advance(const Duration(minutes: 29));

      expect(
        () => service.startGame(code: host.room.code, token: guest.playerToken),
        throwsRoomError(RoomErrorCode.notHost),
      );
      clock.advance(const Duration(minutes: 1));

      expect(service.sweepExpiredRooms(), 1);
      expect(service.hasActiveRoom(host.room.code), isFalse);
    });

    test(
      'frees the code after expiry and rejects tokens from the previous room',
      () {
        final svc = buildService(
          clock: clock,
          codeRandom: ScriptedRandom([42, 42]),
        );
        final first = svc.createRoom(
          nickname: 'OldHost',
          mode: GameMode.sharedCanvas,
          durationSeconds: 60,
        );
        expect(first.room.code, '000042');

        clock.advance(const Duration(minutes: 31));
        final second = svc.createRoom(
          nickname: 'NewHost',
          mode: GameMode.sharedCanvas,
          durationSeconds: 60,
        );

        expect(second.room.code, '000042');
        expect(second.playerId, isNot(first.playerId));
        expect(second.playerToken, isNot(first.playerToken));
        expect(
          () => svc.joinRoom(
            code: '000042',
            nickname: 'OldHost',
            clientIp: '10.0.0.1',
            playerToken: first.playerToken,
          ),
          throwsRoomError(RoomErrorCode.invalidToken),
        );
      },
    );

    test(
      'sweeper timer removes expired rooms automatically and stopSweeper halts it',
      () async {
        final svc = buildService(
          clock: clock,
          inactivityTimeout: const Duration(milliseconds: 30),
          sweepInterval: const Duration(milliseconds: 10),
        );
        addTearDown(svc.stopSweeper);

        final host = svc.createRoom(
          nickname: 'Host',
          mode: GameMode.sharedCanvas,
          durationSeconds: 60,
        );
        svc.startSweeper();

        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(
          svc.hasActiveRoom(host.room.code),
          isTrue,
          reason: 'clock has not advanced yet',
        );

        clock.advance(const Duration(milliseconds: 30));
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(svc.hasActiveRoom(host.room.code), isFalse);

        final second = svc.createRoom(
          nickname: 'Host',
          mode: GameMode.sharedCanvas,
          durationSeconds: 60,
        );
        svc.stopSweeper();
        clock.advance(const Duration(milliseconds: 40));
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(svc.hasActiveRoom(second.room.code), isTrue);
      },
    );
  });

  group('join rate limiting', () {
    late JoinRateLimiter limiter;
    late RoomService svc;

    setUp(() {
      limiter = JoinRateLimiter(
        maxAttempts: 3,
        window: const Duration(seconds: 60),
        clock: clock.now,
      );
      svc = buildService(clock: clock, joinRateLimiter: limiter);
    });

    test(
      'blocks an IP after too many join attempts even with a valid code',
      () {
        final host = svc.createRoom(
          nickname: 'Host',
          mode: GameMode.sharedCanvas,
          durationSeconds: 60,
        );

        for (var i = 0; i < 3; i++) {
          expect(
            () => svc.joinRoom(
              code: 'bad-code',
              nickname: 'Guest',
              clientIp: '9.9.9.9',
            ),
            throwsRoomError(RoomErrorCode.invalidRoomCode),
          );
        }

        expect(
          () => svc.joinRoom(
            code: host.room.code,
            nickname: 'Guest',
            clientIp: '9.9.9.9',
          ),
          throwsA(
            isA<RoomException>()
                .having((e) => e.error, 'error', RoomErrorCode.rateLimited)
                .having((e) => e.retryAfterSeconds, 'retryAfterSeconds', 60),
          ),
        );

        // The blocked attempt did not add a player.
        final snapshot = svc.joinRoom(
          code: host.room.code,
          nickname: '',
          clientIp: '8.8.8.8',
          playerToken: host.playerToken,
        );
        expect(snapshot.room.players, hasLength(1));
      },
    );

    test('limits each IP independently', () {
      final host = svc.createRoom(
        nickname: 'Host',
        mode: GameMode.sharedCanvas,
        durationSeconds: 60,
      );
      for (var i = 0; i < 3; i++) {
        expect(
          () => svc.joinRoom(
            code: 'bad-code',
            nickname: 'Guest',
            clientIp: '9.9.9.9',
          ),
          throwsRoomError(RoomErrorCode.invalidRoomCode),
        );
      }
      expect(
        () => svc.joinRoom(
          code: host.room.code,
          nickname: 'Guest',
          clientIp: '9.9.9.9',
        ),
        throwsRoomError(RoomErrorCode.rateLimited),
      );

      final guest = svc.joinRoom(
        code: host.room.code,
        nickname: 'Guest',
        clientIp: '8.8.8.8',
      );
      expect(guest.room.players, hasLength(2));
    });

    test('allows the IP again after the window passes', () {
      final host = svc.createRoom(
        nickname: 'Host',
        mode: GameMode.sharedCanvas,
        durationSeconds: 60,
      );
      for (var i = 0; i < 3; i++) {
        expect(
          () => svc.joinRoom(
            code: 'bad-code',
            nickname: 'Guest',
            clientIp: '9.9.9.9',
          ),
          throwsRoomError(RoomErrorCode.invalidRoomCode),
        );
      }
      expect(
        () => svc.joinRoom(
          code: host.room.code,
          nickname: 'Guest',
          clientIp: '9.9.9.9',
        ),
        throwsRoomError(RoomErrorCode.rateLimited),
      );

      clock.advance(const Duration(seconds: 60));

      final guest = svc.joinRoom(
        code: host.room.code,
        nickname: 'Guest',
        clientIp: '9.9.9.9',
      );
      expect(guest.room.players, hasLength(2));
    });

    test('rejoin attempts are rate limited too', () {
      final host = svc.createRoom(
        nickname: 'Host',
        mode: GameMode.sharedCanvas,
        durationSeconds: 60,
      );
      for (var i = 0; i < 3; i++) {
        svc.joinRoom(
          code: host.room.code,
          nickname: '',
          clientIp: '9.9.9.9',
          playerToken: host.playerToken,
        );
      }

      expect(
        () => svc.joinRoom(
          code: host.room.code,
          nickname: '',
          clientIp: '9.9.9.9',
          playerToken: host.playerToken,
        ),
        throwsRoomError(RoomErrorCode.rateLimited),
      );
    });
  });
}
