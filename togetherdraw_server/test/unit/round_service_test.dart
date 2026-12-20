import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:togetherdraw_server/src/generated/protocol.dart';
import 'package:togetherdraw_server/src/rooms/room_rules.dart';
import 'package:togetherdraw_server/src/rooms/room_service.dart';
import 'package:togetherdraw_server/src/round/drawing_scorer.dart';
import 'package:togetherdraw_server/src/round/word_list.dart';

import '../support/test_support.dart';

const _guestIp = '10.0.0.2';
const _thirdIp = '10.0.0.3';

StrokePoint _p(double x, double y) => StrokePoint(x: x, y: y);

StrokeBatchInput _batch({
  String strokeId = 's1',
  List<StrokePoint>? points,
  StrokeTool tool = StrokeTool.pen,
  double width = 0.016,
  bool isFirst = true,
  bool isFinal = true,
}) => StrokeBatchInput(
  strokeId: strokeId,
  tool: tool,
  width: width,
  points: points ?? [_p(0.1, 0.1), _p(0.5, 0.5)],
  isFirst: isFirst,
  isFinal: isFinal,
);

class _RecordingScorer implements DrawingScorer {
  _RecordingScorer({this.result, this.error});

  final ScoreResult? result;
  final Object? error;
  final List<({String targetWord, Uint8List png})> calls = [];

  @override
  Future<ScoreResult> score(Uint8List png, String targetWord) async {
    calls.add((targetWord: targetWord, png: Uint8List.fromList(png)));
    if (error != null) throw error!;
    return result ??
        const ScoreResult(
          score0to100: 64,
          comment: 'Solid team effort',
          confidence: 0.8,
        );
  }
}

class _Harness {
  _Harness({
    DrawingScorer? scorer,
    Duration gracePeriod = roundGracePeriod,
    Duration timerSyncInterval = const Duration(seconds: 1),
    bool enableTimers = false,
    List<int> wordScript = const [5],
  }) : clock = FakeClock(),
       events = RecordingPublisher() {
    service = buildService(
      clock: clock,
      wordRandom: ScriptedRandom(wordScript),
      eventPublisher: events.call,
      drawingScorer: scorer,
      gracePeriod: gracePeriod,
      timerSyncInterval: timerSyncInterval,
      enableTimers: enableTimers,
    );
    addTearDown(service.reset);
  }

  final FakeClock clock;
  final RecordingPublisher events;
  late final RoomService service;

  RoomSession createHost({int durationSeconds = 60}) => service.createRoom(
    nickname: 'Host',
    mode: GameMode.sharedCanvas,
    durationSeconds: durationSeconds,
  );

  RoomSession join(String code, String nickname, String ip) =>
      service.joinRoom(code: code, nickname: nickname, clientIp: ip);

  void start(RoomSession host) =>
      service.startGame(code: host.room.code, token: host.playerToken);

  RoomSnapshot snapshot(RoomSession session) => service
      .beginWatch(code: session.room.code, token: session.playerToken)
      .snapshot;
}

void main() {
  group('starting a round', () {
    test(
      'picks the server word, emits GameStarted with the deadline and exposes word, empty strokes and unique tints in the snapshot',
      () {
        final h = _Harness();
        final host = h.createHost();
        final guest = h.join(host.room.code, 'Guest', _guestIp);

        expect(host.room.players.map((p) => p.tintIndex), [0]);
        expect(guest.room.players.map((p) => p.tintIndex), [0, 1]);

        final startAt = h.clock.now().millisecondsSinceEpoch;
        h.start(host);

        final started = h.events.events.whereType<GameStarted>().single;
        expect(started.word, 'moon');
        expect(started.word, roundWords[5]);
        expect(started.endsAtServerTimeMs, startAt + 60000);
        expect(started.remainingMs, 60000);
        expect(started.serverTimeMs, startAt);
        expect(started.seq, 2);

        final snap = h.snapshot(host);
        expect(snap.word, 'moon');
        expect(snap.strokes, isEmpty);
        expect(snap.result, isNull);
        expect(snap.room.phase, RoomPhase.playing);
        expect(snap.room.endsAtServerTimeMs, startAt + 60000);
        expect(snap.seq, started.seq);

        final guestSnap = h.snapshot(guest);
        expect(guestSnap.word, 'moon');
        expect(guestSnap.room.phase, RoomPhase.playing);
      },
    );

    test(
      'enforces host-only start, lobby-only start and other lobby-only actions',
      () {
        final h = _Harness();
        final host = h.createHost();
        final guest = h.join(host.room.code, 'Guest', _guestIp);

        expect(
          () => h.service.startGame(
            code: host.room.code,
            token: guest.playerToken,
          ),
          throwsRoomError(RoomErrorCode.notHost),
        );
        h.start(host);
        expect(
          () => h.service.startGame(
            code: host.room.code,
            token: host.playerToken,
          ),
          throwsRoomError(RoomErrorCode.invalidRoomState),
        );
        expect(
          () => h.service.changeMode(
            code: host.room.code,
            token: host.playerToken,
            mode: GameMode.soloCanvasAi,
          ),
          throwsRoomError(RoomErrorCode.invalidRoomState),
        );
        expect(
          () => h.service.kickPlayer(
            code: host.room.code,
            token: host.playerToken,
            targetPlayerId: guest.playerId,
          ),
          throwsRoomError(RoomErrorCode.invalidRoomState),
        );
      },
    );

    test(
      'assigns the smallest unused tint and reuses a tint freed in the lobby',
      () {
        final h = _Harness();
        final host = h.createHost();
        final a = h.join(host.room.code, 'A', _guestIp);
        final b = h.join(host.room.code, 'B', _thirdIp);
        expect(b.room.players.map((p) => p.tintIndex), [0, 1, 2]);

        h.service.leaveRoom(code: host.room.code, token: a.playerToken);
        final c = h.join(host.room.code, 'C', '10.0.0.4');
        expect(c.room.players.map((p) => p.tintIndex), [0, 2, 1]);
      },
    );
  });

  group('stroke batches', () {
    test(
      'orders strokes by server seq, derives author and tint from the token and appends continuation batches',
      () {
        final h = _Harness();
        final host = h.createHost();
        final guest = h.join(host.room.code, 'Guest', _guestIp);
        h.start(host);
        final code = host.room.code;

        h.service.submitStrokeBatch(
          code: code,
          token: host.playerToken,
          batch: _batch(
            strokeId: 'local-1',
            points: [_p(0.1, 0.1), _p(0.2, 0.2)],
            isFinal: false,
          ),
        );
        // Same client-local stroke id from another player is a different stroke.
        h.service.submitStrokeBatch(
          code: code,
          token: guest.playerToken,
          batch: _batch(
            strokeId: 'local-1',
            points: [_p(0.6, 0.6)],
            width: 0.032,
          ),
        );
        h.service.submitStrokeBatch(
          code: code,
          token: host.playerToken,
          batch: _batch(
            strokeId: 'local-1',
            points: [_p(0.3, 0.3), _p(0.4, 0.4)],
            isFirst: false,
          ),
        );

        final applied = h.events.events
            .whereType<StrokeBatchApplied>()
            .toList();
        expect(applied, hasLength(3));
        expect(applied.map((e) => e.seq), [3, 4, 5]);

        expect(applied[0].strokeId, 'stroke-1');
        expect(applied[0].playerId, host.playerId);
        expect(applied[0].tintIndex, 0);
        expect(applied[0].points.map((p) => [p.x, p.y]), [
          [0.1, 0.1],
          [0.2, 0.2],
        ]);
        expect(applied[0].isFirst, isTrue);
        expect(applied[0].isFinal, isFalse);

        expect(applied[1].strokeId, 'stroke-2');
        expect(applied[1].playerId, guest.playerId);
        expect(applied[1].tintIndex, 1);
        expect(applied[1].width, 0.032);
        expect(applied[1].points.map((p) => [p.x, p.y]), [
          [0.6, 0.6],
        ]);
        expect(applied[1].isFirst, isTrue);
        expect(applied[1].isFinal, isTrue);

        expect(applied[2].strokeId, 'stroke-1');
        expect(applied[2].playerId, host.playerId);
        expect(applied[2].tintIndex, 0);
        expect(applied[2].isFirst, isFalse);
        expect(applied[2].isFinal, isTrue);
        expect(applied[2].points, hasLength(2));

        final snap = h.snapshot(host);
        expect(snap.strokes, hasLength(2));
        expect(snap.strokes[0].strokeId, 'stroke-1');
        expect(snap.strokes[0].points.map((p) => [p.x, p.y]), [
          [0.1, 0.1],
          [0.2, 0.2],
          [0.3, 0.3],
          [0.4, 0.4],
        ]);
        expect(snap.strokes[1].strokeId, 'stroke-2');
        expect(snap.strokes[1].playerId, guest.playerId);
        expect(snap.strokes[1].tintIndex, 1);
      },
    );

    test('accepts eraser strokes and a final batch with no new points', () {
      final h = _Harness();
      final host = h.createHost();
      h.start(host);
      final code = host.room.code;

      h.service.submitStrokeBatch(
        code: code,
        token: host.playerToken,
        batch: _batch(
          strokeId: 'erase',
          tool: StrokeTool.eraser,
          points: [_p(0.5, 0.5)],
          isFinal: false,
        ),
      );
      h.service.submitStrokeBatch(
        code: code,
        token: host.playerToken,
        batch: _batch(
          strokeId: 'erase',
          tool: StrokeTool.eraser,
          points: const [],
          isFirst: false,
          isFinal: true,
        ),
      );

      final applied = h.events.events.whereType<StrokeBatchApplied>().toList();
      expect(applied, hasLength(2));
      expect(applied[0].tool, StrokeTool.eraser);
      expect(applied[1].points, isEmpty);
      expect(applied[1].isFinal, isTrue);
      final snap = h.snapshot(host);
      expect(snap.strokes.single.tool, StrokeTool.eraser);
      expect(snap.strokes.single.points, hasLength(1));
    });

    test(
      'rejects malformed, oversized and out-of-order batches with invalidStroke',
      () {
        final h = _Harness();
        final host = h.createHost();
        h.start(host);
        final code = host.room.code;
        final token = host.playerToken;

        void submit(StrokeBatchInput batch) => h.service.submitStrokeBatch(
          code: code,
          token: token,
          batch: batch,
        );

        final emptyId = _batch(strokeId: '');
        final longId = _batch(strokeId: 'x' * (maxStrokeIdLength + 1));
        final zeroWidth = _batch(strokeId: 'w0', width: 0);
        final negativeWidth = _batch(strokeId: 'wn', width: -0.01);
        final hugeWidth = _batch(strokeId: 'wh', width: maxStrokeWidth + 0.001);
        final infiniteWidth = _batch(strokeId: 'wi', width: double.infinity);
        final nanPoint = _batch(
          strokeId: 'nan',
          points: [_p(double.nan, 0.5)],
        );
        final infinitePoint = _batch(
          strokeId: 'inf',
          points: [_p(0.5, double.infinity)],
        );
        final negativePoint = _batch(strokeId: 'neg', points: [_p(-0.01, 0.5)]);
        final overOnePoint = _batch(strokeId: 'over', points: [_p(0.5, 1.01)]);
        final tooMany = _batch(
          strokeId: 'many',
          points: [
            for (var i = 0; i <= maxStrokePointsPerBatch; i++) _p(0.5, 0.5),
          ],
        );
        final emptyFirst = _batch(strokeId: 'empty', points: const []);

        for (final batch in [
          emptyId,
          longId,
          zeroWidth,
          negativeWidth,
          hugeWidth,
          infiniteWidth,
          nanPoint,
          infinitePoint,
          negativePoint,
          overOnePoint,
          tooMany,
          emptyFirst,
        ]) {
          expect(
            () => submit(batch),
            throwsRoomError(RoomErrorCode.invalidStroke),
          );
        }
        expect(h.snapshot(host).strokes, isEmpty);
        expect(h.events.events.whereType<StrokeBatchApplied>(), isEmpty);

        // Continuation of an unknown stroke.
        expect(
          () => submit(_batch(strokeId: 'ghost', isFirst: false)),
          throwsRoomError(RoomErrorCode.invalidStroke),
        );

        // Start and finish a stroke, then reject duplicates and late batches.
        submit(_batch(strokeId: 's', points: [_p(0.1, 0.1)], isFinal: false));
        expect(
          () => submit(_batch(strokeId: 's', points: [_p(0.2, 0.2)])),
          throwsRoomError(RoomErrorCode.invalidStroke),
        );
        expect(
          () => submit(
            _batch(
              strokeId: 's',
              points: const [],
              isFirst: false,
              isFinal: false,
            ),
          ),
          throwsRoomError(RoomErrorCode.invalidStroke),
        );
        submit(
          _batch(
            strokeId: 's',
            points: [_p(0.2, 0.2)],
            isFirst: false,
            isFinal: true,
          ),
        );
        expect(
          () => submit(
            _batch(
              strokeId: 's',
              points: [_p(0.3, 0.3)],
              isFirst: false,
              isFinal: true,
            ),
          ),
          throwsRoomError(RoomErrorCode.invalidStroke),
        );
        // A finished stroke id cannot be reused for a new stroke.
        expect(
          () => submit(_batch(strokeId: 's', points: [_p(0.4, 0.4)])),
          throwsRoomError(RoomErrorCode.invalidStroke),
        );
        expect(h.snapshot(host).strokes.single.points, hasLength(2));
      },
    );

    test('rejects a stroke that exceeds the total point limit', () {
      final h = _Harness();
      final host = h.createHost();
      h.start(host);
      final code = host.room.code;
      final token = host.playerToken;

      final fullBatch = _batch(
        strokeId: 'long',
        points: [
          for (var i = 0; i < maxStrokePointsPerBatch; i++) _p(0.5, 0.5),
        ],
        isFinal: false,
      );
      final batches = maxStrokePoints ~/ maxStrokePointsPerBatch;
      for (var i = 0; i < batches; i++) {
        h.service.submitStrokeBatch(
          code: code,
          token: token,
          batch: i == 0
              ? fullBatch
              : _batch(
                  strokeId: 'long',
                  points: fullBatch.points,
                  isFirst: false,
                  isFinal: false,
                ),
        );
      }
      expect(
        () => h.service.submitStrokeBatch(
          code: code,
          token: token,
          batch: _batch(
            strokeId: 'long',
            points: [_p(0.5, 0.5)],
            isFirst: false,
            isFinal: true,
          ),
        ),
        throwsRoomError(RoomErrorCode.invalidStroke),
      );
      expect(
        h.snapshot(host).strokes.single.points,
        hasLength(maxStrokePoints),
      );
    });

    test(
      'rejects batches with unknown tokens and batches before the round starts',
      () {
        final h = _Harness();
        final host = h.createHost();
        final code = host.room.code;

        expect(
          () => h.service.submitStrokeBatch(
            code: code,
            token: host.playerToken,
            batch: _batch(),
          ),
          throwsRoomError(RoomErrorCode.invalidRoomState),
        );

        h.start(host);
        expect(
          () => h.service.submitStrokeBatch(
            code: code,
            token: 'not-a-token',
            batch: _batch(),
          ),
          throwsRoomError(RoomErrorCode.invalidToken),
        );
        expect(
          () => h.service.undoStroke(code: code, token: 'not-a-token'),
          throwsRoomError(RoomErrorCode.invalidToken),
        );
        expect(
          () => h.service.clearCanvas(code: code, token: 'not-a-token'),
          throwsRoomError(RoomErrorCode.invalidToken),
        );
      },
    );
  });

  group('undo', () {
    test(
      'removes only the caller\'s own last stroke and broadcasts its stroke id',
      () {
        final h = _Harness();
        final host = h.createHost();
        final guest = h.join(host.room.code, 'Guest', _guestIp);
        h.start(host);
        final code = host.room.code;

        h.service.submitStrokeBatch(
          code: code,
          token: host.playerToken,
          batch: _batch(strokeId: 'h1', points: [_p(0.1, 0.1)]),
        );
        h.service.submitStrokeBatch(
          code: code,
          token: guest.playerToken,
          batch: _batch(strokeId: 'g1', points: [_p(0.2, 0.2)]),
        );
        h.service.submitStrokeBatch(
          code: code,
          token: host.playerToken,
          batch: _batch(strokeId: 'h2', points: [_p(0.3, 0.3)]),
        );

        final undoneId = h.service.undoStroke(
          code: code,
          token: guest.playerToken,
        );
        expect(undoneId, 'stroke-2');
        final undone = h.events.events.whereType<StrokeUndone>().single;
        expect(undone.strokeId, 'stroke-2');
        expect(undone.playerId, guest.playerId);

        // Guest's last stroke is gone; host's strokes are untouched.
        var snap = h.snapshot(guest);
        expect(snap.strokes.map((s) => s.strokeId), ['stroke-1', 'stroke-3']);
        expect(
          () => h.service.undoStroke(code: code, token: guest.playerToken),
          throwsRoomError(RoomErrorCode.nothingToUndo),
        );

        final hostUndone = h.service.undoStroke(
          code: code,
          token: host.playerToken,
        );
        expect(hostUndone, 'stroke-3');
        snap = h.snapshot(host);
        expect(snap.strokes.map((s) => s.strokeId), ['stroke-1']);
      },
    );

    test(
      'works on an unfinished stroke and rejects its late continuation batches',
      () {
        final h = _Harness();
        final host = h.createHost();
        h.start(host);
        final code = host.room.code;

        h.service.submitStrokeBatch(
          code: code,
          token: host.playerToken,
          batch: _batch(
            strokeId: 'open',
            points: [_p(0.1, 0.1)],
            isFinal: false,
          ),
        );
        expect(
          h.service.undoStroke(code: code, token: host.playerToken),
          'stroke-1',
        );
        expect(
          () => h.service.submitStrokeBatch(
            code: code,
            token: host.playerToken,
            batch: _batch(
              strokeId: 'open',
              points: [_p(0.2, 0.2)],
              isFirst: false,
              isFinal: true,
            ),
          ),
          throwsRoomError(RoomErrorCode.invalidStroke),
        );
        expect(h.snapshot(host).strokes, isEmpty);
        expect(
          () => h.service.undoStroke(code: code, token: host.playerToken),
          throwsRoomError(RoomErrorCode.nothingToUndo),
        );
      },
    );

    test('is rejected in the lobby', () {
      final h = _Harness();
      final host = h.createHost();
      expect(
        () =>
            h.service.undoStroke(code: host.room.code, token: host.playerToken),
        throwsRoomError(RoomErrorCode.invalidRoomState),
      );
    });
  });

  group('clear canvas', () {
    test('is host-only and wipes every stroke', () {
      final h = _Harness();
      final host = h.createHost();
      final guest = h.join(host.room.code, 'Guest', _guestIp);
      h.start(host);
      final code = host.room.code;

      h.service.submitStrokeBatch(
        code: code,
        token: host.playerToken,
        batch: _batch(strokeId: 'h1', points: [_p(0.1, 0.1)]),
      );
      h.service.submitStrokeBatch(
        code: code,
        token: guest.playerToken,
        batch: _batch(strokeId: 'g1', points: [_p(0.2, 0.2)]),
      );

      expect(
        () => h.service.clearCanvas(code: code, token: guest.playerToken),
        throwsRoomError(RoomErrorCode.notHost),
      );
      expect(h.snapshot(host).strokes, hasLength(2));

      h.service.clearCanvas(code: code, token: host.playerToken);
      final cleared = h.events.events.whereType<CanvasCleared>().single;
      expect(cleared.playerId, host.playerId);
      expect(h.snapshot(host).strokes, isEmpty);
      expect(
        () => h.service.undoStroke(code: code, token: guest.playerToken),
        throwsRoomError(RoomErrorCode.nothingToUndo),
      );
      // A stroke id cleared by the host can be started again.
      h.service.submitStrokeBatch(
        code: code,
        token: guest.playerToken,
        batch: _batch(strokeId: 'g1', points: [_p(0.3, 0.3)]),
      );
      expect(h.snapshot(host).strokes.single.strokeId, 'stroke-3');
    });

    test('is rejected in the lobby', () {
      final h = _Harness();
      final host = h.createHost();
      expect(
        () => h.service.clearCanvas(
          code: host.room.code,
          token: host.playerToken,
        ),
        throwsRoomError(RoomErrorCode.invalidRoomState),
      );
    });
  });

  group('round clock, grace period and finalization', () {
    test(
      'emits GameEnded at the deadline, still accepts batches during the 500 ms grace, then freezes, renders and scores once',
      () async {
        final scorer = _RecordingScorer(
          result: const ScoreResult(
            score0to100: 77,
            comment: 'Great teamwork',
            confidence: 0.8,
          ),
        );
        final h = _Harness(scorer: scorer);
        final host = h.createHost();
        final guest = h.join(host.room.code, 'Guest', _guestIp);
        h.start(host);
        final code = host.room.code;

        h.service.submitStrokeBatch(
          code: code,
          token: host.playerToken,
          batch: _batch(strokeId: 'early', points: [_p(0.1, 0.1)]),
        );

        // Before the deadline nothing is finished.
        h.clock.advance(const Duration(milliseconds: 59999));
        expect(h.snapshot(host).room.phase, RoomPhase.playing);

        // At the deadline the round ends and GameEnded is broadcast.
        h.clock.advance(const Duration(milliseconds: 1));
        final snapAtDeadline = h.snapshot(host);
        expect(snapAtDeadline.room.phase, RoomPhase.finished);
        expect(snapAtDeadline.word, 'moon');
        expect(snapAtDeadline.result, isNull);
        final ended = h.events.events.whereType<GameEnded>().single;
        expect(ended.seq, greaterThan(0));

        // Arrange the clock exactly on the deadline (snapshot did not advance
        // it), then submit a late batch inside the grace period.
        h.service.submitStrokeBatch(
          code: code,
          token: guest.playerToken,
          batch: _batch(
            strokeId: 'late',
            points: [_p(0.5, 0.5)],
            isFinal: false,
          ),
        );
        h.clock.advance(const Duration(milliseconds: 499));
        h.service.submitStrokeBatch(
          code: code,
          token: guest.playerToken,
          batch: _batch(
            strokeId: 'late',
            points: [_p(0.6, 0.6)],
            isFirst: false,
            isFinal: true,
          ),
        );
        expect(h.events.events.whereType<GameEnded>(), hasLength(1));
        expect(h.events.events.whereType<StrokeBatchApplied>(), hasLength(3));

        // One millisecond later the grace period is over.
        h.clock.advance(const Duration(milliseconds: 1));
        expect(
          () => h.service.submitStrokeBatch(
            code: code,
            token: host.playerToken,
            batch: _batch(strokeId: 'too-late', points: [_p(0.9, 0.9)]),
          ),
          throwsRoomError(RoomErrorCode.roundClosed),
        );
        expect(
          () => h.service.undoStroke(code: code, token: host.playerToken),
          throwsRoomError(RoomErrorCode.roundClosed),
        );
        expect(
          () => h.service.clearCanvas(code: code, token: host.playerToken),
          throwsRoomError(RoomErrorCode.roundClosed),
        );

        await pumpEventQueue();

        final scored = h.events.events.whereType<RoundScored>().single;
        final result = scored.result;
        expect(result.score, 77);
        expect(result.comment, 'Great teamwork');
        expect(result.imageWidth, 512);
        expect(result.imageHeight, 512);
        final png = result.imagePng.buffer.asUint8List(
          result.imagePng.offsetInBytes,
          result.imagePng.lengthInBytes,
        );
        expect(png.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);

        expect(scorer.calls, hasLength(1));
        final call = scorer.calls.single;
        expect(call.targetWord, 'moon');
        expect(call.png, png);

        // The snapshot exposes the same result for late watchers/rejoins and
        // further clock settling never scores again.
        final after = h.snapshot(guest);
        expect(after.result?.score, 77);
        expect(after.result?.imagePng.lengthInBytes, png.length);
        h.clock.advance(const Duration(seconds: 30));
        h.snapshot(host);
        await pumpEventQueue();
        expect(h.events.events.whereType<RoundScored>(), hasLength(1));
        expect(h.events.events.whereType<GameEnded>(), hasLength(1));
        expect(scorer.calls, hasLength(1));
      },
    );

    test(
      'changes made during the grace period (undo) are part of the scored artwork',
      () async {
        final scorer = _RecordingScorer();
        final h = _Harness(scorer: scorer);
        final host = h.createHost();
        h.start(host);
        final code = host.room.code;

        h.service.submitStrokeBatch(
          code: code,
          token: host.playerToken,
          batch: _batch(strokeId: 'keep', points: [_p(0.1, 0.1)]),
        );
        h.clock.advance(const Duration(seconds: 60));
        h.service.submitStrokeBatch(
          code: code,
          token: host.playerToken,
          batch: _batch(strokeId: 'drop', points: [_p(0.9, 0.9)]),
        );
        h.clock.advance(const Duration(milliseconds: 200));
        expect(
          h.service.undoStroke(code: code, token: host.playerToken),
          'stroke-2',
        );

        h.clock.advance(const Duration(milliseconds: 300));
        // Timers are disabled in unit tests, so settle the clock by watching.
        final afterGrace = h.snapshot(host);
        expect(afterGrace.result, isNull);
        expect(afterGrace.strokes.map((s) => s.strokeId), ['stroke-1']);
        await pumpEventQueue();

        expect(h.events.events.whereType<RoundScored>(), hasLength(1));
        final result = h.events.events.whereType<RoundScored>().single.result;
        final call = scorer.calls.single;
        expect(call.targetWord, 'moon');
        expect(
          call.png,
          result.imagePng.buffer.asUint8List(
            result.imagePng.offsetInBytes,
            result.imagePng.lengthInBytes,
          ),
        );
      },
    );

    test(
      'uses a custom grace period and settles when any room operation is called',
      () async {
        final scorer = _RecordingScorer();
        final h = _Harness(
          scorer: scorer,
          gracePeriod: const Duration(milliseconds: 100),
        );
        final host = h.createHost();
        h.start(host);
        final code = host.room.code;

        h.clock.advance(const Duration(seconds: 60));
        h.service.submitStrokeBatch(
          code: code,
          token: host.playerToken,
          batch: _batch(strokeId: 's', points: [_p(0.2, 0.2)]),
        );
        h.clock.advance(const Duration(milliseconds: 100));
        expect(
          () => h.service.undoStroke(code: code, token: host.playerToken),
          throwsRoomError(RoomErrorCode.roundClosed),
        );
        await pumpEventQueue();
        expect(h.events.events.whereType<RoundScored>(), hasLength(1));
        expect(scorer.calls.single.targetWord, 'moon');
        expect(scorer.calls.single.png, isNotEmpty);
      },
    );

    test(
      'starts finalization when a watcher begins after the grace period',
      () async {
        final scorer = _RecordingScorer();
        final h = _Harness(scorer: scorer);
        final host = h.createHost();
        h.start(host);
        h.service.submitStrokeBatch(
          code: host.room.code,
          token: host.playerToken,
          batch: _batch(strokeId: 's', points: [_p(0.4, 0.4)]),
        );
        h.clock.advance(const Duration(seconds: 61));

        final start = h.service.beginWatch(
          code: host.room.code,
          token: host.playerToken,
        );
        expect(start.snapshot.room.phase, RoomPhase.finished);
        expect(start.snapshot.result, isNull);
        expect(h.events.events.whereType<GameEnded>(), hasLength(1));

        await pumpEventQueue();
        expect(h.events.events.whereType<RoundScored>(), hasLength(1));
        expect(scorer.calls, hasLength(1));

        final next = h.service.beginWatch(
          code: host.room.code,
          token: host.playerToken,
        );
        expect(next.snapshot.result?.score, 64);
        expect(next.snapshot.seq, h.events.events.last.seq);
      },
    );

    test(
      'clamps scores, normalizes comments and falls back to a neutral score after one retry when the scorer throws',
      () async {
        Future<RoundResult> runWith(
          DrawingScorer scorer, {
          void Function(RoomService service, String code, String token)? draw,
        }) async {
          final h = _Harness(scorer: scorer);
          final host = h.createHost();
          h.start(host);
          final drawStroke =
              draw ??
              (service, code, token) {
                service.submitStrokeBatch(
                  code: code,
                  token: token,
                  batch: _batch(strokeId: 's', points: [_p(0.25, 0.25)]),
                );
              };
          drawStroke(h.service, host.room.code, host.playerToken);
          h.clock.advance(const Duration(seconds: 61));
          h.snapshot(host);
          await pumpEventQueue();
          return h.events.events.whereType<RoundScored>().single.result;
        }

        final high = await runWith(
          _RecordingScorer(
            result: const ScoreResult(
              score0to100: 150,
              comment: '  Wow   so\nmany lines ',
              confidence: 0.9,
            ),
          ),
        );
        expect(high.score, 100);
        expect(high.comment, 'Wow so many lines');

        final low = await runWith(
          _RecordingScorer(
            result: const ScoreResult(
              score0to100: -12,
              comment: '   ',
              confidence: 0.5,
            ),
          ),
        );
        expect(low.score, 0);
        expect(low.comment, 'Scored 0 out of 100 for "moon".');

        final throwingScorer = _RecordingScorer(error: StateError('down'));
        final throwing = await runWith(throwingScorer);
        expect(throwing.score, 50);
        expect(throwing.comment, contains("couldn't judge this one"));
        expect(throwing.comment.contains('\n'), isFalse);
        // Initial attempt plus exactly one retry before the neutral fallback.
        expect(throwingScorer.calls, hasLength(2));

        final withStrokesScorer = _RecordingScorer(
          error: Exception('vision offline'),
        );
        final withStrokes = await runWith(withStrokesScorer);
        expect(withStrokes.score, 50);
        expect(withStrokes.comment, contains("couldn't judge this one"));
        expect(withStrokesScorer.calls, hasLength(2));
        expect(
          withStrokesScorer.calls.every((call) => call.targetWord == 'moon'),
          isTrue,
        );
      },
    );

    test(
      'scores a blank canvas below 5 in code without calling the scorer',
      () async {
        final scorer = _RecordingScorer(
          result: const ScoreResult(
            score0to100: 100,
            comment: 'Full marks',
            confidence: 1.0,
          ),
        );
        final h = _Harness(scorer: scorer);
        final host = h.createHost();
        h.start(host);
        h.clock.advance(const Duration(seconds: 61));
        h.snapshot(host);
        await pumpEventQueue();

        final result = h.events.events.whereType<RoundScored>().single.result;
        expect(result.score, 0);
        expect(result.score, lessThan(5));
        expect(result.comment, contains('Blank'));
        expect(scorer.calls, isEmpty);
      },
    );

    test(
      'the result round-trips through protocol JSON with its PNG bytes intact',
      () async {
        final scorer = _RecordingScorer();
        final h = _Harness(scorer: scorer);
        final host = h.createHost();
        h.start(host);
        h.service.submitStrokeBatch(
          code: host.room.code,
          token: host.playerToken,
          batch: _batch(strokeId: 's', points: [_p(0.3, 0.3)]),
        );
        h.clock.advance(const Duration(seconds: 61));
        h.snapshot(host);
        await pumpEventQueue();
        final result = h.events.events.whereType<RoundScored>().single.result;

        final decoded = jsonDecode(jsonEncode(result.toJson()));
        final restored = RoundResult.fromJson(decoded as Map<String, dynamic>);
        expect(restored.score, result.score);
        expect(restored.comment, result.comment);
        expect(restored.imageWidth, result.imageWidth);
        expect(restored.imageHeight, result.imageHeight);
        expect(
          restored.imagePng.buffer.asUint8List(
            restored.imagePng.offsetInBytes,
            restored.imagePng.lengthInBytes,
          ),
          result.imagePng.buffer.asUint8List(
            result.imagePng.offsetInBytes,
            result.imagePng.lengthInBytes,
          ),
        );
      },
    );

    test(
      'is scored at most once even if finalization is requested several times while scoring is in flight',
      () async {
        final scorer = _RecordingScorer();
        final h = _Harness(scorer: scorer);
        final host = h.createHost();
        h.start(host);
        h.service.submitStrokeBatch(
          code: host.room.code,
          token: host.playerToken,
          batch: _batch(strokeId: 's', points: [_p(0.45, 0.45)]),
        );
        h.clock.advance(const Duration(seconds: 61));

        h.snapshot(host);
        // Still in flight until microtasks run; trigger more room operations.
        expect(
          () => h.service.undoStroke(
            code: host.room.code,
            token: host.playerToken,
          ),
          throwsRoomError(RoomErrorCode.roundClosed),
        );
        h.snapshot(host);
        await pumpEventQueue();
        expect(scorer.calls, hasLength(1));
        expect(h.events.events.whereType<RoundScored>(), hasLength(1));
      },
    );

    test(
      'does not publish RoundScored if the room ends while scoring is in flight',
      () async {
        final scorer = _RecordingScorer();
        final h = _Harness(scorer: scorer);
        final host = h.createHost();
        h.start(host);
        h.service.submitStrokeBatch(
          code: host.room.code,
          token: host.playerToken,
          batch: _batch(strokeId: 's', points: [_p(0.35, 0.35)]),
        );
        h.clock.advance(const Duration(seconds: 61));
        h.snapshot(host); // starts scoring, not yet completed
        h.service.endRoom(code: host.room.code, token: host.playerToken);
        await pumpEventQueue();

        expect(scorer.calls, hasLength(1));
        expect(h.events.events.whereType<RoundScored>(), isEmpty);
        expect(h.service.hasActiveRoom(host.room.code), isFalse);
      },
    );

    test(
      'runs on real timers: TimerSync ticks before the deadline and RoundScored arrives after the grace period',
      () async {
        final scorer = _RecordingScorer();
        final h = _Harness(
          scorer: scorer,
          timerSyncInterval: const Duration(milliseconds: 15),
          gracePeriod: const Duration(milliseconds: 20),
          enableTimers: true,
        );
        final host = h.createHost();
        h.start(host);
        h.service.submitStrokeBatch(
          code: host.room.code,
          token: host.playerToken,
          batch: _batch(strokeId: 's', points: [_p(0.45, 0.45)]),
        );

        final deadline = DateTime.now().add(const Duration(seconds: 2));
        while (h.events.events.whereType<TimerSync>().isEmpty) {
          if (DateTime.now().isAfter(deadline)) {
            fail('Timed out waiting for TimerSync.');
          }
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
        final sync = h.events.events.whereType<TimerSync>().last;
        expect(sync.remainingMs, 60000);
        expect(
          sync.endsAtServerTimeMs,
          h.snapshot(host).room.endsAtServerTimeMs,
        );

        // Jump the fake clock past deadline + grace; the next tick finishes the
        // game and the scheduled finalize timer scores it shortly after.
        h.clock.advance(const Duration(seconds: 61));
        final scoreDeadline = DateTime.now().add(const Duration(seconds: 2));
        while (h.events.events.whereType<RoundScored>().isEmpty) {
          if (DateTime.now().isAfter(scoreDeadline)) {
            fail('Timed out waiting for RoundScored.');
          }
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
        expect(scorer.calls, hasLength(1));
        final ended = h.events.events.whereType<GameEnded>().single;
        final scored = h.events.events.whereType<RoundScored>().single;
        expect(scored.seq, greaterThan(ended.seq));
        final eventSeqs = h.events.events.map((e) => e.seq).toList();
        for (var i = 1; i < eventSeqs.length; i++) {
          expect(eventSeqs[i], greaterThan(eventSeqs[i - 1]));
        }

        // No further TimerSync after the game ended.
        final countAtScore = h.events.events.length;
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(h.events.events.length, countAtScore);
      },
    );
  });

  group('leaving and host migration', () {
    test(
      'when the host leaves, host migrates to the oldest remaining player, the host change is broadcast and the old token is invalid',
      () {
        final h = _Harness();
        final host = h.createHost();
        final second = h.join(host.room.code, 'Second', _guestIp);
        final third = h.join(host.room.code, 'Third', _thirdIp);
        h.start(host);
        final code = host.room.code;

        h.service.submitStrokeBatch(
          code: code,
          token: host.playerToken,
          batch: _batch(strokeId: 'h', points: [_p(0.1, 0.1)]),
        );
        h.service.submitStrokeBatch(
          code: code,
          token: third.playerToken,
          batch: _batch(strokeId: 't', points: [_p(0.9, 0.9)]),
        );

        final before = h.events.events.length;
        h.service.leaveRoom(code: code, token: host.playerToken);

        final added = h.events.events.sublist(before);
        expect(added, hasLength(2));
        expect(added[0], isA<PlayerLeft>());
        expect((added[0] as PlayerLeft).playerId, host.playerId);
        expect(added[1], isA<HostChanged>());
        expect((added[1] as HostChanged).hostPlayerId, second.playerId);
        expect(added[1].seq, added[0].seq + 1);

        // The game keeps running with the same word and strokes.
        final snap = h.snapshot(second);
        expect(snap.room.phase, RoomPhase.playing);
        expect(snap.room.players.map((p) => p.playerId), [
          second.playerId,
          third.playerId,
        ]);
        expect(snap.room.players.map((p) => p.isHost), [true, false]);
        expect(snap.room.hostPlayerId, second.playerId);
        expect(snap.word, 'moon');
        expect(snap.strokes.map((s) => s.strokeId), ['stroke-1', 'stroke-2']);

        // Old host token no longer works anywhere.
        expect(
          () => h.service.beginWatch(code: code, token: host.playerToken),
          throwsRoomError(RoomErrorCode.invalidToken),
        );
        expect(
          () => h.service.submitStrokeBatch(
            code: code,
            token: host.playerToken,
            batch: _batch(),
          ),
          throwsRoomError(RoomErrorCode.invalidToken),
        );
        expect(
          () => h.service.clearCanvas(code: code, token: host.playerToken),
          throwsRoomError(RoomErrorCode.invalidToken),
        );
        expect(
          () => h.service.leaveRoom(code: code, token: host.playerToken),
          throwsRoomError(RoomErrorCode.invalidToken),
        );
        expect(
          () => h.service.joinRoom(
            code: code,
            nickname: 'Host',
            clientIp: '10.0.0.9',
            playerToken: host.playerToken,
          ),
          throwsRoomError(RoomErrorCode.invalidToken),
        );

        // Migrated host now has host powers.
        expect(
          () => h.service.clearCanvas(code: code, token: third.playerToken),
          throwsRoomError(RoomErrorCode.notHost),
        );
        h.service.clearCanvas(code: code, token: second.playerToken);
        expect(h.snapshot(second).strokes, isEmpty);
      },
    );

    test(
      'when a non-host leaves only PlayerLeft is broadcast and the host does not change',
      () {
        final h = _Harness();
        final host = h.createHost();
        final second = h.join(host.room.code, 'Second', _guestIp);
        final third = h.join(host.room.code, 'Third', _thirdIp);
        final before = h.events.events.length;

        h.service.leaveRoom(code: host.room.code, token: second.playerToken);

        final added = h.events.events.sublist(before);
        expect(added, hasLength(1));
        expect(added.single, isA<PlayerLeft>());
        expect((added.single as PlayerLeft).playerId, second.playerId);
        final snap = h.snapshot(third);
        expect(snap.room.hostPlayerId, host.playerId);
        expect(snap.room.players.map((p) => p.isHost), [true, false]);
      },
    );

    test('host migration hands host powers to the new host in the lobby', () {
      final h = _Harness();
      final host = h.createHost();
      final second = h.join(host.room.code, 'Second', _guestIp);

      h.service.leaveRoom(code: host.room.code, token: host.playerToken);
      expect(h.snapshot(second).room.players.single.isHost, isTrue);

      h.service.startGame(code: host.room.code, token: second.playerToken);
      expect(h.events.events.whereType<GameStarted>(), hasLength(1));
    });

    test('when the last player leaves the room ends and is removed', () {
      final h = _Harness();
      final host = h.createHost();
      final code = host.room.code;
      h.start(host);
      final before = h.events.events.length;

      h.service.leaveRoom(code: code, token: host.playerToken);

      final added = h.events.events.sublist(before);
      expect(added, hasLength(2));
      expect(added[0], isA<PlayerLeft>());
      expect(added[1], isA<RoomEnded>());
      expect(added[1].seq, added[0].seq + 1);
      expect(h.service.hasActiveRoom(code), isFalse);
      expect(
        () => h.service.beginWatch(code: code, token: host.playerToken),
        throwsRoomError(RoomErrorCode.roomNotFound),
      );
    });

    test('rejects leaving an unknown room or with an invalid token', () {
      final h = _Harness();
      final host = h.createHost();
      expect(
        () => h.service.leaveRoom(code: '000000', token: host.playerToken),
        throwsRoomError(RoomErrorCode.roomNotFound),
      );
      expect(
        () => h.service.leaveRoom(code: host.room.code, token: 'bad'),
        throwsRoomError(RoomErrorCode.invalidToken),
      );
      expect(
        () => h.service.leaveRoom(code: '12ab', token: host.playerToken),
        throwsRoomError(RoomErrorCode.invalidRoomCode),
      );
    });

    test(
      'a host who leaves during finalization still lets the round be scored for the remaining players',
      () async {
        final scorer = _RecordingScorer();
        final h = _Harness(scorer: scorer);
        final host = h.createHost();
        final second = h.join(host.room.code, 'Second', _guestIp);
        h.start(host);
        h.service.submitStrokeBatch(
          code: host.room.code,
          token: host.playerToken,
          batch: _batch(strokeId: 's', points: [_p(0.55, 0.55)]),
        );
        h.clock.advance(const Duration(seconds: 61));
        h.snapshot(host); // starts finalization
        h.service.leaveRoom(code: host.room.code, token: host.playerToken);
        await pumpEventQueue();

        expect(scorer.calls, hasLength(1));
        final snap = h.snapshot(second);
        expect(snap.result?.score, 64);
        expect(snap.room.players.single.isHost, isTrue);
        expect(h.events.events.whereType<RoundScored>(), hasLength(1));
      },
    );
  });

  group('mid-round rejoin snapshot', () {
    test(
      'new players are rejected once started, a valid token rejoins without adding a player and the snapshot carries word and strokes so far in order',
      () {
        final h = _Harness();
        final host = h.createHost();
        final guest = h.join(host.room.code, 'Guest', _guestIp);
        h.start(host);
        final code = host.room.code;

        expect(
          () => h.join(code, 'Late', _thirdIp),
          throwsRoomError(RoomErrorCode.gameAlreadyStarted),
        );
        expect(
          () => h.service.joinRoom(
            code: code,
            nickname: 'Guest',
            clientIp: _thirdIp,
            playerToken: 'forged',
          ),
          throwsRoomError(RoomErrorCode.invalidToken),
        );

        h.service.submitStrokeBatch(
          code: code,
          token: host.playerToken,
          batch: _batch(
            strokeId: 'drawing',
            points: [_p(0.1, 0.1), _p(0.2, 0.2)],
            isFinal: false,
          ),
        );
        h.service.submitStrokeBatch(
          code: code,
          token: guest.playerToken,
          batch: _batch(strokeId: 'g', points: [_p(0.7, 0.7)]),
        );
        h.service.submitStrokeBatch(
          code: code,
          token: host.playerToken,
          batch: _batch(
            strokeId: 'drawing',
            points: [_p(0.3, 0.3)],
            isFirst: false,
            isFinal: true,
          ),
        );

        final beforeRejoin = h.events.events.length;
        final rejoined = h.service.joinRoom(
          code: code,
          nickname: 'ignored on rejoin',
          clientIp: _thirdIp,
          playerToken: guest.playerToken,
        );
        expect(rejoined.playerId, guest.playerId);
        expect(rejoined.playerToken, guest.playerToken);
        expect(rejoined.room.players, hasLength(2));
        expect(h.events.events.length, beforeRejoin);

        final snap = h.snapshot(rejoined);
        expect(snap.word, 'moon');
        expect(snap.room.phase, RoomPhase.playing);
        expect(snap.result, isNull);
        expect(snap.strokes.map((s) => s.strokeId), ['stroke-1', 'stroke-2']);
        expect(snap.strokes[0].points, hasLength(3));
        expect(snap.strokes[0].playerId, host.playerId);
        expect(snap.strokes[1].tintIndex, 1);

        // A second watch for the same token gets the same full snapshot.
        final start = h.service.beginWatch(
          code: code,
          token: guest.playerToken,
        );
        expect(start.snapshot.strokes, hasLength(2));
        expect(start.snapshot.word, 'moon');
      },
    );

    test(
      'after scoring, a rejoining player gets word, strokes and result in the snapshot',
      () async {
        final scorer = _RecordingScorer(
          result: const ScoreResult(
            score0to100: 88,
            comment: 'Lovely moon',
            confidence: 0.8,
          ),
        );
        final h = _Harness(scorer: scorer);
        final host = h.createHost();
        final guest = h.join(host.room.code, 'Guest', _guestIp);
        h.start(host);
        final code = host.room.code;
        h.service.submitStrokeBatch(
          code: code,
          token: guest.playerToken,
          batch: _batch(strokeId: 'g', points: [_p(0.4, 0.4)]),
        );
        h.clock.advance(const Duration(seconds: 61));
        h.snapshot(host);
        await pumpEventQueue();

        final rejoined = h.service.joinRoom(
          code: code,
          nickname: 'Guest',
          clientIp: _thirdIp,
          playerToken: guest.playerToken,
        );
        final snap = h.snapshot(rejoined);
        expect(snap.word, 'moon');
        expect(snap.room.phase, RoomPhase.finished);
        expect(snap.strokes.single.strokeId, 'stroke-1');
        expect(snap.result?.score, 88);
        expect(snap.result?.comment, 'Lovely moon');
      },
    );
  });
}
