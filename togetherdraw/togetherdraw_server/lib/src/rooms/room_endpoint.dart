import 'dart:typed_data';

import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import 'client_ip.dart';
import 'room_service.dart';

/// Anonymous identity and room management.
///
/// Host-only actions take the caller's `playerToken` and the host check is
/// always performed on the server; no endpoint accepts a client-sent host
/// flag.
class RoomEndpoint extends Endpoint {
  Future<RoomSession> createRoom(
    Session session,
    String nickname,
    GameMode mode,
    int durationSeconds,
  ) async {
    return RoomService.instance.createRoom(
      nickname: nickname,
      mode: mode,
      durationSeconds: durationSeconds,
    );
  }

  /// Joins [code] as [nickname]. Pass [playerToken] to rejoin an existing
  /// player (the only way back in once the game has started).
  Future<RoomSession> joinRoom(
    Session session,
    String code,
    String nickname, {
    String? playerToken,
  }) async {
    return RoomService.instance.joinRoom(
      code: code,
      nickname: nickname,
      clientIp: clientIpFromSession(session),
      playerToken: playerToken,
    );
  }

  /// First event is always a full [RoomSnapshot] ([seq] = current room
  /// sequence), followed by incremental events with strictly increasing [seq].
  /// Reconnecting simply calls this method again to get a fresh snapshot.
  Stream<RoomEvent> watchRoom(
    Session session,
    String code,
    String playerToken,
  ) {
    return RoomService.instance.watchRoom(
      session,
      code: code,
      token: playerToken,
    );
  }

  Future<Room> startGame(
    Session session,
    String code,
    String playerToken,
  ) async {
    return RoomService.instance.startGame(code: code, token: playerToken);
  }

  Future<Room> changeMode(
    Session session,
    String code,
    String playerToken,
    GameMode mode,
  ) async {
    return RoomService.instance.changeMode(
      code: code,
      token: playerToken,
      mode: mode,
    );
  }

  Future<Room> kickPlayer(
    Session session,
    String code,
    String playerToken,
    UuidValue targetPlayerId,
  ) async {
    return RoomService.instance.kickPlayer(
      code: code,
      token: playerToken,
      targetPlayerId: targetPlayerId,
    );
  }

  Future<void> endRoom(
    Session session,
    String code,
    String playerToken,
  ) async {
    RoomService.instance.endRoom(code: code, token: playerToken);
  }

  /// Submits one batch of raw stroke points for the shared canvas. The server
  /// validates the batch, assigns the stroke its order and broadcasts it to
  /// every watcher. Batches arriving after the round deadline are accepted
  /// only during the 500 ms grace period, then rejected with `roundClosed`.
  Future<void> submitStrokeBatch(
    Session session,
    String code,
    String playerToken,
    StrokeBatchInput batch,
  ) async {
    RoomService.instance.submitStrokeBatch(
      code: code,
      token: playerToken,
      batch: batch,
    );
  }

  /// Undoes the caller's own last stroke and returns its server stroke id.
  /// Other players' strokes are never affected.
  Future<String> undoStroke(
    Session session,
    String code,
    String playerToken,
  ) async {
    return RoomService.instance.undoStroke(code: code, token: playerToken);
  }

  /// Clears the shared canvas. Host only; the host check uses the token.
  Future<void> clearCanvas(
    Session session,
    String code,
    String playerToken,
  ) async {
    RoomService.instance.clearCanvas(code: code, token: playerToken);
  }

  /// Uploads this player's final PNG for a Mode 2 solo-canvas round. Accepted
  /// only during the 5 s window after the deadline; the server checks the PNG
  /// magic bytes and 256 KiB size limit and allows one upload per player.
  Future<void> submitSoloDrawing(
    Session session,
    String code,
    String playerToken,
    ByteData imagePng,
  ) async {
    RoomService.instance.submitSoloDrawing(
      code: code,
      token: playerToken,
      imagePng: imagePng,
    );
  }

  /// Host-only lobby setting for pick-and-guess: number of complete drawing
  /// cycles (1 to 3). Each cycle every player draws once.
  Future<Room> setPickAndGuessCycles(
    Session session,
    String code,
    String playerToken,
    int cycles,
  ) async {
    return RoomService.instance.setPickAndGuessCycles(
      code: code,
      token: playerToken,
      cycles: cycles,
    );
  }

  /// The current pick-and-guess drawer chooses one of the three privately
  /// offered words during the 15 s choice window.
  Future<void> choosePickWord(
    Session session,
    String code,
    String playerToken,
    String word,
  ) async {
    RoomService.instance.choosePickWord(
      code: code,
      token: playerToken,
      word: word,
    );
  }

  /// Returns the three offered words only to the current pick-and-guess
  /// drawer during the choice window.
  Future<List<String>> getWordChoices(
    Session session,
    String code,
    String playerToken,
  ) async {
    return RoomService.instance.getWordChoices(
      code: code,
      token: playerToken,
    );
  }

  /// Returns the chosen word only to the current pick-and-guess drawer.
  Future<String> getDrawerWord(
    Session session,
    String code,
    String playerToken,
  ) async {
    return RoomService.instance.getDrawerWord(code: code, token: playerToken);
  }

  /// Submits a guess. Only wrong guesses are broadcast (masked and capped);
  /// a correct guess is announced without the guess text or secret word.
  Future<bool> submitGuess(
    Session session,
    String code,
    String playerToken,
    String guess,
  ) async {
    return RoomService.instance.submitGuess(
      code: code,
      token: playerToken,
      guess: guess,
    );
  }

  /// Leaves the room. If the host leaves, host status migrates to the oldest
  /// remaining player; if nobody is left, the room ends.
  Future<void> leaveRoom(
    Session session,
    String code,
    String playerToken,
  ) async {
    RoomService.instance.leaveRoom(code: code, token: playerToken);
  }
}
