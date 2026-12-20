// ignore_for_file: implementation_imports
import 'dart:async';
import 'dart:typed_data';

import 'package:serverpod/serverpod.dart' show MessageScope, Serverpod;
import 'package:test/test.dart';
import 'package:togetherdraw_server/src/generated/protocol.dart';
import 'package:togetherdraw_server/src/rooms/room_rules.dart';
import 'package:togetherdraw_server/src/rooms/room_service.dart';
import 'package:togetherdraw_server/src/round/drawing_scorer.dart';

import '../support/test_support.dart';
import 'test_tools/serverpod_test_tools.dart';

class _FortyOneScorer implements DrawingScorer {
  const _FortyOneScorer();

  @override
  Future<ScoreResult> score(Uint8List png, String targetWord) async =>
      const ScoreResult(
        score0to100: 41,
        comment: 'Nice moon!',
        confidence: 0.9,
      );
}

void main() {
  withServerpod('Given the Mode 2 solo-canvas endpoints', (
    sessionBuilder,
    endpoints,
  ) {
    setUp(RoomService.instance.reset);
    tearDown(RoomService.instance.reset);

    test(
      'rejects PNG uploads above the cap and accepts the exact size cap',
      () async {
        final original = RoomService.instance;
        final clock = FakeClock();
        final service = buildService(
          clock: clock,
          wordRandom: ScriptedRandom([5]),
        );
        RoomService.instance = service;
        addTearDown(() {
          service.reset();
          RoomService.instance = original;
          original.reset();
        });

        final host = await endpoints.room.createRoom(
          sessionBuilder,
          'Host',
          GameMode.soloCanvasAi,
          60,
        );
        await endpoints.room.startGame(
          sessionBuilder,
          host.room.code,
          host.playerToken,
        );
        clock.advance(const Duration(seconds: 60));

        final oversized = Uint8List(maxSoloPngBytes + 1)
          ..setRange(0, 8, const [137, 80, 78, 71, 13, 10, 26, 10]);
        await expectLater(
          endpoints.room.submitSoloDrawing(
            sessionBuilder,
            host.room.code,
            host.playerToken,
            ByteData.sublistView(oversized),
          ),
          throwsRoomError(RoomErrorCode.invalidUpload),
        );

        final atLimit = Uint8List(maxSoloPngBytes)
          ..setRange(0, 8, const [137, 80, 78, 71, 13, 10, 26, 10]);
        await endpoints.room.submitSoloDrawing(
          sessionBuilder,
          host.room.code,
          host.playerToken,
          ByteData.sublistView(atLimit),
        );
        await expectLater(
          endpoints.room.submitSoloDrawing(
            sessionBuilder,
            host.room.code,
            host.playerToken,
            ByteData.sublistView(atLimit),
          ),
          throwsRoomError(RoomErrorCode.alreadyUploaded),
        );
      },
    );

    test(
      'watchers see GameEnded, SoloScoringStarted and the sorted SoloGalleryReady after uploads; uploads are validated and one per player',
      () async {
        final original = RoomService.instance;
        final clock = FakeClock();
        final service = buildService(
          clock: clock,
          wordRandom: ScriptedRandom([5]),
          drawingScorer: const _FortyOneScorer(),
          eventPublisher: (code, event) =>
              Serverpod.instance.server.messageCentral.postMessage(
                roomChannel(code),
                event,
                scope: MessageScope.local,
              ),
        );
        RoomService.instance = service;
        addTearDown(() {
          service.reset();
          RoomService.instance = original;
          original.reset();
        });

        final host = await endpoints.room.createRoom(
          sessionBuilder,
          'Host',
          GameMode.soloCanvasAi,
          60,
        );
        final guest = await endpoints.room.joinRoom(
          sessionBuilder,
          host.room.code,
          'Guest',
        );
        final code = host.room.code;
        final hostWatcher = _Watcher(
          endpoints.room.watchRoom(sessionBuilder, code, host.playerToken),
        );
        final guestWatcher = _Watcher(
          endpoints.room.watchRoom(sessionBuilder, code, guest.playerToken),
        );
        addTearDown(hostWatcher.cancel);
        addTearDown(guestWatcher.cancel);
        await hostWatcher.waitForCount(1);
        await guestWatcher.waitForCount(1);

        await endpoints.room.startGame(sessionBuilder, code, host.playerToken);
        await hostWatcher.waitForCount(2);
        await guestWatcher.waitForCount(2);
        final started = guestWatcher.events[1] as GameStarted;
        expect(started.word, 'moon');
        expect(started.word, (hostWatcher.events[1] as GameStarted).word);

        // Reach the deadline; the upload request settles the clock and opens
        // the 5 s window before validating the PNG.
        clock.advance(const Duration(seconds: 60));
        final png = ByteData.sublistView(
          Uint8List.fromList(sampleDrawingPng(seed: 9)),
        );
        await endpoints.room.submitSoloDrawing(
          sessionBuilder,
          code,
          host.playerToken,
          png,
        );
        await hostWatcher.waitForCount(3);
        await guestWatcher.waitForCount(3);
        final ended = guestWatcher.events[2] as GameEnded;
        expect(ended.uploadWindowEndsAtMs, isNotNull);
        expect(
          ended.uploadWindowEndsAtMs! - ended.serverTimeMs,
          soloUploadWindow.inMilliseconds,
        );

        await expectLater(
          endpoints.room.submitSoloDrawing(
            sessionBuilder,
            code,
            host.playerToken,
            png,
          ),
          throwsRoomError(RoomErrorCode.alreadyUploaded),
        );
        await expectLater(
          endpoints.room.submitSoloDrawing(
            sessionBuilder,
            code,
            guest.playerToken,
            ByteData.sublistView(Uint8List.fromList([1, 2, 3])),
          ),
          throwsRoomError(RoomErrorCode.invalidUpload),
        );

        // The guest never uploads. After 5 s the window closes and scoring runs.
        clock.advance(soloUploadWindow);
        await expectLater(
          endpoints.room.submitSoloDrawing(
            sessionBuilder,
            code,
            guest.playerToken,
            png,
          ),
          throwsRoomError(RoomErrorCode.uploadClosed),
        );
        await hostWatcher.waitForCount(5);
        await guestWatcher.waitForCount(5);
        expect(hostWatcher.events[3], isA<SoloScoringStarted>());
        expect(guestWatcher.events[3], isA<SoloScoringStarted>());
        final gallery = hostWatcher.events[4] as SoloGalleryReady;
        final guestGallery = guestWatcher.events[4] as SoloGalleryReady;
        expect(gallery.entries.map((e) => e.playerId), [
          guest.playerId,
          host.playerId,
        ]);
        expect(gallery.entries.map((e) => e.score), [0, 41]);
        expect(gallery.entries.map((e) => e.noSubmission), [true, false]);
        expect(gallery.entries[0].imagePng, isNull);
        expect(gallery.entries[1].imagePng, isNotNull);
        expect(guestGallery.entries.map((e) => e.score), [0, 41]);
        expect(hostWatcher.errors, isEmpty);
        expect(guestWatcher.errors, isEmpty);

        // A reconnecting player gets the scored gallery in the snapshot.
        final rejoined = await endpoints.room.joinRoom(
          sessionBuilder,
          code,
          'Guest',
          playerToken: guest.playerToken,
        );
        final lateWatcher = _Watcher(
          endpoints.room.watchRoom(sessionBuilder, code, rejoined.playerToken),
        );
        addTearDown(lateWatcher.cancel);
        await lateWatcher.waitForCount(1);
        final snapshot = lateWatcher.events.single as RoomSnapshot;
        expect(snapshot.word, 'moon');
        expect(snapshot.gallery.map((e) => e.score), [0, 41]);
        expect(snapshot.room.uploadWindowEndsAtServerTimeMs, isNull);

        await endpoints.room.endRoom(sessionBuilder, code, host.playerToken);
        await hostWatcher.waitForDone();
        await guestWatcher.waitForDone();
        await lateWatcher.waitForDone();
      },
    );
  });
}

class _Watcher {
  _Watcher(Stream<RoomEvent> stream) {
    _subscription = stream.listen(
      events.add,
      onError: (Object error, StackTrace stackTrace) {
        errors.add(error);
        if (!_done.isCompleted) _done.complete();
      },
      onDone: () {
        if (!_done.isCompleted) _done.complete();
      },
    );
  }

  final List<RoomEvent> events = [];
  final List<Object> errors = [];
  late final StreamSubscription<RoomEvent> _subscription;
  final Completer<void> _done = Completer<void>();

  Future<void> waitForCount(
    int count, {
    Duration timeout = const Duration(seconds: 2),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (events.length < count) {
      if (DateTime.now().isAfter(deadline)) {
        fail('Timed out waiting for $count events (have ${events.length}).');
      }
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  Future<void> waitForDone({
    Duration timeout = const Duration(seconds: 2),
  }) async {
    await _done.future.timeout(timeout);
  }

  Future<void> cancel() async {
    await _subscription.cancel();
  }
}
