import 'dart:math';

import 'package:test/test.dart';
import 'package:togetherdraw_server/src/rooms/room_code.dart';

import '../support/test_support.dart';

void main() {
  group('generateRoomCode', () {
    test('pads to six digits and preserves leading zeros', () {
      expect(generateRoomCode(ScriptedRandom([0])), '000000');
      expect(generateRoomCode(ScriptedRandom([7])), '000007');
      expect(generateRoomCode(ScriptedRandom([42])), '000042');
      expect(generateRoomCode(ScriptedRandom([12345])), '012345');
      expect(generateRoomCode(ScriptedRandom([999999])), '999999');
    });

    test('always produces six ASCII digits with a secure random source', () {
      final random = Random.secure();
      final pattern = RegExp(r'^[0-9]{6}$');
      for (var i = 0; i < 2000; i++) {
        final code = generateRoomCode(random);
        expect(code.length, 6);
        expect(pattern.hasMatch(code), isTrue, reason: 'bad code: $code');
      }
    });
  });

  group('isValidRoomCode', () {
    test('accepts exactly six ASCII digits', () {
      expect(isValidRoomCode('000000'), isTrue);
      expect(isValidRoomCode('012345'), isTrue);
      expect(isValidRoomCode('999999'), isTrue);
    });

    test('rejects wrong lengths', () {
      expect(isValidRoomCode(''), isFalse);
      expect(isValidRoomCode('12345'), isFalse);
      expect(isValidRoomCode('1234567'), isFalse);
    });

    test('rejects non-digit characters', () {
      expect(isValidRoomCode('12345a'), isFalse);
      expect(isValidRoomCode('abcdef'), isFalse);
      expect(isValidRoomCode('123 456'), isFalse);
      expect(isValidRoomCode(' 123456'), isFalse);
      expect(isValidRoomCode('123456 '), isFalse);
      expect(isValidRoomCode('123456\n'), isFalse);
      expect(isValidRoomCode('-12345'), isFalse);
      expect(isValidRoomCode('+123456'), isFalse);
      expect(isValidRoomCode('12.456'), isFalse);
    });

    test('rejects non-ASCII digits', () {
      expect(isValidRoomCode('１２３４５６'), isFalse);
      expect(isValidRoomCode('١٢٣٤٥٦'), isFalse);
    });
  });
}
