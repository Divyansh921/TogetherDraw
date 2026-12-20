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

/// One raw pointer sample in normalized canvas coordinates (0..1 on both axes).
abstract class StrokePoint
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  StrokePoint._({
    required this.x,
    required this.y,
  });

  factory StrokePoint({
    required double x,
    required double y,
  }) = _StrokePointImpl;

  factory StrokePoint.fromJson(Map<String, dynamic> jsonSerialization) {
    return StrokePoint(
      x: (jsonSerialization['x'] as num).toDouble(),
      y: (jsonSerialization['y'] as num).toDouble(),
    );
  }

  double x;

  double y;

  /// Returns a shallow copy of this [StrokePoint]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  StrokePoint copyWith({
    double? x,
    double? y,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StrokePoint',
      'x': x,
      'y': y,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'StrokePoint',
      'x': x,
      'y': y,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _StrokePointImpl extends StrokePoint {
  _StrokePointImpl({
    required double x,
    required double y,
  }) : super._(
         x: x,
         y: y,
       );

  /// Returns a shallow copy of this [StrokePoint]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  StrokePoint copyWith({
    double? x,
    double? y,
  }) {
    return StrokePoint(
      x: x ?? this.x,
      y: y ?? this.y,
    );
  }
}
