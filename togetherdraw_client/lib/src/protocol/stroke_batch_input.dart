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

/// A batched chunk of raw points for one stroke, sent by a client.
/// The server ignores any client color and always uses the player's tint.
abstract class StrokeBatchInput
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  StrokeBatchInput._({
    required this.strokeId,
    required this.tool,
    required this.width,
    required this.points,
    required this.isFirst,
    required this.isFinal,
  });

  factory StrokeBatchInput({
    required String strokeId,
    required _i3xak7f5.StrokeTool tool,
    required double width,
    required List<_ik9dwtyt.StrokePoint> points,
    required bool isFirst,
    required bool isFinal,
  }) = _StrokeBatchInputImpl;

  factory StrokeBatchInput.fromJson(Map<String, dynamic> jsonSerialization) {
    return StrokeBatchInput(
      strokeId: jsonSerialization['strokeId'] as String,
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

  /// Client-local stroke id, unique per player.
  String strokeId;

  _i3xak7f5.StrokeTool tool;

  /// Brush width as a fraction of the canvas side.
  double width;

  /// Raw points added by this batch, in order.
  List<_ik9dwtyt.StrokePoint> points;

  /// True on the first batch of the stroke.
  bool isFirst;

  /// True on the last batch of the stroke.
  bool isFinal;

  /// Returns a shallow copy of this [StrokeBatchInput]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  StrokeBatchInput copyWith({
    String? strokeId,
    _i3xak7f5.StrokeTool? tool,
    double? width,
    List<_ik9dwtyt.StrokePoint>? points,
    bool? isFirst,
    bool? isFinal,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StrokeBatchInput',
      'strokeId': strokeId,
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
      '__className__': 'StrokeBatchInput',
      'strokeId': strokeId,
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

class _StrokeBatchInputImpl extends StrokeBatchInput {
  _StrokeBatchInputImpl({
    required String strokeId,
    required _i3xak7f5.StrokeTool tool,
    required double width,
    required List<_ik9dwtyt.StrokePoint> points,
    required bool isFirst,
    required bool isFinal,
  }) : super._(
         strokeId: strokeId,
         tool: tool,
         width: width,
         points: points,
         isFirst: isFirst,
         isFinal: isFinal,
       );

  /// Returns a shallow copy of this [StrokeBatchInput]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  StrokeBatchInput copyWith({
    String? strokeId,
    _i3xak7f5.StrokeTool? tool,
    double? width,
    List<_ik9dwtyt.StrokePoint>? points,
    bool? isFirst,
    bool? isFinal,
  }) {
    return StrokeBatchInput(
      strokeId: strokeId ?? this.strokeId,
      tool: tool ?? this.tool,
      width: width ?? this.width,
      points: points ?? this.points.map((e0) => e0.copyWith()).toList(),
      isFirst: isFirst ?? this.isFirst,
      isFinal: isFinal ?? this.isFinal,
    );
  }
}
