import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import 'drawing_models.dart';

/// Background color of the drawing surface and of exported PNGs.
const Color canvasBackgroundColor = Color(0xFFFFFFFF);

/// Builds a render-only smoothed path through the raw [points].
///
/// Each raw point drives a quadratic Bézier segment between the midpoints of
/// neighboring samples, which removes sharp polyline corners without changing
/// the points that are stored or sent. Coordinates are scaled from normalized
/// space (`0..1`) to a square canvas of side [canvasSide].
Path buildSmoothedStrokePath(List<NormalizedPoint> points, double canvasSide) {
  final path = Path();
  if (points.isEmpty) return path;

  final first = points.first.toLocal(canvasSide);
  path.moveTo(first.dx, first.dy);
  if (points.length == 1) return path;
  if (points.length == 2) {
    final last = points.last.toLocal(canvasSide);
    path.lineTo(last.dx, last.dy);
    return path;
  }

  for (var i = 1; i < points.length - 1; i++) {
    final control = points[i].toLocal(canvasSide);
    final next = points[i + 1].toLocal(canvasSide);
    final mid = Offset(
      (control.dx + next.dx) / 2,
      (control.dy + next.dy) / 2,
    );
    path.quadraticBezierTo(control.dx, control.dy, mid.dx, mid.dy);
  }
  final last = points.last.toLocal(canvasSide);
  path.lineTo(last.dx, last.dy);
  return path;
}

/// Paints one [stroke] onto [canvas] for a square canvas of side [canvasSide].
///
/// Eraser strokes paint with [canvasBackgroundColor] (the canvas is opaque
/// white paper), so erasing is order-dependent and undoing an eraser reveals
/// what was underneath. A single-point stroke renders as a round dot.
void paintStroke(Canvas canvas, DrawingStroke stroke, double canvasSide) {
  if (stroke.points.isEmpty || canvasSide <= 0) return;
  final color = stroke.tool == DrawingTool.eraser
      ? canvasBackgroundColor
      : stroke.color;
  final strokeWidth = stroke.width * canvasSide;
  if (strokeWidth <= 0) return;

  if (stroke.points.length == 1) {
    final dotPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawCircle(
      stroke.points.first.toLocal(canvasSide),
      strokeWidth / 2,
      dotPaint,
    );
    return;
  }

  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = strokeWidth
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true;
  canvas.drawPath(buildSmoothedStrokePath(stroke.points, canvasSide), paint);
}

/// Paints [strokes] in order onto a square canvas of side [canvasSide].
void paintStrokes(
  Canvas canvas,
  List<DrawingStroke> strokes,
  double canvasSide,
) {
  for (final stroke in strokes) {
    paintStroke(canvas, stroke, canvasSide);
  }
}

/// Renders [strokes] onto an opaque white square PNG of [dimension] pixels.
///
/// Uses the same painters and smooth curves as the on-screen canvas, so the
/// exported image matches what the players drew regardless of device size.
Future<Uint8List> encodeCanvasPng({
  required List<DrawingStroke> strokes,
  required int dimension,
}) async {
  if (dimension <= 0) {
    throw ArgumentError.value(dimension, 'dimension', 'Must be positive.');
  }
  final side = dimension.toDouble();
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, side, side),
    Paint()..color = canvasBackgroundColor,
  );
  paintStrokes(canvas, strokes, side);

  final picture = recorder.endRecording();
  try {
    final image = await picture.toImage(dimension, dimension);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) {
        throw StateError('Failed to encode the canvas as PNG.');
      }
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
  }
}

/// Paints committed strokes. Repaint is driven by [strokes] only, so live
/// drawing updates never repaint this layer (it is cached by its
/// [RepaintBoundary]).
class CommittedStrokesPainter extends CustomPainter {
  CommittedStrokesPainter({required this.strokes}) : super(repaint: strokes);

  final ValueListenable<List<DrawingStroke>> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    paintStrokes(
      canvas,
      strokes.value,
      math.min(size.width, size.height),
    );
  }

  @override
  bool shouldRepaint(covariant CommittedStrokesPainter oldDelegate) =>
      oldDelegate.strokes != strokes;
}

/// Mutable notifier for the in-progress stroke. Points are appended in place
/// and [update] repaints only the live stroke's [RepaintBoundary] layer.
class LiveStrokeState extends ChangeNotifier {
  DrawingStroke? _stroke;

  DrawingStroke? get stroke => _stroke;

  void begin(DrawingStroke stroke) {
    _stroke = stroke;
    notifyListeners();
  }

  void update() => notifyListeners();

  void clear() {
    _stroke = null;
    notifyListeners();
  }
}

/// Paints only the stroke currently under the finger.
class LiveStrokePainter extends CustomPainter {
  LiveStrokePainter({required this.liveStroke}) : super(repaint: liveStroke);

  final LiveStrokeState liveStroke;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = liveStroke.stroke;
    if (stroke == null) return;
    paintStroke(canvas, stroke, math.min(size.width, size.height));
  }

  @override
  bool shouldRepaint(covariant LiveStrokePainter oldDelegate) =>
      oldDelegate.liveStroke != liveStroke;
}
