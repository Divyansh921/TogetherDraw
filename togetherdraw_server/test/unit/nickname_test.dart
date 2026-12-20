import 'package:test/test.dart';
import 'package:togetherdraw_server/src/generated/protocol.dart';
import 'package:togetherdraw_server/src/rooms/nickname.dart';

import '../support/test_support.dart';

void main() {
  group('normalizeNickname', () {
    test('trims surrounding whitespace', () {
      expect(normalizeNickname('   Alice   '), 'Alice');
      expect(normalizeNickname('\t Bob \n'), 'Bob');
    });

    test('strips C0, DEL and C1 control characters', () {
      expect(
        normalizeNickname('  A\u0000l\u001F\u007F\u0085i\u009Fce\r\n  '),
        'Alice',
      );
      expect(normalizeNickname('A\u0001\u0009B'), 'AB');
    });

    test('accepts 1 and 16 characters', () {
      expect(normalizeNickname('A'), 'A');
      expect(normalizeNickname('1234567890123456'), '1234567890123456');
    });

    test('keeps internal spaces', () {
      expect(normalizeNickname('  Mary Jane  '), 'Mary Jane');
    });

    test('counts Unicode code points, not UTF-16 units', () {
      const sixteenEmoji = '😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀';
      expect(normalizeNickname(sixteenEmoji), sixteenEmoji);
      expect(
        () => normalizeNickname('$sixteenEmoji😀'),
        throwsRoomError(RoomErrorCode.invalidNickname),
      );
    });

    test('strips control characters before measuring length', () {
      const sixteenChars = '1234567890123456';
      expect(normalizeNickname('\u0007$sixteenChars\u0007'), sixteenChars);
    });

    test('rejects an empty nickname', () {
      expect(
        () => normalizeNickname(''),
        throwsRoomError(RoomErrorCode.invalidNickname),
      );
    });

    test('rejects whitespace-only nicknames', () {
      expect(
        () => normalizeNickname('    \t\n '),
        throwsRoomError(RoomErrorCode.invalidNickname),
      );
    });

    test('rejects control-only nicknames', () {
      expect(
        () => normalizeNickname('\u0000\u001F\u007F\u0085'),
        throwsRoomError(RoomErrorCode.invalidNickname),
      );
    });

    test('rejects nicknames longer than 16 characters', () {
      expect(
        () => normalizeNickname('12345678901234567'),
        throwsRoomError(RoomErrorCode.invalidNickname),
      );
    });

    test('includes the original limit in the exception message', () {
      expect(
        () => normalizeNickname(''),
        throwsA(
          isA<RoomException>().having(
            (e) => e.error,
            'error',
            RoomErrorCode.invalidNickname,
          ),
        ),
      );
      try {
        normalizeNickname('12345678901234567');
        fail('Expected RoomException');
      } on RoomException catch (error) {
        expect(error.message, contains('16'));
      }
    });
  });

  group('uniqueNickname', () {
    test('returns the base name when it is free', () {
      expect(uniqueNickname('Bob', ['Alice']), 'Bob');
      expect(uniqueNickname('Bob', const []), 'Bob');
    });

    test('appends " 2" for an exact duplicate', () {
      expect(uniqueNickname('Bob', ['Bob']), 'Bob 2');
    });

    test('treats duplicates case-insensitively', () {
      expect(uniqueNickname('bob', ['Bob']), 'bob 2');
      expect(uniqueNickname('Bob', ['bob']), 'Bob 2');
    });

    test('skips taken suffix numbers', () {
      expect(uniqueNickname('Bob', ['Bob', 'Bob 2']), 'Bob 3');
      expect(uniqueNickname('Bob', ['Bob', 'Bob 2', 'Bob 3']), 'Bob 4');
    });

    test('skips a taken suffixed name originally chosen by a user', () {
      expect(uniqueNickname('Bob', ['Bob', 'bob 2']), 'Bob 3');
    });

    test('shortens the base so suffixed names stay within 16 characters', () {
      const base16 = '1234567890123456';
      final result = uniqueNickname(base16, [base16]);
      expect(result, '12345678901234 2');
      expect(result.runes.length, 16);

      const base15 = '123456789012345';
      final result15 = uniqueNickname(base15, [base15]);
      expect(result15, '12345678901234 2');
      expect(result15.runes.length, 16);
    });

    test('handles collisions with a shortened suffixed name', () {
      const base16 = 'ABCDEFGHIJKLMNOP';
      final result = uniqueNickname(base16, [base16, 'ABCDEFGHIJKLMN 2']);
      expect(result, 'ABCDEFGHIJKLMN 3');
      expect(result.runes.length, 16);
    });

    test('never returns more than 16 runes', () {
      final existing = <String>[];
      for (var i = 0; i < 20; i++) {
        final candidate = uniqueNickname('ABCDEFGHIJKLMNOP', existing);
        expect(candidate.runes.length, lessThanOrEqualTo(16));
        existing.add(candidate);
      }
      expect(existing.toSet(), hasLength(20));
    });
  });
}
