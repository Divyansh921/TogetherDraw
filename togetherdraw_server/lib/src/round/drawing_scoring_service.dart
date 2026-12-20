import 'dart:async';
import 'dart:typed_data';

import '../rooms/room_rules.dart';
import 'drawing_scorer.dart';
import 'png_image.dart';

/// Server-side guard around a [DrawingScorer].
///
/// It rejects blank canvases before asking the scorer, caches successful
/// results per room, caps scorer calls per room, applies the timeout and
/// retries once, and finally falls back to a neutral result instead of
/// throwing into the game loop.
class DrawingScoringService {
  DrawingScoringService(
    this._scorer, {
    this.timeout = drawingScoringTimeout,
    this.maxCallsPerRoom = maxDrawingScoringCallsPerRoom,
    this.maxCacheEntriesPerRoom = maxDrawingScoringCacheEntriesPerRoom,
    this.retryDelay = Duration.zero,
  }) : assert(!timeout.isNegative && timeout > Duration.zero),
       assert(maxCallsPerRoom > 0),
       assert(maxCacheEntriesPerRoom > 0);

  final DrawingScorer _scorer;
  final Duration timeout;
  final int maxCallsPerRoom;
  final int maxCacheEntriesPerRoom;
  final Duration retryDelay;

  final Map<String, _RoomScoringState> _rooms = {};

  /// Returns a score for [png] against [targetWord] on behalf of [roomCode].
  ///
  /// Blank PNGs always score below 5 in code without calling the scorer.
  /// Identical word + PNG bytes in the same room reuse the cached result.
  Future<ScoreResult> scoreForRoom({
    required String roomCode,
    required Uint8List png,
    required String targetWord,
  }) async {
    final DecodedPng decoded;
    try {
      decoded = decodePng(png);
    } catch (_) {
      return drawingUnavailableResult(targetWord);
    }
    if (countVisibleInkPixels(decoded) == 0) {
      return ScoreResult(
        score0to100: 0,
        comment: 'Blank canvas for "$targetWord" - nothing to judge yet.',
        confidence: 1.0,
      );
    }

    final state = _rooms.putIfAbsent(roomCode, _RoomScoringState.new);
    final normalizedWord = targetWord.trim().toLowerCase();
    final key = _CacheKey(normalizedWord, Uint8List.fromList(png));

    final cached = state.cache[key];
    if (cached != null) return cached;

    final inFlight = state.inFlight[key];
    if (inFlight != null) return inFlight;

    final future = _runAndMaybeCache(state, key, png, targetWord);
    state.inFlight[key] = future;
    try {
      return await future;
    } finally {
      if (identical(state.inFlight[key], future)) {
        state.inFlight.remove(key)?.ignore();
      }
    }
  }

  /// Drops cached results and call counts for one room.
  void forgetRoom(String roomCode) {
    _rooms.remove(roomCode);
  }

  /// Clears all per-room state. Intended for server reset and tests.
  void reset() {
    _rooms.clear();
  }

  Future<ScoreResult> _runAndMaybeCache(
    _RoomScoringState state,
    _CacheKey key,
    Uint8List png,
    String targetWord,
  ) async {
    final outcome = await _runAttempts(state, png, targetWord);
    if (outcome.cacheable) {
      if (state.cache.length >= maxCacheEntriesPerRoom) {
        state.cache.remove(state.cache.keys.first);
      }
      state.cache[key] = outcome.result;
    }
    return outcome.result;
  }

  Future<({ScoreResult result, bool cacheable})> _runAttempts(
    _RoomScoringState state,
    Uint8List png,
    String targetWord,
  ) async {
    // One initial attempt plus one retry.
    for (var attempt = 0; attempt <= 1; attempt++) {
      if (state.calls >= maxCallsPerRoom) {
        return (
          result: drawingUnavailableResult(targetWord),
          cacheable: false,
        );
      }
      state.calls++;
      try {
        final raw = await _scorer.score(png, targetWord).timeout(timeout);
        return (result: _normalize(raw, targetWord), cacheable: true);
      } catch (_) {
        if (attempt == 0 && retryDelay > Duration.zero) {
          await Future<void>.delayed(retryDelay);
        }
      }
    }
    return (result: drawingUnavailableResult(targetWord), cacheable: false);
  }

  ScoreResult _normalize(ScoreResult raw, String targetWord) {
    final score = raw.score0to100.clamp(0, 100);
    var comment = raw.comment.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (comment.isEmpty) {
      comment = 'Scored $score out of 100 for "$targetWord".';
    }
    if (comment.length > maxScoringCommentLength) {
      comment =
          '${comment.substring(0, maxScoringCommentLength - 3).trimRight()}...';
    }
    var confidence = raw.confidence;
    if (confidence.isNaN || confidence.isInfinite) {
      confidence = 0.0;
    }
    confidence = confidence.clamp(0.0, 1.0).toDouble();
    return ScoreResult(
      score0to100: score,
      comment: comment,
      confidence: confidence,
    );
  }
}

class _RoomScoringState {
  int calls = 0;
  final Map<_CacheKey, ScoreResult> cache = {};
  final Map<_CacheKey, Future<ScoreResult>> inFlight = {};
}

class _CacheKey {
  const _CacheKey(this.targetWord, this.png);

  final String targetWord;
  final Uint8List png;

  @override
  bool operator ==(Object other) =>
      other is _CacheKey &&
      other.targetWord == targetWord &&
      _bytesEqual(other.png, png);

  @override
  int get hashCode => Object.hash(targetWord, png.length, _fnv1a64(png));

  static bool _bytesEqual(Uint8List a, Uint8List b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static int _fnv1a64(Uint8List bytes) {
    // Two independent 32-bit FNV-style lanes keep the hash cheap and reduce
    // collisions on long PNG byte streams.
    var h1 = 0x811C9DC5;
    var h2 = 0x01000193;
    for (final byte in bytes) {
      h1 = ((h1 ^ byte) * 0x01000193) & 0xFFFFFFFF;
      h2 = ((h2 + byte) * 0x85EBCA6B) & 0xFFFFFFFF;
    }
    return (h1 << 32) | h2;
  }
}
