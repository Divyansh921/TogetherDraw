// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:togetherdraw/drawing/canvas_config.dart';
import 'package:togetherdraw/drawing/drawing_canvas.dart';

const _canvasKey = DrawingCanvas.surfaceKey;

Future<void> _draw(
  WidgetTester tester,
  List<Offset> normalizedPoints,
) async {
  final topLeft = tester.getTopLeft(find.byKey(_canvasKey));
  final side = tester.getSize(find.byKey(_canvasKey)).width;
  Offset global(Offset p) => topLeft + Offset(p.dx * side, p.dy * side);
  final gesture = await tester.startGesture(global(normalizedPoints.first));
  for (final point in normalizedPoints.skip(1)) {
    await gesture.moveTo(global(point));
  }
  await gesture.up();
  await tester.pump();
}

Future<void> _select(WidgetTester tester, Key key) async {
  await tester.tap(find.byKey(key));
  await tester.pump();
}

void main() {
  testWidgets(
    'DrawingCanvas golden: pen colors, brush sizes, curves and eraser',
    (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            backgroundColor: const Color(0xFFECEFF1),
            body: Center(
              child: SizedBox(
                width: 400,
                height: 500,
                child: DrawingCanvas(config: DrawingCanvasConfig.defaults),
              ),
            ),
          ),
        ),
      );

      // Red, large brush: a smooth wave that makes the quadratic curves visible.
      await _select(tester, DrawingCanvas.colorKey(1));
      await _select(tester, DrawingCanvas.brushKey(2));
      await _draw(tester, const [
        Offset(0.12, 0.30),
        Offset(0.22, 0.20),
        Offset(0.34, 0.32),
        Offset(0.46, 0.22),
        Offset(0.58, 0.36),
        Offset(0.70, 0.24),
        Offset(0.84, 0.34),
      ]);

      // Blue, medium brush: a second curve crossing the first.
      await _select(tester, DrawingCanvas.colorKey(4));
      await _select(tester, DrawingCanvas.brushKey(1));
      await _draw(tester, const [
        Offset(0.20, 0.62),
        Offset(0.35, 0.48),
        Offset(0.48, 0.62),
        Offset(0.62, 0.50),
        Offset(0.78, 0.66),
      ]);

      // Green, small brush: a short diagonal.
      await _select(tester, DrawingCanvas.colorKey(3));
      await _select(tester, DrawingCanvas.brushKey(0));
      await _draw(tester, const [
        Offset(0.18, 0.80),
        Offset(0.34, 0.86),
        Offset(0.52, 0.78),
        Offset(0.70, 0.86),
      ]);

      // Black dot from a tap.
      await _select(tester, DrawingCanvas.colorKey(0));
      await _select(tester, DrawingCanvas.brushKey(1));
      await _draw(tester, const [Offset(0.84, 0.80)]);

      // Orange, then eraser cut through both curves.
      await _select(tester, DrawingCanvas.colorKey(2));
      await _select(tester, DrawingCanvas.brushKey(2));
      await _draw(tester, const [
        Offset(0.12, 0.72),
        Offset(0.30, 0.70),
      ]);
      await _select(tester, DrawingCanvas.eraserKey);
      await _draw(tester, const [
        Offset(0.30, 0.24),
        Offset(0.34, 0.38),
        Offset(0.38, 0.54),
        Offset(0.42, 0.70),
      ]);

      await expectLater(
        find.byKey(_canvasKey),
        matchesGoldenFile('goldens/drawing_canvas.png'),
      );
    },
  );
}
