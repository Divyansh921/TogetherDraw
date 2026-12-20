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
import 'stroke_point.dart' as _ik9dwtyt;
import 'stroke_tool.dart' as _i3xak7f5;

/// One server-ordered stroke on the shared canvas.
abstract class CanvasStroke
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  CanvasStroke._({
    required this.strokeId,
    required this.playerId,
    required this.tintIndex,
    required this.tool,
    required this.width,
    required this.points,
  });

  factory CanvasStroke({
    required String strokeId,
    required _isc.UuidValue playerId,
    required int tintIndex,
    required _i3xak7f5.StrokeTool tool,
    required double width,
    required List<_ik9dwtyt.StrokePoint> points,
  }) = _CanvasStrokeImpl;

  factory CanvasStroke.fromJson(Map<String, dynamic> jsonSerialization) {
    return CanvasStroke(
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
    );
  }

  /// Server-assigned id, unique within the round.
  String strokeId;

  /// Player who drew the stroke, derived from the player token on the server.
  _isc.UuidValue playerId;

  /// Index into the shared player tint palette, assigned by the server.
  int tintIndex;

  _i3xak7f5.StrokeTool tool;

  /// Brush width as a fraction of the canvas side.
  double width;

  /// Raw points in drawing order, normalized to 0..1.
  List<_ik9dwtyt.StrokePoint> points;

  /// Returns a shallow copy of this [CanvasStroke]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  CanvasStroke copyWith({
    String? strokeId,
    _isc.UuidValue? playerId,
    int? tintIndex,
    _i3xak7f5.StrokeTool? tool,
    double? width,
    List<_ik9dwtyt.StrokePoint>? points,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'CanvasStroke',
      'strokeId': strokeId,
      'playerId': playerId.toJson(),
      'tintIndex': tintIndex,
      'tool': tool.toJson(),
      'width': width,
      'points': points.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'CanvasStroke',
      'strokeId': strokeId,
      'playerId': playerId.toJson(),
      'tintIndex': tintIndex,
      'tool': tool.toJson(),
      'width': width,
      'points': points.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _CanvasStrokeImpl extends CanvasStroke {
  _CanvasStrokeImpl({
    required String strokeId,
    required _isc.UuidValue playerId,
    required int tintIndex,
    required _i3xak7f5.StrokeTool tool,
    required double width,
    required List<_ik9dwtyt.StrokePoint> points,
  }) : super._(
         strokeId: strokeId,
         playerId: playerId,
         tintIndex: tintIndex,
         tool: tool,
         width: width,
         points: points,
       );

  /// Returns a shallow copy of this [CanvasStroke]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  CanvasStroke copyWith({
    String? strokeId,
    _isc.UuidValue? playerId,
    int? tintIndex,
    _i3xak7f5.StrokeTool? tool,
    double? width,
    List<_ik9dwtyt.StrokePoint>? points,
  }) {
    return CanvasStroke(
      strokeId: strokeId ?? this.strokeId,
      playerId: playerId ?? this.playerId,
      tintIndex: tintIndex ?? this.tintIndex,
      tool: tool ?? this.tool,
      width: width ?? this.width,
      points: points ?? this.points.map((e0) => e0.copyWith()).toList(),
    );
  }
}
