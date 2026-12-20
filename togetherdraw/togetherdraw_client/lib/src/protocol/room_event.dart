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
import 'package:togetherdraw_client/src/protocol/protocol.dart' as _ig07gvvq;
import 'canvas_stroke.dart' as _iuy645aa;
import 'game_mode.dart' as _idsugxt8;
import 'pick_and_guess_turn.dart' as _iju03hql;
import 'pick_round_end_reason.dart' as _ipti87kk;
import 'player.dart' as _imuqra0a;
import 'player_score.dart' as _iy0kuuda;
import 'protocol.dart' as _il2as5qe;
import 'room.dart' as _ieflxecy;
import 'round_result.dart' as _ikbnicmm;
import 'solo_gallery_entry.dart' as _ifi3w8te;
import 'stroke_point.dart' as _ik9dwtyt;
import 'stroke_tool.dart' as _i3xak7f5;
part 'canvas_cleared.dart';
part 'game_ended.dart';
part 'game_started.dart';
part 'host_changed.dart';
part 'mode_changed.dart';
part 'player_joined.dart';
part 'player_kicked.dart';
part 'player_left.dart';
part 'room_ended.dart';
part 'room_snapshot.dart';
part 'round_scored.dart';
part 'stroke_batch_applied.dart';
part 'stroke_undone.dart';
part 'timer_sync.dart';
part 'solo_gallery_ready.dart';
part 'solo_scoring_started.dart';
part 'pick_choice_started.dart';
part 'pick_word_chosen.dart';
part 'pick_guess_wrong.dart';
part 'pick_guess_correct.dart';
part 'pick_cycles_changed.dart';
part 'pick_game_ended.dart';
part 'pick_round_ended.dart';

sealed class RoomEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  RoomEvent({required this.seq});

  int seq;

  /// Returns a shallow copy of this [RoomEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  RoomEvent copyWith({int? seq});
}

class _Undefined {}

class _UndefinedRoomSnapshot$result extends _isc.UndefinedSentinel
    implements _ikbnicmm.RoundResult {
  const _UndefinedRoomSnapshot$result();
}
