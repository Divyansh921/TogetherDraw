import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:togetherdraw/realtime/room_realtime_client.dart';
import 'package:togetherdraw_client/togetherdraw_client.dart';

import 'support/mode2_test_support.dart';

Future<void> _flush() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<RoomRealtimeClient> _connected(Mode2FakeServer server, {bool host = true}) async {
  final client = mode2Client(server, host: host);
  addTearDown(client.close);
  client.start();
  await _flush();
  expect(client.status, RoomConnectionStatus.connected);
  return client;
}

SoloGalleryEntry _entry(
  UuidValue playerId,
  String nickname,
  int score, {
  bool noSubmission = false,
}) => SoloGalleryEntry(
  playerId: playerId,
  nickname: nickname,
  score: score,
  imagePng: noSubmission ? null : testPngByteData(),
  noSubmission: noSubmission,
);

void main() {
  test(
    'tracks the upload window, scoring phase and gallery from server events',
    () async {
      final server = Mode2FakeServer();
      final client = await _connected(server);

      expect(client.isSoloMode, isTrue);
      expect(client.isUploadWindowOpen, isFalse);
      expect(client.isSoloScoring, isFalse);
      expect(client.hasGallery, isFalse);
      expect(client.uploadWindowEndsAtServerTimeMs, isNull);

      await client.startGame();
      await _flush();
      expect(client.isPlaying, isTrue);
      expect(client.word, 'moon');
      expect(client.remainingMs, 60000);

      server.emitTimerSync(12000);
      await _flush();
      expect(client.remainingMs, 12000);

      server.endGame();
      await _flush();
      expect(client.isPlaying, isFalse);
      expect(client.isUploadWindowOpen, isTrue);
      expect(client.isSoloScoring, isFalse);
      expect(client.uploadWindowEndsAtServerTimeMs, server.uploadWindowEndsAtMs);
      expect(client.remainingMs, 5000);

      await client.submitSoloDrawing(testPngByteData());
      expect(server.uploadCounts[hostToken], 1);
      expect(server.uploads.single.token, hostToken);
      expect(server.uploads.single.imagePng.lengthInBytes, testPngBytes.length);

      server.emitScoringStarted();
      await _flush();
      expect(client.isUploadWindowOpen, isFalse);
      expect(client.isSoloScoring, isTrue);
      expect(client.hasGallery, isFalse);
      expect(client.remainingMs, 0);

      final entries = [
        _entry(guestId, 'Guest', 0, noSubmission: true),
        _entry(hostId, 'Host', 74),
      ];
      server.emitGallery(entries);
      await _flush();
      expect(client.hasGallery, isTrue);
      expect(client.isSoloScoring, isFalse);
      expect(client.isUploadWindowOpen, isFalse);
      expect(client.gallery.map((e) => e.nickname), ['Guest', 'Host']);
      expect(client.gallery.map((e) => e.score), [0, 74]);
      expect(client.gallery.first.noSubmission, isTrue);
      expect(client.gallery.last.imagePng, isNotNull);
      expect(client.uploadWindowEndsAtServerTimeMs, isNull);
    },
  );

  test(
    'a snapshot taken during the upload window lets a reconnecting player resume uploading',
    () async {
      final server = Mode2FakeServer();
      server.word = 'moon';
      server.serverNowMs += 61000;
      server.uploadWindowEndsAtMs = server.serverNowMs + 5000;
      server.room = server.room.copyWith(
        phase: RoomPhase.finished,
        uploadWindowEndsAtServerTimeMs: server.uploadWindowEndsAtMs,
      );

      final client = await _connected(server, host: false);
      expect(client.isUploadWindowOpen, isTrue);
      expect(client.isSoloScoring, isFalse);
      expect(client.remainingMs, 5000);
      expect(client.word, 'moon');
    },
  );

  test('a snapshot taken after scoring exposes the gallery without an upload window', () async {
    final server = Mode2FakeServer();
    server.word = 'moon';
    server.gallery = [
      _entry(guestId, 'Guest', 12),
      _entry(hostId, 'Host', 55),
    ];
    server.room = server.room.copyWith(phase: RoomPhase.finished);

    final client = await _connected(server, host: false);
    expect(client.hasGallery, isTrue);
    expect(client.isUploadWindowOpen, isFalse);
    expect(client.isSoloScoring, isFalse);
    expect(client.remainingMs, 0);
    expect(client.gallery.map((e) => e.score), [12, 55]);
  });

  test('a new GameStarted clears the previous gallery and upload state', () async {
    final server = Mode2FakeServer();
    final client = await _connected(server);
    await client.startGame();
    await _flush();
    server.endGame();
    server.emitGallery([_entry(hostId, 'Host', 90)]);
    await _flush();
    expect(client.hasGallery, isTrue);

    server.startGame(word: 'apple');
    await _flush();
    expect(client.hasGallery, isFalse);
    expect(client.isUploadWindowOpen, isFalse);
    expect(client.isSoloScoring, isFalse);
    expect(client.gallery, isEmpty);
    expect(client.word, 'apple');
    expect(client.isPlaying, isTrue);
  });

  test('upload errors are propagated to the caller without corrupting state', () async {
    final server = Mode2FakeServer();
    final client = await _connected(server);
    await client.startGame();
    await _flush();
    server.endGame();
    await _flush();

    server.errorToThrow = RoomException(
      error: RoomErrorCode.uploadClosed,
      message: 'The upload window is closed.',
    );
    await expectLater(
      client.submitSoloDrawing(ByteData.sublistView(Uint8List(0))),
      throwsA(isA<RoomException>()),
    );
    expect(client.status, RoomConnectionStatus.connected);
    expect(client.isUploadWindowOpen, isTrue);
  });
}
