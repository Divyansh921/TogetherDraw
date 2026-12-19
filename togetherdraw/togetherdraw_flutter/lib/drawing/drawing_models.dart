import 'dart:ui' show Color, Offset;

import 'package:flutter/foundation.dart';

/// Tool used for a stroke.
enum DrawingTool {
  /// Draws with the selected color.
  pen,

  /// Erases by painting the canvas background color.
  eraser,
}

/// Who is allowed to clear the canvas.
enum CanvasClearPolicy {
  /// Mode 1 (shared canvas): only the host may clear.
  hostOnly,

  /// Mode 2 (solo canvas): each player may clear their own canvas.
  selfOnly,
}

/// A point in logical canvas space where both axes are normalized to `0..1`.
///
/// Normalized coordinates make a stroke independent of the physical size of
/// the canvas: the same [x]/[y] maps to the same relative position on every
/// phone and at every export resolution.
@immutable
class NormalizedPoint {
  const NormalizedPoint(this.x, this.y)
    : assert(x >= 0 && x <= 1),
      assert(y >= 0 && y <= 1);

  /// Converts a pointer position local to a square canvas of side
  /// [canvasSide] (in logical pixels) into a normalized point.
  ///
  /// Positions outside the canvas (for example a drag that leaves the surface)
  /// are clamped to the edges so coordinates always stay in `0..1`. When the
  /// canvas has no size yet, `(0, 0)` is returned.
  factory NormalizedPoint.fromLocal(Offset localPosition, double canvasSide) {
    if (canvasSide <= 0) return const NormalizedPoint(0, 0);
    return NormalizedPoint(
      (localPosition.dx / canvasSide).clamp(0.0, 1.0),
      (localPosition.dy / canvasSide).clamp(0.0, 1.0),
    );
  }

  final double x;
  final double y;

  /// Converts this normalized point back to logical pixels for a square canvas
  /// of side [canvasSide].
  Offset toLocal(double canvasSide) => Offset(x * canvasSide, y * canvasSide);

  @override
  bool operator ==(Object other) =>
      other is NormalizedPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'NormalizedPoint($x, $y)';
}

/// One stroke in normalized canvas coordinates.
///
/// [points] are always the raw pointer samples; smoothing is applied only when
/// rendering, never to the points sent to callbacks or the server.
class DrawingStroke {
  DrawingStroke({
    required this.id,
    required this.tool,
    required this.color,
    required this.width,
    required this.points,
  });

  final String id;
  final DrawingTool tool;
  final Color color;

  /// Stroke width as a fraction of the canvas side (for example `0.016`).
  final double width;

  /// Raw points in drawing order, normalized to `0..1`.
  final List<NormalizedPoint> points;
}

/// A batch of points for one stroke, produced at most once per batch interval
/// and containing at most `maxPointsPerBatch` points.
@immutable
class StrokeBatch {
  const StrokeBatch({
    required this.strokeId,
    required this.tool,
    required this.color,
    required this.width,
    required this.points,
    required this.isFirst,
    required this.isFinal,
  });

  final String strokeId;
  final DrawingTool tool;
  final Color color;

  /// Stroke width as a fraction of the canvas side.
  final double width;

  /// Raw points added since the previous batch, in order. Never more than
  /// `maxPointsPerBatch`; empty only on an end-only final batch when every
  /// point was already sent.
  final List<NormalizedPoint> points;

  /// True on the first batch of a stroke.
  final bool isFirst;

  /// True on the last batch of a stroke (pointer up or cancel).
  final bool isFinal;

  @override
  String toString() =>
      'StrokeBatch($strokeId, ${points.length} points, '
      'first: $isFirst, final: $isFinal)';
}

/// Result of rendering the canvas to a PNG.
@immutable
class DrawingExport {
  const DrawingExport({
    required this.bytes,
    required this.width,
    required this.height,
  });

  /// PNG-encoded image bytes.
  final Uint8List bytes;

  /// Width of the exported image in pixels (never more than 512).
  final int width;

  /// Height of the exported image in pixels (never more than 512).
  final int height;
}
