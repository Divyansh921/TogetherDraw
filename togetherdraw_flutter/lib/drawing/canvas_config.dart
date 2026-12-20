import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';

/// Tunable values for [DrawingCanvas].
///
/// Defaults implement the drawing rules: 5 colors, 3 brush sizes, raw points
/// batched every 50 ms with at most 20 points per message, and PNG export
/// capped at 512x512 and [maxPngBytes].
@immutable
class DrawingCanvasConfig {
  const DrawingCanvasConfig({
    this.colors = defaultColors,
    this.brushWidths = defaultBrushWidths,
    this.batchInterval = const Duration(milliseconds: 50),
    this.maxPointsPerBatch = 20,
    this.exportMaxDimension = maxExportDimension,
    this.maxPngBytes = defaultMaxPngBytes,
  });

  /// Default configuration.
  static const DrawingCanvasConfig defaults = DrawingCanvasConfig();

  /// Hard upper bound for exported images in either dimension.
  static const int maxExportDimension = 512;

  /// Default byte cap for exported PNGs (256 KiB).
  static const int defaultMaxPngBytes = 256 * 1024;

  /// The five pen colors: black, red, orange, green, blue.
  static const List<Color> defaultColors = [
    Color(0xFF111111),
    Color(0xFFE53935),
    Color(0xFFFB8C00),
    Color(0xFF43A047),
    Color(0xFF1E88E5),
  ];

  /// The three brush widths as fractions of the canvas side.
  static const List<double> defaultBrushWidths = [0.008, 0.016, 0.032];

  /// Exactly five colors are offered by the toolbar.
  final List<Color> colors;

  /// Exactly three brush sizes are offered by the toolbar.
  final List<double> brushWidths;

  /// How often pending raw points are flushed as a batch while drawing.
  final Duration batchInterval;

  /// Maximum number of raw points in one [StrokeBatch].
  final int maxPointsPerBatch;

  /// Maximum export dimension in pixels. Clamped to [maxExportDimension].
  final int exportMaxDimension;

  /// Maximum allowed size of the exported PNG in bytes.
  final int maxPngBytes;
}
