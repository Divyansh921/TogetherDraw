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

/// A stroke batch accepted by the server, ordered by `seq`, and broadcast.
abstract class StrokeBatchApplied extends _il2as5qe.RoomEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  StrokeBatchApplied._({
    required super.seq,
    required this.strokeId,
    required this.playerId,
    required this.tintIndex,
    required this.tool,
    required this.width,
    required this.points,
    required this.isFirst,
    required this.isFinal,
  });

  factory StrokeBatchApplied({
    required int seq,
    required String strokeId,
    required _isc.UuidValue playerId,
    required int tintIndex,
    required _i3xak7f5.StrokeTool tool,
    required double width,
    required List<_ik9dwtyt.StrokePoint> points,
    required bool isFirst,
    required bool isFinal,
  }) = _StrokeBatchAppliedImpl;

  factory StrokeBatchApplied.fromJson(Map<String, dynamic> jsonSerialization) {
    return StrokeBatchApplied(
      seq: jsonSerialization['seq'] as int,
      strokeId: jsonSerialization['strokeId'] as String,
      playerId: _isc.UuidValueJsonExtension.fromJson(
        jsonSerialization['playerId'],
      ),
      tintIndex: jsonSerialization['tintIndex'] as int,
      tool: _i3xak7f5.StrokeTool.fromJson(
        (jsonSerialization['tool'] as String),
      ),
      width: (jsonSerialization['width'] as num).toDouble(),
      points: _ig07gvvq.Protocol().deserialize<List<_ik9dwtyt.StrokePoint>>(
        jsonSerialization['points'],
      ),
      isFirst: _isc.BoolJsonExtension.fromJson(jsonSerialization['isFirst']),
      isFinal: _isc.BoolJsonExtension.fromJson(jsonSerialization['isFinal']),
    );
  }

  String strokeId;

  _isc.UuidValue playerId;

  int tintIndex;

  _i3xak7f5.StrokeTool tool;

  double width;

  /// Only the new raw points carried by this batch.
  List<_ik9dwtyt.StrokePoint> points;

  bool isFirst;

  bool isFinal;

  /// Returns a shallow copy of this [StrokeBatchApplied]
  /// with some or all fields replaced by the given arguments.
  @override
  @_isc.useResult
  StrokeBatchApplied copyWith({
    int? seq,
    String? strokeId,
    _isc.UuidValue? playerId,
    int? tintIndex,
    _i3xak7f5.StrokeTool? tool,
    double? width,
    List<_ik9dwtyt.StrokePoint>? points,
    bool? isFirst,
    bool? isFinal,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StrokeBatchApplied',
      'seq': seq,
      'strokeId': strokeId,
      'playerId': playerId.toJson(),
      'tintIndex': tintIndex,
      'tool': tool.toJson(),
      'width': width,
      'points': points.toJson(valueToJson: (v) => v.toJson()),
      'isFirst': isFirst,
      'isFinal': isFinal,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'StrokeBatchApplied',
      'seq': seq,
      'strokeId': strokeId,
      'playerId': playerId.toJson(),
      'tintIndex': tintIndex,
      'tool': tool.toJson(),
      'width': width,
      'points': points.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'isFirst': isFirst,
      'isFinal': isFinal,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _StrokeBatchAppliedImpl extends StrokeBatchApplied {
  _StrokeBatchAppliedImpl({
    required int seq,
    required String strokeId,
    required _isc.UuidValue playerId,
    required int tintIndex,
    required _i3xak7f5.StrokeTool tool,
    required double width,
    required List<_ik9dwtyt.StrokePoint> points,
    required bool isFirst,
    required bool isFinal,
  }) : super._(
         seq: seq,
         strokeId: strokeId,
         playerId: playerId,
         tintIndex: tintIndex,
         tool: tool,
         width: width,
         points: points,
         isFirst: isFirst,
         isFinal: isFinal,
       );

  /// Returns a shallow copy of this [StrokeBatchApplied]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  StrokeBatchApplied copyWith({
    int? seq,
    String? strokeId,
    _isc.UuidValue? playerId,
    int? tintIndex,
    _i3xak7f5.StrokeTool? tool,
    double? width,
    List<_ik9dwtyt.StrokePoint>? points,
    bool? isFirst,
    bool? isFinal,
  }) {
    return StrokeBatchApplied(
      seq: seq ?? this.seq,
      strokeId: strokeId ?? this.strokeId,
      playerId: playerId ?? this.playerId,
      tintIndex: tintIndex ?? this.tintIndex,
      tool: tool ?? this.tool,
      width: width ?? this.width,
      points: points ?? this.points.map((e0) => e0.copyWith()).toList(),
      isFirst: isFirst ?? this.isFirst,
      isFinal: isFinal ?? this.isFinal,
    );
  }
}
