/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

part of 'room_event.dart';

/// First event on every `watchRoom` subscription: the full authoritative room
/// plus the current round state (word, strokes so far, result once scored).
abstract class RoomSnapshot extends _il2as5qe.RoomEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  RoomSnapshot._({
    required super.seq,
    required this.room,
    required this.serverTimeMs,
    this.word,
    required this.strokes,
    this.result,
    required this.gallery,
    required this.wordChoices,
    required this.scores,
    required this.correctPlayerIds,
  });

  factory RoomSnapshot({
    required int seq,
    required _ieflxecy.Room room,
    required int serverTimeMs,
    String? word,
    required List<_iuy645aa.CanvasStroke> strokes,
    _ikbnicmm.RoundResult? result,
    required List<_ifi3w8te.SoloGalleryEntry> gallery,
    required List<String> wordChoices,
    required List<_iy0kuuda.PlayerScore> scores,
    required List<_isc.UuidValue> correctPlayerIds,
  }) = _RoomSnapshotImpl;

  factory RoomSnapshot.fromJson(Map<String, dynamic> jsonSerialization) {
    return RoomSnapshot(
      seq: jsonSerialization['seq'] as int,
      room: _ig07gvvq.Protocol().deserialize<_ieflxecy.Room>(
        jsonSerialization['room'],
      ),
      serverTimeMs: jsonSerialization['serverTimeMs'] as int,
      word: jsonSerialization['word'] as String?,
      strokes: _ig07gvvq.Protocol().deserialize<List<_iuy645aa.CanvasStroke>>(
        jsonSerialization['strokes'],
      ),
      result: jsonSerialization['result'] == null
          ? null
          : _ig07gvvq.Protocol().deserialize<_ikbnicmm.RoundResult>(
              jsonSerialization['result'],
            ),
      gallery: _ig07gvvq.Protocol()
          .deserialize<List<_ifi3w8te.SoloGalleryEntry>>(
            jsonSerialization['gallery'],
          ),
      wordChoices: _ig07gvvq.Protocol().deserialize<List<String>>(
        jsonSerialization['wordChoices'],
      ),
      scores: _ig07gvvq.Protocol().deserialize<List<_iy0kuuda.PlayerScore>>(
        jsonSerialization['scores'],
      ),
      correctPlayerIds: _ig07gvvq.Protocol().deserialize<List<_isc.UuidValue>>(
        jsonSerialization['correctPlayerIds'],
      ),
    );
  }

  _ieflxecy.Room room;

  /// Server epoch milliseconds when this snapshot was produced.
  int serverTimeMs;

  /// Word for the viewing player. Shared-canvas and solo-canvas rounds show
  /// it to everyone. Pick-and-guess reveals it only to the drawer while
  /// drawing (null for guessers) and to everyone once the round ends.
  String? word;

  /// Every stroke accepted so far in the current or finished round, in server order.
  List<_iuy645aa.CanvasStroke> strokes;

  /// Team result once the round has been scored; null before scoring.
  _ikbnicmm.RoundResult? result;

  /// Mode 2 gallery entries once scoring finished, lowest score first.
  List<_ifi3w8te.SoloGalleryEntry> gallery;

  /// Mode 3 word choices, present only for the current drawer's own snapshot
  /// during the choice window. Empty for everyone else.
  List<String> wordChoices;

  /// Mode 3 cumulative scores; empty outside pick-and-guess.
  List<_iy0kuuda.PlayerScore> scores;

  /// Mode 3 players who already guessed the current round correctly; only
  /// present for the viewing player's current turn.
  List<_isc.UuidValue> correctPlayerIds;

  /// Returns a shallow copy of this [RoomSnapshot]
  /// with some or all fields replaced by the given arguments.
  @override
  @_isc.useResult
  RoomSnapshot copyWith({
    int? seq,
    _ieflxecy.Room? room,
    int? serverTimeMs,
    String? word,
    List<_iuy645aa.CanvasStroke>? strokes,
    _ikbnicmm.RoundResult? result = const _UndefinedRoomSnapshot$result(),
    List<_ifi3w8te.SoloGalleryEntry>? gallery,
    List<String>? wordChoices,
    List<_iy0kuuda.PlayerScore>? scores,
    List<_isc.UuidValue>? correctPlayerIds,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RoomSnapshot',
      'seq': seq,
      'room': room.toJson(),
      'serverTimeMs': serverTimeMs,
      if (word != null) 'word': word,
      'strokes': strokes.toJson(valueToJson: (v) => v.toJson()),
      if (result != null) 'result': result?.toJson(),
      'gallery': gallery.toJson(valueToJson: (v) => v.toJson()),
      'wordChoices': wordChoices.toJson(),
      'scores': scores.toJson(valueToJson: (v) => v.toJson()),
      'correctPlayerIds': correctPlayerIds.toJson(
        valueToJson: (v) => v.toJson(),
      ),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'RoomSnapshot',
      'seq': seq,
      'room': room.toJsonForProtocol(),
      'serverTimeMs': serverTimeMs,
      if (word != null) 'word': word,
      'strokes': strokes.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (result != null) 'result': result?.toJsonForProtocol(),
      'gallery': gallery.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'wordChoices': wordChoices.toJson(),
      'scores': scores.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'correctPlayerIds': correctPlayerIds.toJson(
        valueToJson: (v) => v.toJson(),
      ),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _RoomSnapshotImpl extends RoomSnapshot {
  _RoomSnapshotImpl({
    required int seq,
    required _ieflxecy.Room room,
    required int serverTimeMs,
    String? word,
    required List<_iuy645aa.CanvasStroke> strokes,
    _ikbnicmm.RoundResult? result,
    required List<_ifi3w8te.SoloGalleryEntry> gallery,
    required List<String> wordChoices,
    required List<_iy0kuuda.PlayerScore> scores,
    required List<_isc.UuidValue> correctPlayerIds,
  }) : super._(
         seq: seq,
         room: room,
         serverTimeMs: serverTimeMs,
         word: word,
         strokes: strokes,
         result: result,
         gallery: gallery,
         wordChoices: wordChoices,
         scores: scores,
         correctPlayerIds: correctPlayerIds,
       );

  /// Returns a shallow copy of this [RoomSnapshot]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  RoomSnapshot copyWith({
    int? seq,
    _ieflxecy.Room? room,
    int? serverTimeMs,
    Object? word = _Undefined,
    List<_iuy645aa.CanvasStroke>? strokes,
    _ikbnicmm.RoundResult? result = const _UndefinedRoomSnapshot$result(),
    List<_ifi3w8te.SoloGalleryEntry>? gallery,
    List<String>? wordChoices,
    List<_iy0kuuda.PlayerScore>? scores,
    List<_isc.UuidValue>? correctPlayerIds,
  }) {
    return RoomSnapshot(
      seq: seq ?? this.seq,
      room: room ?? this.room.copyWith(),
      serverTimeMs: serverTimeMs ?? this.serverTimeMs,
      word: word is String? ? word : this.word,
      strokes: strokes ?? this.strokes.map((e0) => e0.copyWith()).toList(),
      result: result is _isc.UndefinedSentinel
          ? this.result?.copyWith()
          : result,
      gallery: gallery ?? this.gallery.map((e0) => e0.copyWith()).toList(),
      wordChoices: wordChoices ?? this.wordChoices.map((e0) => e0).toList(),
      scores: scores ?? this.scores.map((e0) => e0.copyWith()).toList(),
      correctPlayerIds:
          correctPlayerIds ?? this.correctPlayerIds.map((e0) => e0).toList(),
    );
  }
}
