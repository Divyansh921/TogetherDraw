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

/// Machine-readable reason a room request was rejected.
/// `invalidStroke` covers a malformed, oversized or out-of-sequence stroke
/// batch. `nothingToUndo` means this player has no stroke left to undo.
/// `roundClosed` means the grace period is over and the canvas is frozen.
/// `invalidUpload` covers a PNG that fails the magic-byte or size check.
/// `alreadyUploaded` means this player already uploaded this round.
/// `uploadClosed` means the upload window is not open.
/// `invalidCycles` means pick-and-guess cycles are outside 1..3.
/// `notEnoughPlayers` means pick-and-guess needs at least two players.
/// `notDrawer` means only the current drawer may perform this action.
/// `choiceClosed` means the 15 s word choice window is no longer open.
/// `invalidWordChoice` means the word was not one of the three offered.
/// `invalidGuess` means the guess was empty or longer than 200 characters.
/// `cannotGuess` means the drawer or an already-correct player tried to guess.
enum RoomErrorCode implements _isc.SerializableModel {
  invalidNickname,
  invalidDuration,
  invalidRoomCode,
  roomNotFound,
  roomFull,
  gameAlreadyStarted,
  invalidToken,
  notHost,
  playerNotFound,
  cannotKickHost,
  invalidRoomState,
  rateLimited,
  invalidStroke,
  nothingToUndo,
  roundClosed,
  invalidUpload,
  alreadyUploaded,
  uploadClosed,
  invalidCycles,
  notEnoughPlayers,
  notDrawer,
  choiceClosed,
  invalidWordChoice,
  invalidGuess,
  cannotGuess;

  static RoomErrorCode fromJson(String name) {
    switch (name) {
      case 'invalidNickname':
        return RoomErrorCode.invalidNickname;
      case 'invalidDuration':
        return RoomErrorCode.invalidDuration;
      case 'invalidRoomCode':
        return RoomErrorCode.invalidRoomCode;
      case 'roomNotFound':
        return RoomErrorCode.roomNotFound;
      case 'roomFull':
        return RoomErrorCode.roomFull;
      case 'gameAlreadyStarted':
        return RoomErrorCode.gameAlreadyStarted;
      case 'invalidToken':
        return RoomErrorCode.invalidToken;
      case 'notHost':
        return RoomErrorCode.notHost;
      case 'playerNotFound':
        return RoomErrorCode.playerNotFound;
      case 'cannotKickHost':
        return RoomErrorCode.cannotKickHost;
      case 'invalidRoomState':
        return RoomErrorCode.invalidRoomState;
      case 'rateLimited':
        return RoomErrorCode.rateLimited;
      case 'invalidStroke':
        return RoomErrorCode.invalidStroke;
      case 'nothingToUndo':
        return RoomErrorCode.nothingToUndo;
      case 'roundClosed':
        return RoomErrorCode.roundClosed;
      case 'invalidUpload':
        return RoomErrorCode.invalidUpload;
      case 'alreadyUploaded':
        return RoomErrorCode.alreadyUploaded;
      case 'uploadClosed':
        return RoomErrorCode.uploadClosed;
      case 'invalidCycles':
        return RoomErrorCode.invalidCycles;
      case 'notEnoughPlayers':
        return RoomErrorCode.notEnoughPlayers;
      case 'notDrawer':
        return RoomErrorCode.notDrawer;
      case 'choiceClosed':
        return RoomErrorCode.choiceClosed;
      case 'invalidWordChoice':
        return RoomErrorCode.invalidWordChoice;
      case 'invalidGuess':
        return RoomErrorCode.invalidGuess;
      case 'cannotGuess':
        return RoomErrorCode.cannotGuess;
      default:
        throw ArgumentError(
          'Value "$name" cannot be converted to "RoomErrorCode"',
        );
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
