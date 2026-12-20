/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member
// ignore_for_file: dead_code, unnecessary_type_check

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import 'canvas_stroke.dart' as _iuy645aa;
import 'game_mode.dart' as _idsugxt8;
import 'pick_and_guess_stage.dart' as _i5llsg4c;
import 'pick_and_guess_turn.dart' as _iju03hql;
import 'pick_round_end_reason.dart' as _ipti87kk;
import 'player.dart' as _imuqra0a;
import 'player_score.dart' as _iy0kuuda;
import 'room.dart' as _ieflxecy;
import 'room_error_code.dart' as _irqiw4zg;
import 'room_event.dart' as _iruib8ha;
import 'room_exception.dart' as _izjkwir9;
import 'room_phase.dart' as _ih14k0ra;
import 'room_session.dart' as _izjhgoj0;
import 'round_result.dart' as _ikbnicmm;
import 'solo_gallery_entry.dart' as _ifi3w8te;
import 'stroke_batch_input.dart' as _idfitil7;
import 'stroke_point.dart' as _ik9dwtyt;
import 'stroke_tool.dart' as _i3xak7f5;
export 'canvas_stroke.dart';
export 'game_mode.dart';
export 'pick_and_guess_stage.dart';
export 'pick_and_guess_turn.dart';
export 'pick_round_end_reason.dart';
export 'player.dart';
export 'player_score.dart';
export 'room.dart';
export 'room_error_code.dart';
export 'room_event.dart';
export 'room_exception.dart';
export 'room_phase.dart';
export 'room_session.dart';
export 'round_result.dart';
export 'solo_gallery_entry.dart';
export 'stroke_batch_input.dart';
export 'stroke_point.dart';
export 'stroke_tool.dart';
export 'client.dart';

class Protocol extends _isc.SerializationManager
    implements _isc.ProtocolDeserializationProvider {
  Protocol._();

  factory Protocol() => _instance;

  static final Protocol _instance = Protocol._();

  @override
  _isc.ProtocolDeserialization get deserializationMetadata =>
      _isc.ProtocolDeserialization.cached(
        this,
        types: const [
          _isc.getType<_iruib8ha.CanvasCleared>,
          _isc.getType<_iuy645aa.CanvasStroke>,
          _isc.getType<_iruib8ha.GameEnded>,
          _isc.getType<_idsugxt8.GameMode>,
          _isc.getType<_iruib8ha.GameStarted>,
          _isc.getType<_iruib8ha.HostChanged>,
          _isc.getType<_iruib8ha.ModeChanged>,
          _isc.getType<_i5llsg4c.PickAndGuessStage>,
          _isc.getType<_iju03hql.PickAndGuessTurn>,
          _isc.getType<_iruib8ha.PickChoiceStarted>,
          _isc.getType<_iruib8ha.PickCyclesChanged>,
          _isc.getType<_iruib8ha.PickGameEnded>,
          _isc.getType<_iruib8ha.PickGuessCorrect>,
          _isc.getType<_iruib8ha.PickGuessWrong>,
          _isc.getType<_ipti87kk.PickRoundEndReason>,
          _isc.getType<_iruib8ha.PickRoundEnded>,
          _isc.getType<_iruib8ha.PickWordChosen>,
          _isc.getType<_imuqra0a.Player>,
          _isc.getType<_iruib8ha.PlayerJoined>,
          _isc.getType<_iruib8ha.PlayerKicked>,
          _isc.getType<_iruib8ha.PlayerLeft>,
          _isc.getType<_iy0kuuda.PlayerScore>,
          _isc.getType<_ieflxecy.Room>,
          _isc.getType<_iruib8ha.RoomEnded>,
          _isc.getType<_irqiw4zg.RoomErrorCode>,
          _isc.getType<_iruib8ha.RoomSnapshot>,
          _isc.getType<_iruib8ha.RoundScored>,
          _isc.getType<_iruib8ha.StrokeBatchApplied>,
          _isc.getType<_iruib8ha.StrokeUndone>,
          _isc.getType<_iruib8ha.TimerSync>,
          _isc.getType<_iruib8ha.SoloGalleryReady>,
          _isc.getType<_iruib8ha.SoloScoringStarted>,
          _isc.getType<_izjkwir9.RoomException>,
          _isc.getType<_ih14k0ra.RoomPhase>,
          _isc.getType<_izjhgoj0.RoomSession>,
          _isc.getType<_ikbnicmm.RoundResult>,
          _isc.getType<_ifi3w8te.SoloGalleryEntry>,
          _isc.getType<_idfitil7.StrokeBatchInput>,
          _isc.getType<_ik9dwtyt.StrokePoint>,
          _isc.getType<_i3xak7f5.StrokeTool>,
          _isc.getType<_iruib8ha.CanvasCleared?>,
          _isc.getType<_iuy645aa.CanvasStroke?>,
          _isc.getType<_iruib8ha.GameEnded?>,
          _isc.getType<_idsugxt8.GameMode?>,
          _isc.getType<_iruib8ha.GameStarted?>,
          _isc.getType<_iruib8ha.HostChanged?>,
          _isc.getType<_iruib8ha.ModeChanged?>,
          _isc.getType<_i5llsg4c.PickAndGuessStage?>,
          _isc.getType<_iju03hql.PickAndGuessTurn?>,
          _isc.getType<_iruib8ha.PickChoiceStarted?>,
          _isc.getType<_iruib8ha.PickCyclesChanged?>,
          _isc.getType<_iruib8ha.PickGameEnded?>,
          _isc.getType<_iruib8ha.PickGuessCorrect?>,
          _isc.getType<_iruib8ha.PickGuessWrong?>,
          _isc.getType<_ipti87kk.PickRoundEndReason?>,
          _isc.getType<_iruib8ha.PickRoundEnded?>,
          _isc.getType<_iruib8ha.PickWordChosen?>,
          _isc.getType<_imuqra0a.Player?>,
          _isc.getType<_iruib8ha.PlayerJoined?>,
          _isc.getType<_iruib8ha.PlayerKicked?>,
          _isc.getType<_iruib8ha.PlayerLeft?>,
          _isc.getType<_iy0kuuda.PlayerScore?>,
          _isc.getType<_ieflxecy.Room?>,
          _isc.getType<_iruib8ha.RoomEnded?>,
          _isc.getType<_irqiw4zg.RoomErrorCode?>,
          _isc.getType<_iruib8ha.RoomSnapshot?>,
          _isc.getType<_iruib8ha.RoundScored?>,
          _isc.getType<_iruib8ha.StrokeBatchApplied?>,
          _isc.getType<_iruib8ha.StrokeUndone?>,
          _isc.getType<_iruib8ha.TimerSync?>,
          _isc.getType<_iruib8ha.SoloGalleryReady?>,
          _isc.getType<_iruib8ha.SoloScoringStarted?>,
          _isc.getType<_izjkwir9.RoomException?>,
          _isc.getType<_ih14k0ra.RoomPhase?>,
          _isc.getType<_izjhgoj0.RoomSession?>,
          _isc.getType<_ikbnicmm.RoundResult?>,
          _isc.getType<_ifi3w8te.SoloGalleryEntry?>,
          _isc.getType<_idfitil7.StrokeBatchInput?>,
          _isc.getType<_ik9dwtyt.StrokePoint?>,
          _isc.getType<_i3xak7f5.StrokeTool?>,
          _isc.getType<List<_ik9dwtyt.StrokePoint>>,
          _isc.getType<List<_isc.UuidValue>>,
          _isc.getType<List<_iy0kuuda.PlayerScore>>,
          _isc.getType<List<_imuqra0a.Player>>,
          _isc.getType<List<_iuy645aa.CanvasStroke>>,
          _isc.getType<List<_ifi3w8te.SoloGalleryEntry>>,
          _isc.getType<List<String>>,
          _isc.getType<List<String>>,
        ],
        modules: const [],
        classNames: const [
          'CanvasCleared',
          'CanvasStroke',
          'GameEnded',
          'GameMode',
          'GameStarted',
          'HostChanged',
          'ModeChanged',
          'PickAndGuessStage',
          'PickAndGuessTurn',
          'PickChoiceStarted',
          'PickCyclesChanged',
          'PickGameEnded',
          'PickGuessCorrect',
          'PickGuessWrong',
          'PickRoundEndReason',
          'PickRoundEnded',
          'PickWordChosen',
          'Player',
          'PlayerJoined',
          'PlayerKicked',
          'PlayerLeft',
          'PlayerScore',
          'Room',
          'RoomEnded',
          'RoomErrorCode',
          'RoomSnapshot',
          'RoundScored',
          'StrokeBatchApplied',
          'StrokeUndone',
          'TimerSync',
          'SoloGalleryReady',
          'SoloScoringStarted',
          'RoomException',
          'RoomPhase',
          'RoomSession',
          'RoundResult',
          'SoloGalleryEntry',
          'StrokeBatchInput',
          'StrokePoint',
          'StrokeTool',
        ],
      );

  static String? getClassNameFromObjectJson(dynamic data) =>
      _isc.ProtocolDeserialization.readClassName(data);

  @override
  T deserialize<T>(
    dynamic data, [
    Type? t,
  ]) {
    t ??= T;
    final rawDataClassName = _isc.ProtocolDeserialization.readClassName(data);
    final dataClassName = rawDataClassName;
    if (dataClassName != null && dataClassName != getClassNameForType(t)) {
      try {
        return deserializeByClassName({
          'className': dataClassName,
          'data': data,
        });
      } on _isc.DeserializationClassNameNotFoundException catch (_) {
        // If the className is not recognized (e.g., older client receiving
        // data with a new subtype), fall back to deserializing without the
        // className, using the expected type T.
      }
    }

    if (t == _iruib8ha.CanvasCleared) {
      return _iruib8ha.CanvasCleared.fromJson(data) as T;
    }
    if (t == _iuy645aa.CanvasStroke) {
      return _iuy645aa.CanvasStroke.fromJson(data) as T;
    }
    if (t == _iruib8ha.GameEnded) {
      return _iruib8ha.GameEnded.fromJson(data) as T;
    }
    if (t == _idsugxt8.GameMode) {
      return _idsugxt8.GameMode.fromJson(data) as T;
    }
    if (t == _iruib8ha.GameStarted) {
      return _iruib8ha.GameStarted.fromJson(data) as T;
    }
    if (t == _iruib8ha.HostChanged) {
      return _iruib8ha.HostChanged.fromJson(data) as T;
    }
    if (t == _iruib8ha.ModeChanged) {
      return _iruib8ha.ModeChanged.fromJson(data) as T;
    }
    if (t == _i5llsg4c.PickAndGuessStage) {
      return _i5llsg4c.PickAndGuessStage.fromJson(data) as T;
    }
    if (t == _iju03hql.PickAndGuessTurn) {
      return _iju03hql.PickAndGuessTurn.fromJson(data) as T;
    }
    if (t == _iruib8ha.PickChoiceStarted) {
      return _iruib8ha.PickChoiceStarted.fromJson(data) as T;
    }
    if (t == _iruib8ha.PickCyclesChanged) {
      return _iruib8ha.PickCyclesChanged.fromJson(data) as T;
    }
    if (t == _iruib8ha.PickGameEnded) {
      return _iruib8ha.PickGameEnded.fromJson(data) as T;
    }
    if (t == _iruib8ha.PickGuessCorrect) {
      return _iruib8ha.PickGuessCorrect.fromJson(data) as T;
    }
    if (t == _iruib8ha.PickGuessWrong) {
      return _iruib8ha.PickGuessWrong.fromJson(data) as T;
    }
    if (t == _ipti87kk.PickRoundEndReason) {
      return _ipti87kk.PickRoundEndReason.fromJson(data) as T;
    }
    if (t == _iruib8ha.PickRoundEnded) {
      return _iruib8ha.PickRoundEnded.fromJson(data) as T;
    }
    if (t == _iruib8ha.PickWordChosen) {
      return _iruib8ha.PickWordChosen.fromJson(data) as T;
    }
    if (t == _imuqra0a.Player) {
      return _imuqra0a.Player.fromJson(data) as T;
    }
    if (t == _iruib8ha.PlayerJoined) {
      return _iruib8ha.PlayerJoined.fromJson(data) as T;
    }
    if (t == _iruib8ha.PlayerKicked) {
      return _iruib8ha.PlayerKicked.fromJson(data) as T;
    }
    if (t == _iruib8ha.PlayerLeft) {
      return _iruib8ha.PlayerLeft.fromJson(data) as T;
    }
    if (t == _iy0kuuda.PlayerScore) {
      return _iy0kuuda.PlayerScore.fromJson(data) as T;
    }
    if (t == _ieflxecy.Room) {
      return _ieflxecy.Room.fromJson(data) as T;
    }
    if (t == _iruib8ha.RoomEnded) {
      return _iruib8ha.RoomEnded.fromJson(data) as T;
    }
    if (t == _irqiw4zg.RoomErrorCode) {
      return _irqiw4zg.RoomErrorCode.fromJson(data) as T;
    }
    if (t == _iruib8ha.RoomSnapshot) {
      return _iruib8ha.RoomSnapshot.fromJson(data) as T;
    }
    if (t == _iruib8ha.RoundScored) {
      return _iruib8ha.RoundScored.fromJson(data) as T;
    }
    if (t == _iruib8ha.StrokeBatchApplied) {
      return _iruib8ha.StrokeBatchApplied.fromJson(data) as T;
    }
    if (t == _iruib8ha.StrokeUndone) {
      return _iruib8ha.StrokeUndone.fromJson(data) as T;
    }
    if (t == _iruib8ha.TimerSync) {
      return _iruib8ha.TimerSync.fromJson(data) as T;
    }
    if (t == _iruib8ha.SoloGalleryReady) {
      return _iruib8ha.SoloGalleryReady.fromJson(data) as T;
    }
    if (t == _iruib8ha.SoloScoringStarted) {
      return _iruib8ha.SoloScoringStarted.fromJson(data) as T;
    }
    if (t == _izjkwir9.RoomException) {
      return _izjkwir9.RoomException.fromJson(data) as T;
    }
    if (t == _ih14k0ra.RoomPhase) {
      return _ih14k0ra.RoomPhase.fromJson(data) as T;
    }
    if (t == _izjhgoj0.RoomSession) {
      return _izjhgoj0.RoomSession.fromJson(data) as T;
    }
    if (t == _ikbnicmm.RoundResult) {
      return _ikbnicmm.RoundResult.fromJson(data) as T;
    }
    if (t == _ifi3w8te.SoloGalleryEntry) {
      return _ifi3w8te.SoloGalleryEntry.fromJson(data) as T;
    }
    if (t == _idfitil7.StrokeBatchInput) {
      return _idfitil7.StrokeBatchInput.fromJson(data) as T;
    }
    if (t == _ik9dwtyt.StrokePoint) {
      return _ik9dwtyt.StrokePoint.fromJson(data) as T;
    }
    if (t == _i3xak7f5.StrokeTool) {
      return _i3xak7f5.StrokeTool.fromJson(data) as T;
    }
    if (t == _isc.getType<_iruib8ha.CanvasCleared?>()) {
      return (data != null ? _iruib8ha.CanvasCleared.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iuy645aa.CanvasStroke?>()) {
      return (data != null ? _iuy645aa.CanvasStroke.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_iruib8ha.GameEnded?>()) {
      return (data != null ? _iruib8ha.GameEnded.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_idsugxt8.GameMode?>()) {
      return (data != null ? _idsugxt8.GameMode.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_iruib8ha.GameStarted?>()) {
      return (data != null ? _iruib8ha.GameStarted.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_iruib8ha.HostChanged?>()) {
      return (data != null ? _iruib8ha.HostChanged.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_iruib8ha.ModeChanged?>()) {
      return (data != null ? _iruib8ha.ModeChanged.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_i5llsg4c.PickAndGuessStage?>()) {
      return (data != null ? _i5llsg4c.PickAndGuessStage.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iju03hql.PickAndGuessTurn?>()) {
      return (data != null ? _iju03hql.PickAndGuessTurn.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iruib8ha.PickChoiceStarted?>()) {
      return (data != null ? _iruib8ha.PickChoiceStarted.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iruib8ha.PickCyclesChanged?>()) {
      return (data != null ? _iruib8ha.PickCyclesChanged.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iruib8ha.PickGameEnded?>()) {
      return (data != null ? _iruib8ha.PickGameEnded.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iruib8ha.PickGuessCorrect?>()) {
      return (data != null ? _iruib8ha.PickGuessCorrect.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iruib8ha.PickGuessWrong?>()) {
      return (data != null ? _iruib8ha.PickGuessWrong.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_ipti87kk.PickRoundEndReason?>()) {
      return (data != null ? _ipti87kk.PickRoundEndReason.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iruib8ha.PickRoundEnded?>()) {
      return (data != null ? _iruib8ha.PickRoundEnded.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iruib8ha.PickWordChosen?>()) {
      return (data != null ? _iruib8ha.PickWordChosen.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_imuqra0a.Player?>()) {
      return (data != null ? _imuqra0a.Player.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_iruib8ha.PlayerJoined?>()) {
      return (data != null ? _iruib8ha.PlayerJoined.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_iruib8ha.PlayerKicked?>()) {
      return (data != null ? _iruib8ha.PlayerKicked.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_iruib8ha.PlayerLeft?>()) {
      return (data != null ? _iruib8ha.PlayerLeft.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_iy0kuuda.PlayerScore?>()) {
      return (data != null ? _iy0kuuda.PlayerScore.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_ieflxecy.Room?>()) {
      return (data != null ? _ieflxecy.Room.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_iruib8ha.RoomEnded?>()) {
      return (data != null ? _iruib8ha.RoomEnded.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_irqiw4zg.RoomErrorCode?>()) {
      return (data != null ? _irqiw4zg.RoomErrorCode.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iruib8ha.RoomSnapshot?>()) {
      return (data != null ? _iruib8ha.RoomSnapshot.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_iruib8ha.RoundScored?>()) {
      return (data != null ? _iruib8ha.RoundScored.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_iruib8ha.StrokeBatchApplied?>()) {
      return (data != null ? _iruib8ha.StrokeBatchApplied.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iruib8ha.StrokeUndone?>()) {
      return (data != null ? _iruib8ha.StrokeUndone.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_iruib8ha.TimerSync?>()) {
      return (data != null ? _iruib8ha.TimerSync.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_iruib8ha.SoloGalleryReady?>()) {
      return (data != null ? _iruib8ha.SoloGalleryReady.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iruib8ha.SoloScoringStarted?>()) {
      return (data != null ? _iruib8ha.SoloScoringStarted.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_izjkwir9.RoomException?>()) {
      return (data != null ? _izjkwir9.RoomException.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_ih14k0ra.RoomPhase?>()) {
      return (data != null ? _ih14k0ra.RoomPhase.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_izjhgoj0.RoomSession?>()) {
      return (data != null ? _izjhgoj0.RoomSession.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_ikbnicmm.RoundResult?>()) {
      return (data != null ? _ikbnicmm.RoundResult.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_ifi3w8te.SoloGalleryEntry?>()) {
      return (data != null ? _ifi3w8te.SoloGalleryEntry.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_idfitil7.StrokeBatchInput?>()) {
      return (data != null ? _idfitil7.StrokeBatchInput.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_ik9dwtyt.StrokePoint?>()) {
      return (data != null ? _ik9dwtyt.StrokePoint.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_i3xak7f5.StrokeTool?>()) {
      return (data != null ? _i3xak7f5.StrokeTool.fromJson(data) : null) as T;
    }
    if (t == List<_ik9dwtyt.StrokePoint>) {
      return (data as List)
              .map((e) => deserialize<_ik9dwtyt.StrokePoint>(e))
              .toList()
          as T;
    }
    if (t == List<_isc.UuidValue>) {
      return (data as List).map((e) => deserialize<_isc.UuidValue>(e)).toList()
          as T;
    }
    if (t == List<_iy0kuuda.PlayerScore>) {
      return (data as List)
              .map((e) => deserialize<_iy0kuuda.PlayerScore>(e))
              .toList()
          as T;
    }
    if (t == List<_imuqra0a.Player>) {
      return (data as List)
              .map((e) => deserialize<_imuqra0a.Player>(e))
              .toList()
          as T;
    }
    if (t == List<_iuy645aa.CanvasStroke>) {
      return (data as List)
              .map((e) => deserialize<_iuy645aa.CanvasStroke>(e))
              .toList()
          as T;
    }
    if (t == List<_ifi3w8te.SoloGalleryEntry>) {
      return (data as List)
              .map((e) => deserialize<_ifi3w8te.SoloGalleryEntry>(e))
              .toList()
          as T;
    }
    if (t == List<String>) {
      return (data as List).map((e) => deserialize<String>(e)).toList() as T;
    }
    if (t == List<String>) {
      return (data as List).map((e) => deserialize<String>(e)).toList() as T;
    }
    return super.deserialize<T>(data, t);
  }

  static String? getClassNameForType(Type type) {
    return switch (type) {
      _iruib8ha.CanvasCleared => 'CanvasCleared',
      _iuy645aa.CanvasStroke => 'CanvasStroke',
      _iruib8ha.GameEnded => 'GameEnded',
      _idsugxt8.GameMode => 'GameMode',
      _iruib8ha.GameStarted => 'GameStarted',
      _iruib8ha.HostChanged => 'HostChanged',
      _iruib8ha.ModeChanged => 'ModeChanged',
      _i5llsg4c.PickAndGuessStage => 'PickAndGuessStage',
      _iju03hql.PickAndGuessTurn => 'PickAndGuessTurn',
      _iruib8ha.PickChoiceStarted => 'PickChoiceStarted',
      _iruib8ha.PickCyclesChanged => 'PickCyclesChanged',
      _iruib8ha.PickGameEnded => 'PickGameEnded',
      _iruib8ha.PickGuessCorrect => 'PickGuessCorrect',
      _iruib8ha.PickGuessWrong => 'PickGuessWrong',
      _ipti87kk.PickRoundEndReason => 'PickRoundEndReason',
      _iruib8ha.PickRoundEnded => 'PickRoundEnded',
      _iruib8ha.PickWordChosen => 'PickWordChosen',
      _imuqra0a.Player => 'Player',
      _iruib8ha.PlayerJoined => 'PlayerJoined',
      _iruib8ha.PlayerKicked => 'PlayerKicked',
      _iruib8ha.PlayerLeft => 'PlayerLeft',
      _iy0kuuda.PlayerScore => 'PlayerScore',
      _ieflxecy.Room => 'Room',
      _iruib8ha.RoomEnded => 'RoomEnded',
      _irqiw4zg.RoomErrorCode => 'RoomErrorCode',
      _iruib8ha.RoomSnapshot => 'RoomSnapshot',
      _iruib8ha.RoundScored => 'RoundScored',
      _iruib8ha.StrokeBatchApplied => 'StrokeBatchApplied',
      _iruib8ha.StrokeUndone => 'StrokeUndone',
      _iruib8ha.TimerSync => 'TimerSync',
      _iruib8ha.SoloGalleryReady => 'SoloGalleryReady',
      _iruib8ha.SoloScoringStarted => 'SoloScoringStarted',
      _izjkwir9.RoomException => 'RoomException',
      _ih14k0ra.RoomPhase => 'RoomPhase',
      _izjhgoj0.RoomSession => 'RoomSession',
      _ikbnicmm.RoundResult => 'RoundResult',
      _ifi3w8te.SoloGalleryEntry => 'SoloGalleryEntry',
      _idfitil7.StrokeBatchInput => 'StrokeBatchInput',
      _ik9dwtyt.StrokePoint => 'StrokePoint',
      _i3xak7f5.StrokeTool => 'StrokeTool',
      _ => null,
    };
  }

  @override
  String? getClassNameForObject(Object? data) {
    String? className = super.getClassNameForObject(data);
    if (className != null) return className;

    if (data is Map<String, dynamic> && data['__className__'] is String) {
      return (data['__className__'] as String).replaceFirst(
        'togetherdraw.',
        '',
      );
    }

    switch (data) {
      case _iruib8ha.CanvasCleared():
        return 'CanvasCleared';
      case _iuy645aa.CanvasStroke():
        return 'CanvasStroke';
      case _iruib8ha.GameEnded():
        return 'GameEnded';
      case _idsugxt8.GameMode():
        return 'GameMode';
      case _iruib8ha.GameStarted():
        return 'GameStarted';
      case _iruib8ha.HostChanged():
        return 'HostChanged';
      case _iruib8ha.ModeChanged():
        return 'ModeChanged';
      case _i5llsg4c.PickAndGuessStage():
        return 'PickAndGuessStage';
      case _iju03hql.PickAndGuessTurn():
        return 'PickAndGuessTurn';
      case _iruib8ha.PickChoiceStarted():
        return 'PickChoiceStarted';
      case _iruib8ha.PickCyclesChanged():
        return 'PickCyclesChanged';
      case _iruib8ha.PickGameEnded():
        return 'PickGameEnded';
      case _iruib8ha.PickGuessCorrect():
        return 'PickGuessCorrect';
      case _iruib8ha.PickGuessWrong():
        return 'PickGuessWrong';
      case _ipti87kk.PickRoundEndReason():
        return 'PickRoundEndReason';
      case _iruib8ha.PickRoundEnded():
        return 'PickRoundEnded';
      case _iruib8ha.PickWordChosen():
        return 'PickWordChosen';
      case _imuqra0a.Player():
        return 'Player';
      case _iruib8ha.PlayerJoined():
        return 'PlayerJoined';
      case _iruib8ha.PlayerKicked():
        return 'PlayerKicked';
      case _iruib8ha.PlayerLeft():
        return 'PlayerLeft';
      case _iy0kuuda.PlayerScore():
        return 'PlayerScore';
      case _ieflxecy.Room():
        return 'Room';
      case _iruib8ha.RoomEnded():
        return 'RoomEnded';
      case _irqiw4zg.RoomErrorCode():
        return 'RoomErrorCode';
      case _iruib8ha.RoomSnapshot():
        return 'RoomSnapshot';
      case _iruib8ha.RoundScored():
        return 'RoundScored';
      case _iruib8ha.StrokeBatchApplied():
        return 'StrokeBatchApplied';
      case _iruib8ha.StrokeUndone():
        return 'StrokeUndone';
      case _iruib8ha.TimerSync():
        return 'TimerSync';
      case _iruib8ha.SoloGalleryReady():
        return 'SoloGalleryReady';
      case _iruib8ha.SoloScoringStarted():
        return 'SoloScoringStarted';
      case _izjkwir9.RoomException():
        return 'RoomException';
      case _ih14k0ra.RoomPhase():
        return 'RoomPhase';
      case _izjhgoj0.RoomSession():
        return 'RoomSession';
      case _ikbnicmm.RoundResult():
        return 'RoundResult';
      case _ifi3w8te.SoloGalleryEntry():
        return 'SoloGalleryEntry';
      case _idfitil7.StrokeBatchInput():
        return 'StrokeBatchInput';
      case _ik9dwtyt.StrokePoint():
        return 'StrokePoint';
      case _i3xak7f5.StrokeTool():
        return 'StrokeTool';
    }
    return null;
  }

  @override
  dynamic deserializeByClassName(Map<String, dynamic> data) {
    var dataClassName = data['className'];
    if (dataClassName is! String) {
      return super.deserializeByClassName(data);
    }
    if (dataClassName == 'CanvasCleared') {
      return deserialize<_iruib8ha.CanvasCleared>(data['data']);
    }
    if (dataClassName == 'CanvasStroke') {
      return deserialize<_iuy645aa.CanvasStroke>(data['data']);
    }
    if (dataClassName == 'GameEnded') {
      return deserialize<_iruib8ha.GameEnded>(data['data']);
    }
    if (dataClassName == 'GameMode') {
      return deserialize<_idsugxt8.GameMode>(data['data']);
    }
    if (dataClassName == 'GameStarted') {
      return deserialize<_iruib8ha.GameStarted>(data['data']);
    }
    if (dataClassName == 'HostChanged') {
      return deserialize<_iruib8ha.HostChanged>(data['data']);
    }
    if (dataClassName == 'ModeChanged') {
      return deserialize<_iruib8ha.ModeChanged>(data['data']);
    }
    if (dataClassName == 'PickAndGuessStage') {
      return deserialize<_i5llsg4c.PickAndGuessStage>(data['data']);
    }
    if (dataClassName == 'PickAndGuessTurn') {
      return deserialize<_iju03hql.PickAndGuessTurn>(data['data']);
    }
    if (dataClassName == 'PickChoiceStarted') {
      return deserialize<_iruib8ha.PickChoiceStarted>(data['data']);
    }
    if (dataClassName == 'PickCyclesChanged') {
      return deserialize<_iruib8ha.PickCyclesChanged>(data['data']);
    }
    if (dataClassName == 'PickGameEnded') {
      return deserialize<_iruib8ha.PickGameEnded>(data['data']);
    }
    if (dataClassName == 'PickGuessCorrect') {
      return deserialize<_iruib8ha.PickGuessCorrect>(data['data']);
    }
    if (dataClassName == 'PickGuessWrong') {
      return deserialize<_iruib8ha.PickGuessWrong>(data['data']);
    }
    if (dataClassName == 'PickRoundEndReason') {
      return deserialize<_ipti87kk.PickRoundEndReason>(data['data']);
    }
    if (dataClassName == 'PickRoundEnded') {
      return deserialize<_iruib8ha.PickRoundEnded>(data['data']);
    }
    if (dataClassName == 'PickWordChosen') {
      return deserialize<_iruib8ha.PickWordChosen>(data['data']);
    }
    if (dataClassName == 'Player') {
      return deserialize<_imuqra0a.Player>(data['data']);
    }
    if (dataClassName == 'PlayerJoined') {
      return deserialize<_iruib8ha.PlayerJoined>(data['data']);
    }
    if (dataClassName == 'PlayerKicked') {
      return deserialize<_iruib8ha.PlayerKicked>(data['data']);
    }
    if (dataClassName == 'PlayerLeft') {
      return deserialize<_iruib8ha.PlayerLeft>(data['data']);
    }
    if (dataClassName == 'PlayerScore') {
      return deserialize<_iy0kuuda.PlayerScore>(data['data']);
    }
    if (dataClassName == 'Room') {
      return deserialize<_ieflxecy.Room>(data['data']);
    }
    if (dataClassName == 'RoomEnded') {
      return deserialize<_iruib8ha.RoomEnded>(data['data']);
    }
    if (dataClassName == 'RoomErrorCode') {
      return deserialize<_irqiw4zg.RoomErrorCode>(data['data']);
    }
    if (dataClassName == 'RoomSnapshot') {
      return deserialize<_iruib8ha.RoomSnapshot>(data['data']);
    }
    if (dataClassName == 'RoundScored') {
      return deserialize<_iruib8ha.RoundScored>(data['data']);
    }
    if (dataClassName == 'StrokeBatchApplied') {
      return deserialize<_iruib8ha.StrokeBatchApplied>(data['data']);
    }
    if (dataClassName == 'StrokeUndone') {
      return deserialize<_iruib8ha.StrokeUndone>(data['data']);
    }
    if (dataClassName == 'TimerSync') {
      return deserialize<_iruib8ha.TimerSync>(data['data']);
    }
    if (dataClassName == 'SoloGalleryReady') {
      return deserialize<_iruib8ha.SoloGalleryReady>(data['data']);
    }
    if (dataClassName == 'SoloScoringStarted') {
      return deserialize<_iruib8ha.SoloScoringStarted>(data['data']);
    }
    if (dataClassName == 'RoomException') {
      return deserialize<_izjkwir9.RoomException>(data['data']);
    }
    if (dataClassName == 'RoomPhase') {
      return deserialize<_ih14k0ra.RoomPhase>(data['data']);
    }
    if (dataClassName == 'RoomSession') {
      return deserialize<_izjhgoj0.RoomSession>(data['data']);
    }
    if (dataClassName == 'RoundResult') {
      return deserialize<_ikbnicmm.RoundResult>(data['data']);
    }
    if (dataClassName == 'SoloGalleryEntry') {
      return deserialize<_ifi3w8te.SoloGalleryEntry>(data['data']);
    }
    if (dataClassName == 'StrokeBatchInput') {
      return deserialize<_idfitil7.StrokeBatchInput>(data['data']);
    }
    if (dataClassName == 'StrokePoint') {
      return deserialize<_ik9dwtyt.StrokePoint>(data['data']);
    }
    if (dataClassName == 'StrokeTool') {
      return deserialize<_i3xak7f5.StrokeTool>(data['data']);
    }
    return super.deserializeByClassName(data);
  }

  @override
  String getModuleName() => 'togetherdraw';

  /// Maps any `Record`s known to this [Protocol] to their JSON representation
  ///
  /// Throws in case the record type is not known.
  ///
  /// This method will return `null` (only) for `null` inputs.
  Map<String, dynamic>? mapRecordToJson(Record? record) {
    if (record == null) {
      return null;
    }
    throw Exception('Unsupported record type ${record.runtimeType}');
  }
}
