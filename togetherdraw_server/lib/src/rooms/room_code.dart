import 'dart:math';

const int roomCodeLength = 6;

final RegExp _roomCodePattern = RegExp(r'^[0-9]{6}$');

/// Generates a cryptographically random 6-digit room code when [random] is a
/// [Random.secure] instance. Leading zeros are preserved.
String generateRoomCode(Random random) {
  final value = random.nextInt(1000000);
  return value.toString().padLeft(roomCodeLength, '0');
}

/// Room codes are always exactly six ASCII digits.
bool isValidRoomCode(String code) => _roomCodePattern.hasMatch(code);
