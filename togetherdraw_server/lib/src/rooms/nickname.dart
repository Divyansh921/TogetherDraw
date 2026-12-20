import '../generated/protocol.dart';
import 'room_rules.dart';

/// Removes control characters (C0, DEL, C1), trims whitespace and validates
/// that the result is 1..[maxNicknameLength] Unicode code points.
///
/// Throws [RoomException] with [RoomErrorCode.invalidNickname] when invalid.
String normalizeNickname(String raw) {
  final buffer = StringBuffer();
  for (final rune in raw.runes) {
    final isC0 = rune <= 0x1F;
    final isDelOrC1 = rune >= 0x7F && rune <= 0x9F;
    if (!isC0 && !isDelOrC1) {
      buffer.writeCharCode(rune);
    }
  }

  final cleaned = buffer.toString().trim();
  final length = cleaned.runes.length;

  if (length == 0) {
    throw RoomException(
      error: RoomErrorCode.invalidNickname,
      message: 'Nickname must not be empty.',
    );
  }
  if (length > maxNicknameLength) {
    throw RoomException(
      error: RoomErrorCode.invalidNickname,
      message: 'Nickname must be at most $maxNicknameLength characters.',
    );
  }
  return cleaned;
}

/// Returns [base] if no existing nickname matches it (case-insensitively).
/// Otherwise appends ` 2`, ` 3`, ... keeping the result within
/// [maxNicknameLength] by shortening the base when needed.
String uniqueNickname(String base, Iterable<String> existingNicknames) {
  final taken = {
    for (final nickname in existingNicknames) nickname.toLowerCase(),
  };
  if (!taken.contains(base.toLowerCase())) {
    return base;
  }

  var suffixNumber = 2;
  while (true) {
    final suffix = ' $suffixNumber';
    final maxPrefixRunes = maxNicknameLength - suffix.runes.length;
    final prefix = String.fromCharCodes(base.runes.take(maxPrefixRunes));
    final candidate = '$prefix$suffix';
    if (!taken.contains(candidate.toLowerCase())) {
      return candidate;
    }
    suffixNumber++;
  }
}
