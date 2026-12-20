import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:togetherdraw_server/src/generated/protocol.dart';
import 'package:togetherdraw_server/src/rooms/room_rules.dart';
import 'package:togetherdraw_server/src/rooms/room_service.dart';
import 'package:togetherdraw_server/src/round/drawing_scorer.dart';
import 'package:togetherdraw_server/src/round/png_validation.dart';
import 'package:togetherdraw_server/src/round/word_list.dart';

import '../support/test_support.dart';

const _guestIp = '10.0.0.2';
const _thirdIp = '10.0.0.3';

final Uint8List _validPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

Uint8List _pngOfLength(int length, {int fill = 7}) {
  final bytes = Uint8List(length);
  bytes.setRange(0, pngSignature.length, pngSignature);
  for (var i = pngSignature.length; i < length; i++) {
    bytes[i] = fill;
  }
  return bytes;
}

ByteData _byteData(Uint8List bytes) => ByteData.sublistView(bytes);

class _ScriptedDrawingScorer implements DrawingScorer {
  _ScriptedDrawingScorer({List<int> scores = const [41]})
    : _scores = List<int>.of(scores);

  final List<int> _scores;
  int failTimes = 0;
  final List<({String targetWord, Uint8List png})> calls = [];
  int _index = 0;

  @override
  Future<ScoreResult> score(Uint8List png, String targetWord) async {
    calls.add((targetWord: targetWord, png: Uint8List.fromList(png)));
    if (failTimes > 0) {
      failTimes--;
      throw StateError('scorer down');
    }
    final value = _scores.isEmpty ? 41 : _scores[_index++ % _scores.length];
    return ScoreResult(
      score0to100: value,
      comment: 'Scored $value for "$targetWord"',
      confidence: 0.9,
    );
  }
}

class _Harness {
  _Harness({
    DrawingScorer? scorer,
    Duration timerSyncInterval = const Duration(seconds: 1),
    bool enableTimers = false,
    List<int> wordScript = const [5],
  }) : clock = FakeClock(),
       events = RecordingPublisher() {
    service = buildService(
      clock: clock,
      wordRandom: ScriptedRandom(wordScript),
      eventPublisher: events.call,
      drawingScorer: scorer ?? _ScriptedDrawingScorer(),
      timerSyncInterval: timerSyncInterval,
      enableTimers: enableTimers,
    );
    addTearDown(service.reset);
  }

  final FakeClock clock;
  final RecordingPublisher events;
  late final RoomService service;

  RoomSession createHost({int durationSeconds = 60, GameMode? mode}) =>
      service.createRoom(
        nickname: 'Host',
        mode: mode ?? GameMode.soloCanvasAi,
        durationSeconds: durationSeconds,
      );

  RoomSession join(String code, String nickname, String ip) =>
      service.joinRoom(code: code, nickname: nickname, clientIp: ip);

  Room start(RoomSession host) =>
      service.startGame(code: host.room.code, token: host.playerToken);

  RoomSnapshot snapshot(RoomSession session) => service
      .beginWatch(code: session.room.code, token: session.playerToken)
      .snapshot;

  void upload(RoomSession player, Uint8List bytes) {
    service.submitSoloDrawing(
      code: player.room.code,
      token: player.playerToken,
      imagePng: _byteData(bytes),
    );
  }

  void reachDeadline(RoomSession any) {
    clock.advance(const Duration(seconds: 60));
    snapshot(any);
  }

  void closeUploadWindow(RoomSession any) {
    clock.advance(soloUploadWindow);
    snapshot(any);
  }
}

Future<void> _flushAsync() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  group('Mode 2 solo canvas round', () {
    test(
      'starts with one shared word for everyone and keeps strokes private',
      () {
        final h = _Harness();
        final host = h.createHost();
        final guest = h.join(host.room.code, 'Guest', _guestIp);

        h.start(host);

        final started = h.events.events.whereType<GameStarted>().single;
        expect(started.word, roundWords[5]);
        expect(
          started.endsAtServerTimeMs,
          h.clock.now().millisecondsSinceEpoch + 60000,
        );

        final hostSnap = h.snapshot(host);
        final guestSnap = h.snapshot(guest);
        expect(hostSnap.word, 'moon');
        expect(guestSnap.word, 'moon');
        expect(hostSnap.room.phase, RoomPhase.playing);
        expect(hostSnap.room.uploadWindowEndsAtServerTimeMs, isNull);
        expect(hostSnap.strokes, isEmpty);
        expect(hostSnap.gallery, isEmpty);

        final batch = StrokeBatchInput(
          strokeId: 's1',
          tool: StrokeTool.pen,
          width: 0.016,
          points: [StrokePoint(x: 0.2, y: 0.2)],
          isFirst: true,
          isFinal: true,
        );
        expect(
          () => h.service.submitStrokeBatch(
            code: host.room.code,
            token: host.playerToken,
            batch: batch,
          ),
          throwsRoomError(RoomErrorCode.invalidRoomState),
        );
        expect(
          () => h.service.undoStroke(
            code: host.room.code,
            token: host.playerToken,
          ),
          throwsRoomError(RoomErrorCode.invalidRoomState),
        );
        expect(
          () => h.service.clearCanvas(
            code: host.room.code,
            token: host.playerToken,
          ),
          throwsRoomError(RoomErrorCode.invalidRoomState),
        );
        expect(h.events.events.whereType<StrokeBatchApplied>(), isEmpty);
      },
    );

    test(
      'rejects uploads before the deadline and opens a 5 second window at GameEnded',
      () {
        final h = _Harness();
        final host = h.createHost();
        final guest = h.join(host.room.code, 'Guest', _guestIp);
        h.start(host);

        expect(
          () => h.upload(host, _validPng),
          throwsRoomError(RoomErrorCode.uploadClosed),
        );

        final startMs = h.clock.now().millisecondsSinceEpoch;
        h.clock.advance(const Duration(seconds: 60));
        final snap = h.snapshot(host);

        final ended = h.events.events.whereType<GameEnded>().single;
        expect(ended.serverTimeMs, startMs + 60000);
        expect(ended.uploadWindowEndsAtMs, startMs + 65000);
        expect(snap.room.phase, RoomPhase.finished);
        expect(snap.room.endsAtServerTimeMs, isNull);
        expect(
          snap.room.uploadWindowEndsAtServerTimeMs,
          startMs + 65000,
        );
        expect(snap.word, 'moon');
        expect(snap.gallery, isEmpty);
        expect(
          h.snapshot(guest).room.uploadWindowEndsAtServerTimeMs,
          startMs + 65000,
        );
      },
    );

    test(
      'validates PNG magic bytes, the size limit and one upload per player',
      () {
        final h = _Harness();
        final host = h.createHost();
        final guest = h.join(host.room.code, 'Guest', _guestIp);
        h.start(host);
        h.reachDeadline(host);

        expect(
          () => h.upload(host, Uint8List(0)),
          throwsRoomError(RoomErrorCode.invalidUpload),
        );
        expect(
          () => h.upload(host, Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8, 9])),
          throwsRoomError(RoomErrorCode.invalidUpload),
        );
        expect(
          () => h.upload(host, Uint8List.fromList(pngSignature.sublist(0, 7))),
          throwsRoomError(RoomErrorCode.invalidUpload),
        );
        expect(
          () => h.upload(host, _pngOfLength(maxSoloPngBytes + 1)),
          throwsRoomError(RoomErrorCode.invalidUpload),
        );
        expect(
          () => h.upload(host, _pngOfLength(maxSoloPngBytes)),
          returnsNormally,
        );
        expect(
          () => h.upload(host, _validPng),
          throwsRoomError(RoomErrorCode.alreadyUploaded),
        );

        expect(() => h.upload(guest, _validPng), returnsNormally);
        expect(h.events.events.whereType<SoloGalleryReady>(), isEmpty);
      },
    );

    test(
      'rejects uploads once the 5 second window closes',
      () {
        final h = _Harness();
        final host = h.createHost();
        h.start(host);
        h.reachDeadline(host);
        h.clock.advance(const Duration(milliseconds: 4999));
        expect(() => h.upload(host, _validPng), returnsNormally);

        final h2 = _Harness();
        final host2 = h2.createHost();
        h2.start(host2);
        h2.reachDeadline(host2);
        h2.clock.advance(const Duration(milliseconds: 5000));
        expect(
          () => h2.upload(host2, _validPng),
          throwsRoomError(RoomErrorCode.uploadClosed),
        );
        expect(
          h2.events.events.whereType<SoloScoringStarted>(),
          hasLength(1),
        );
      },
    );

    test(
      'scores uploads on the server, marks missing uploads as no submission with score 0, and sorts the gallery lowest to highest',
      () async {
        final scorer = _ScriptedDrawingScorer(scores: [3, 2]);
        final h = _Harness(scorer: scorer);
        final host = h.createHost();
        final guest = h.join(host.room.code, 'Guest', _guestIp);
        final third = h.join(host.room.code, 'Third', _thirdIp);
        h.start(host);
        h.reachDeadline(host);

        final hostPng = sampleDrawingPng(seed: 1);
        final guestPng = sampleDrawingPng(seed: 2);
        h.upload(host, hostPng);
        h.upload(guest, guestPng);
        // Third uploads nothing.

        h.clock.advance(soloUploadWindow);
        final scoringStartSnap = h.snapshot(host);
        expect(scoringStartSnap.room.uploadWindowEndsAtServerTimeMs, isNull);
        expect(scoringStartSnap.gallery, isEmpty);
        await _flushAsync();

        final ready = h.events.events.whereType<SoloGalleryReady>().single;
        expect(
          h.events.events.whereType<SoloScoringStarted>(),
          hasLength(1),
        );
        expect(
          h.events.events.whereType<SoloScoringStarted>().single.seq,
          ready.seq - 1,
        );
        expect(ready.entries.map((e) => e.playerId), [
          third.playerId,
          guest.playerId,
          host.playerId,
        ]);
        expect(ready.entries.map((e) => e.score), [0, 2, 3]);
        expect(ready.entries.map((e) => e.noSubmission), [true, false, false]);
        expect(ready.entries.map((e) => e.nickname), [
          'Third',
          'Guest',
          'Host',
        ]);
        expect(ready.entries[0].imagePng, isNull);
        expect(ready.entries[1].imagePng, isNotNull);
        expect(
          ready.entries[1].imagePng!.buffer.asUint8List(
            ready.entries[1].imagePng!.offsetInBytes,
            ready.entries[1].imagePng!.lengthInBytes,
          ),
          guestPng,
        );
        expect(
          ready.entries[2].imagePng!.buffer.asUint8List(
            ready.entries[2].imagePng!.offsetInBytes,
            ready.entries[2].imagePng!.lengthInBytes,
          ),
          hostPng,
        );
        expect(scorer.calls.map((c) => c.targetWord), ['moon', 'moon']);
        expect(scorer.calls.map((c) => c.png), [hostPng, guestPng]);

        // Another settle must not score or emit again.
        final afterSnap = h.snapshot(host);
        await _flushAsync();
        expect(h.events.events.whereType<SoloGalleryReady>(), hasLength(1));
        expect(afterSnap.gallery.map((e) => e.score), [0, 2, 3]);
        expect(afterSnap.gallery.first.noSubmission, isTrue);
        expect(afterSnap.room.uploadWindowEndsAtServerTimeMs, isNull);
        expect(
          () => h.upload(third, _validPng),
          throwsRoomError(RoomErrorCode.uploadClosed),
        );
      },
    );

    test(
      'clamps scores, gates blank drawings at zero in code and falls back to a neutral score after retrying a failing scorer',
      () async {
        final h = _Harness(scorer: _ScriptedDrawingScorer(scores: [150]));
        final host = h.createHost();
        h.start(host);
        h.reachDeadline(host);
        h.upload(host, sampleDrawingPng(seed: 3));
        h.closeUploadWindow(host);
        await _flushAsync();
        expect(
          h.events.events
              .whereType<SoloGalleryReady>()
              .single
              .entries
              .single
              .score,
          100,
        );

        final h2 = _Harness(scorer: _ScriptedDrawingScorer(scores: [-7]));
        final host2 = h2.createHost();
        final guest2 = h2.join(host2.room.code, 'Guest', _guestIp);
        h2.start(host2);
        h2.reachDeadline(host2);
        h2.upload(host2, sampleDrawingPng(seed: 4));
        h2.upload(guest2, sampleDrawingPng(seed: 5));
        h2.closeUploadWindow(host2);
        await _flushAsync();
        expect(
          h2.events.events.whereType<SoloGalleryReady>().single.entries.map(
            (e) => e.score,
          ),
          [0, 0],
        );

        final failingScorer = _ScriptedDrawingScorer()..failTimes = 99;
        final h3 = _Harness(scorer: failingScorer);
        final host3 = h3.createHost();
        h3.start(host3);
        h3.reachDeadline(host3);
        h3.upload(host3, sampleDrawingPng(seed: 6));
        h3.closeUploadWindow(host3);
        await _flushAsync();
        final ready3 = h3.events.events.whereType<SoloGalleryReady>().single;
        expect(ready3.entries.single.score, 50);
        expect(ready3.entries.single.noSubmission, isFalse);
        // The guard tried once and retried once before the neutral fallback.
        expect(failingScorer.calls, hasLength(2));

        // A blank uploaded PNG is gated to 0 in code before the scorer runs.
        final blankScorer = _ScriptedDrawingScorer(scores: [95]);
        final h4 = _Harness(scorer: blankScorer);
        final host4 = h4.createHost();
        h4.start(host4);
        h4.reachDeadline(host4);
        h4.upload(host4, blankDrawingPng());
        h4.closeUploadWindow(host4);
        await _flushAsync();
        final ready4 = h4.events.events.whereType<SoloGalleryReady>().single;
        expect(ready4.entries.single.score, 0);
        expect(ready4.entries.single.noSubmission, isFalse);
        expect(blankScorer.calls, isEmpty);
      },
    );

    test('rejects uploads in shared-canvas rooms and unknown tokens', () {
      final h = _Harness();
      final shared = h.createHost(mode: GameMode.sharedCanvas);
      expect(
        () => h.upload(shared, _validPng),
        throwsRoomError(RoomErrorCode.invalidRoomState),
      );

      final host = h.createHost();
      h.start(host);
      h.reachDeadline(host);
      expect(
        () => h.service.submitSoloDrawing(
          code: host.room.code,
          token: 'forged',
          imagePng: _byteData(_validPng),
        ),
        throwsRoomError(RoomErrorCode.invalidToken),
      );
    });
  });

  group('PNG magic validation', () {
    test('accepts the PNG signature and rejects everything else', () {
      expect(hasPngSignature(_validPng), isTrue);
      expect(hasPngSignature(Uint8List.fromList(pngSignature)), isTrue);
      expect(hasPngSignature(Uint8List(0)), isFalse);
      expect(
        hasPngSignature(Uint8List.fromList(pngSignature.sublist(0, 7))),
        isFalse,
      );
      final jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0, 0, 0, 0]);
      expect(hasPngSignature(jpeg), isFalse);
      final badLast = Uint8List.fromList([...pngSignature.sublist(0, 7), 0]);
      expect(hasPngSignature(badLast), isFalse);
    });
  });
}
