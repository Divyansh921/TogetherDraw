import 'dart:typed_data';
import 'dart:ui' as ui;

// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:togetherdraw/drawing/canvas_config.dart';
import 'package:togetherdraw/drawing/drawing_canvas.dart';
import 'package:togetherdraw/drawing/drawing_models.dart';

const _canvasKey = DrawingCanvas.surfaceKey;

Future<void> _pumpCanvas(
  WidgetTester tester, {
  DrawingCanvasConfig config = DrawingCanvasConfig.defaults,
  CanvasClearPolicy clearPolicy = CanvasClearPolicy.hostOnly,
  bool isHost = false,
  DrawingCanvasController? controller,
  ValueChanged<StrokeBatch>? onStrokeBatch,
  ValueChanged<String>? onUndo,
  ValueChanged<CanvasClearPolicy>? onClear,
  Size size = const Size(400, 500),
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: DrawingCanvas(
              config: config,
              clearPolicy: clearPolicy,
              isHost: isHost,
              controller: controller,
              onStrokeBatch: onStrokeBatch,
              onUndo: onUndo,
              onClear: onClear,
            ),
          ),
        ),
      ),
    ),
  );
}

Offset _canvasGlobal(WidgetTester tester, Offset normalized) {
  final topLeft = tester.getTopLeft(find.byKey(_canvasKey));
  final side = tester.getSize(find.byKey(_canvasKey)).width;
  return topLeft + Offset(normalized.dx * side, normalized.dy * side);
}

/// Draws a stroke through normalized points and lifts the finger.
Future<void> _draw(
  WidgetTester tester,
  List<Offset> normalizedPoints,
) async {
  final gesture = await tester.startGesture(
    _canvasGlobal(tester, normalizedPoints.first),
  );
  for (final point in normalizedPoints.skip(1)) {
    await gesture.moveTo(_canvasGlobal(tester, point));
  }
  await gesture.up();
  await tester.pump();
}

Future<void> _tapKey(WidgetTester tester, Key key) async {
  await tester.tap(find.byKey(key));
  await tester.pump();
}

Future<_DecodedPng> _decodePng(WidgetTester tester, Uint8List bytes) async {
  final decoded = await tester.runAsync(() async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final result = (
      width: image.width,
      height: image.height,
      rgba: data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    image.dispose();
    codec.dispose();
    return result;
  });
  return _DecodedPng(decoded!.width, decoded.height, decoded.rgba);
}

class _DecodedPng {
  _DecodedPng(this.width, this.height, this.rgba);

  final int width;
  final int height;
  final Uint8List rgba;

  (int, int, int, int) pixelAt(int x, int y) {
    final offset = (y * width + x) * 4;
    return (rgba[offset], rgba[offset + 1], rgba[offset + 2], rgba[offset + 3]);
  }
}

Future<DrawingExport> _export(
  WidgetTester tester,
  DrawingCanvasController controller, {
  int? maxDimension,
}) async {
  final result = await tester.runAsync(
    () => controller.exportPng(maxDimension: maxDimension),
  );
  return result!;
}

void main() {
  group('layout', () {
    testWidgets('keeps a 1:1 canvas letterboxed inside a non-square area', (
      tester,
    ) async {
      // Available height after the toolbar + gap is 400 - 8 - 76 = 316.
      await _pumpCanvas(tester, size: const Size(500, 400));

      final surface = find.byKey(_canvasKey);
      expect(tester.getSize(surface), const Size(316, 316));

      final boxTopLeft = tester.getTopLeft(find.byType(DrawingCanvas));
      final topLeft = tester.getTopLeft(surface) - boxTopLeft;
      // Centered horizontally in the 500 px wide area.
      expect(topLeft.dx, closeTo((500 - 316) / 2, 1e-9));
      // Top of the content fills the available height.
      expect(topLeft.dy, closeTo(0, 1e-9));
    });

    testWidgets('limits the square by width when the area is wide and short', (
      tester,
    ) async {
      // Height budget after toolbar is 500 - 8 - 76 = 416, so width wins.
      await _pumpCanvas(tester, size: const Size(300, 500));
      expect(tester.getSize(find.byKey(_canvasKey)), const Size(300, 300));
      final boxTopLeft = tester.getTopLeft(find.byType(DrawingCanvas));
      final topLeft = tester.getTopLeft(find.byKey(_canvasKey)) - boxTopLeft;
      expect(topLeft.dx, closeTo(0, 1e-9));
    });
  });

  group('point batching', () {
    testWidgets(
      'flushes raw points every 50 ms in chunks of at most 20 and emits an end-only final batch when nothing is pending',
      (tester) async {
        final batches = <StrokeBatch>[];
        var undoCount = 0;
        await _pumpCanvas(
          tester,
          onStrokeBatch: batches.add,
          onUndo: (_) => undoCount++,
        );
        final surface = find.byKey(_canvasKey);
        final topLeft = tester.getTopLeft(surface);
        final side = tester.getSize(surface).width;
        final start = topLeft + Offset(side * 0.5, side * 0.5);

        final gesture = await tester.startGesture(start);
        // 25 moves arrive in a burst; they must not be sent one per event.
        for (var i = 0; i < 25; i++) {
          await gesture.moveBy(const Offset(4, 2));
        }
        expect(batches, isEmpty, reason: 'no batch before the 50 ms interval');
        expect(undoCount, 0);

        await tester.pump(const Duration(milliseconds: 49));
        expect(batches, isEmpty);

        await tester.pump(const Duration(milliseconds: 1));
        // 1 down point + 25 move points = 26 pending -> 20 + 6.
        expect(batches, hasLength(2));
        expect(batches[0].points, hasLength(20));
        expect(batches[0].isFirst, isTrue);
        expect(batches[0].isFinal, isFalse);
        expect(batches[1].points, hasLength(6));
        expect(batches[1].isFirst, isFalse);
        expect(batches[1].isFinal, isFalse);
        expect(batches[0].strokeId, batches[1].strokeId);

        // Raw points only: the first point is the pointer-down position and
        // every move contributes exactly one raw sample (no curve points).
        const dx = 4 / 400;
        const dy = 2 / 400;
        final points = [...batches[0].points, ...batches[1].points];
        expect(points, hasLength(26));
        expect(points.first, const NormalizedPoint(0.5, 0.5));
        expect(points[1].x, closeTo(0.5 + dx, 1e-9));
        expect(points[1].y, closeTo(0.5 + dy, 1e-9));
        expect(points.last.x, closeTo(0.5 + 25 * dx, 1e-9));
        expect(points.last.y, closeTo(0.5 + 25 * dy, 1e-9));

        for (final batch in batches) {
          expect(batch.points.length, lessThanOrEqualTo(20));
          expect(batch.tool, DrawingTool.pen);
          expect(batch.color, DrawingCanvasConfig.defaultColors[0]);
          expect(batch.width, DrawingCanvasConfig.defaultBrushWidths[1]);
        }

        // Three more moves, then another interval.
        for (var i = 0; i < 3; i++) {
          await gesture.moveBy(const Offset(4, 2));
        }
        await tester.pump(const Duration(milliseconds: 50));
        expect(batches, hasLength(3));
        expect(batches[2].points, hasLength(3));
        expect(batches[2].isFirst, isFalse);
        expect(batches[2].isFinal, isFalse);

        // Lifting with nothing pending still signals the end of the stroke.
        await gesture.up();
        await tester.pump();
        expect(batches, hasLength(4));
        expect(batches[3].points, isEmpty);
        expect(batches[3].isFirst, isFalse);
        expect(batches[3].isFinal, isTrue);

        // The periodic timer is cancelled after pointer up.
        await tester.pump(const Duration(milliseconds: 200));
        expect(batches, hasLength(4));
      },
    );

    testWidgets('a quick tap is sent as one batch with isFirst and isFinal', (
      tester,
    ) async {
      final batches = <StrokeBatch>[];
      await _pumpCanvas(tester, onStrokeBatch: batches.add);

      final gesture = await tester.startGesture(
        _canvasGlobal(tester, const Offset(0.25, 0.75)),
      );
      await gesture.up();
      await tester.pump();

      expect(batches, hasLength(1));
      final batch = batches.single;
      expect(batch.points, [const NormalizedPoint(0.25, 0.75)]);
      expect(batch.isFirst, isTrue);
      expect(batch.isFinal, isTrue);
    });

    testWidgets('splits more than 20 raw points into separate messages', (
      tester,
    ) async {
      final batches = <StrokeBatch>[];
      await _pumpCanvas(tester, onStrokeBatch: batches.add);

      final gesture = await tester.startGesture(
        _canvasGlobal(tester, const Offset(0.1, 0.5)),
      );
      // 44 moves + down point = 45 points pending before pointer up.
      for (var i = 0; i < 44; i++) {
        await gesture.moveBy(const Offset(4, 1));
      }
      await gesture.up();
      await tester.pump();

      expect(batches.map((b) => b.points.length).toList(), [20, 20, 5]);
      expect(batches.map((b) => b.isFirst).toList(), [true, false, false]);
      expect(batches.map((b) => b.isFinal).toList(), [false, false, true]);
      for (final batch in batches) {
        expect(batch.points.length, lessThanOrEqualTo(20));
      }
      expect(
        batches.expand((b) => b.points).length,
        45,
      );
    });
  });

  group('tools', () {
    testWidgets(
      'pen, colors, brush sizes and eraser are reflected in batches',
      (
        tester,
      ) async {
        final batches = <StrokeBatch>[];
        await _pumpCanvas(
          tester,
          onStrokeBatch: batches.add,
          clearPolicy: CanvasClearPolicy.selfOnly,
        );

        // Default: pen, black, medium.
        await _draw(tester, const [Offset(0.2, 0.2), Offset(0.3, 0.3)]);
        expect(batches.last.tool, DrawingTool.pen);
        expect(batches.last.color, DrawingCanvasConfig.defaultColors[0]);
        expect(batches.last.width, DrawingCanvasConfig.defaultBrushWidths[1]);

        // Red + large brush.
        await _tapKey(tester, DrawingCanvas.colorKey(1));
        await _tapKey(tester, DrawingCanvas.brushKey(2));
        await _draw(tester, const [Offset(0.2, 0.4), Offset(0.3, 0.5)]);
        expect(batches.last.tool, DrawingTool.pen);
        expect(batches.last.color, DrawingCanvasConfig.defaultColors[1]);
        expect(batches.last.width, DrawingCanvasConfig.defaultBrushWidths[2]);

        // Eraser with small brush.
        await _tapKey(tester, DrawingCanvas.eraserKey);
        await _tapKey(tester, DrawingCanvas.brushKey(0));
        await _draw(tester, const [Offset(0.2, 0.6), Offset(0.3, 0.7)]);
        expect(batches.last.tool, DrawingTool.eraser);
        expect(batches.last.width, DrawingCanvasConfig.defaultBrushWidths[0]);

        // Picking a color switches back to the pen.
        await _tapKey(tester, DrawingCanvas.colorKey(4));
        await _draw(tester, const [Offset(0.2, 0.8), Offset(0.3, 0.9)]);
        expect(batches.last.tool, DrawingTool.pen);
        expect(batches.last.color, DrawingCanvasConfig.defaultColors[4]);

        // Explicit pen button switches back without changing color.
        await _tapKey(tester, DrawingCanvas.eraserKey);
        await _tapKey(tester, DrawingCanvas.penKey);
        await _draw(tester, const [Offset(0.6, 0.2), Offset(0.7, 0.3)]);
        expect(batches.last.tool, DrawingTool.pen);
        expect(batches.last.color, DrawingCanvasConfig.defaultColors[4]);
      },
    );

    testWidgets('undo removes only the last own stroke and reports its id', (
      tester,
    ) async {
      final batches = <StrokeBatch>[];
      final undone = <String>[];
      await _pumpCanvas(
        tester,
        onStrokeBatch: batches.add,
        onUndo: undone.add,
        clearPolicy: CanvasClearPolicy.selfOnly,
      );

      await _tapKey(tester, DrawingCanvas.undoKey);
      expect(undone, isEmpty, reason: 'nothing to undo yet');

      await _draw(tester, const [Offset(0.2, 0.2), Offset(0.3, 0.3)]);
      final firstId = batches.last.strokeId;
      await _draw(tester, const [Offset(0.5, 0.5), Offset(0.6, 0.6)]);
      final secondId = batches.last.strokeId;
      expect(secondId, isNot(firstId));

      await _tapKey(tester, DrawingCanvas.undoKey);
      expect(undone, [secondId]);

      await _tapKey(tester, DrawingCanvas.undoKey);
      expect(undone, [secondId, firstId]);

      await _tapKey(tester, DrawingCanvas.undoKey);
      expect(undone, [secondId, firstId], reason: 'no own strokes left');
    });

    testWidgets(
      'Mode 1 clear is disabled for guests and clears everything for the host',
      (tester) async {
        final cleared = <CanvasClearPolicy>[];
        final undone = <String>[];
        await _pumpCanvas(
          tester,
          clearPolicy: CanvasClearPolicy.hostOnly,
          isHost: false,
          onClear: cleared.add,
          onUndo: undone.add,
        );

        await _draw(tester, const [Offset(0.2, 0.2), Offset(0.4, 0.4)]);
        await _tapKey(tester, DrawingCanvas.clearKey);
        expect(cleared, isEmpty);
        // The stroke survived, so undo still has something to remove.
        await _tapKey(tester, DrawingCanvas.undoKey);
        expect(undone, hasLength(1));

        // Now the host, with two strokes.
        await _pumpCanvas(
          tester,
          clearPolicy: CanvasClearPolicy.hostOnly,
          isHost: true,
          onClear: cleared.add,
          onUndo: undone.add,
        );
        await _draw(tester, const [Offset(0.2, 0.2), Offset(0.4, 0.4)]);
        await _draw(tester, const [Offset(0.6, 0.2), Offset(0.8, 0.4)]);
        await _tapKey(tester, DrawingCanvas.clearKey);
        expect(cleared, [CanvasClearPolicy.hostOnly]);

        // Host clear removed every stroke and the undo history.
        await _tapKey(tester, DrawingCanvas.undoKey);
        expect(undone, hasLength(1));
        await _tapKey(tester, DrawingCanvas.clearKey);
        expect(cleared, hasLength(1), reason: 'canvas is already empty');
      },
    );

    testWidgets('Mode 2 clear lets any player clear their own canvas', (
      tester,
    ) async {
      final cleared = <CanvasClearPolicy>[];
      final undone = <String>[];
      await _pumpCanvas(
        tester,
        clearPolicy: CanvasClearPolicy.selfOnly,
        isHost: false,
        onClear: cleared.add,
        onUndo: undone.add,
      );

      await _draw(tester, const [Offset(0.2, 0.2), Offset(0.4, 0.4)]);
      await _tapKey(tester, DrawingCanvas.clearKey);
      expect(cleared, [CanvasClearPolicy.selfOnly]);

      await _tapKey(tester, DrawingCanvas.undoKey);
      expect(undone, isEmpty);
      await _tapKey(tester, DrawingCanvas.clearKey);
      expect(cleared, hasLength(1), reason: 'nothing left to clear');
    });
  });

  group('PNG export', () {
    testWidgets(
      'exports committed strokes at up to 512x512 and undo removes them from the image',
      (tester) async {
        final controller = DrawingCanvasController();
        expect(controller.isAttached, isFalse);
        expect(() => controller.exportPng(), throwsStateError);

        await _pumpCanvas(
          tester,
          controller: controller,
          clearPolicy: CanvasClearPolicy.selfOnly,
        );
        expect(controller.isAttached, isTrue);

        // Empty canvas exports an opaque white square.
        var export = await _export(tester, controller);
        expect(export.width, 512);
        expect(export.height, 512);
        expect(export.bytes.length, lessThanOrEqualTo(512 * 1024));
        expect(export.bytes.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
        var decoded = await _decodePng(tester, export.bytes);
        expect(decoded.width, 512);
        expect(decoded.height, 512);
        expect(decoded.pixelAt(256, 256), (255, 255, 255, 255));

        // Draw a thick red line across the center.
        await _tapKey(tester, DrawingCanvas.colorKey(1));
        await _tapKey(tester, DrawingCanvas.brushKey(2));
        await _draw(tester, const [
          Offset(0.2, 0.5),
          Offset(0.5, 0.5),
          Offset(0.8, 0.5),
        ]);

        export = await _export(tester, controller);
        expect(export.width, 512);
        expect(export.height, 512);
        decoded = await _decodePng(tester, export.bytes);
        final center = decoded.pixelAt(256, 256);
        expect(center.$1, greaterThan(150), reason: 'center should be red');
        expect(center.$2, lessThan(120));
        expect(center.$3, lessThan(120));
        expect(center.$4, 255);

        // Undo removes the stroke from the exported image.
        await _tapKey(tester, DrawingCanvas.undoKey);
        export = await _export(tester, controller);
        decoded = await _decodePng(tester, export.bytes);
        expect(decoded.pixelAt(256, 256), (255, 255, 255, 255));
      },
    );

    testWidgets(
      'honors the configured max dimension and maxDimension argument',
      (
        tester,
      ) async {
        final controller = DrawingCanvasController();
        await _pumpCanvas(
          tester,
          controller: controller,
          config: const DrawingCanvasConfig(exportMaxDimension: 256),
        );

        var export = await _export(tester, controller);
        expect(export.width, 256);
        expect(export.height, 256);

        export = await _export(tester, controller, maxDimension: 1024);
        expect(export.width, 256, reason: 'clamped to the configured maximum');

        export = await _export(tester, controller, maxDimension: 128);
        expect(export.width, 128);

        // Even with the largest config, 512 is the hard cap.
        await _pumpCanvas(tester, controller: controller);
        export = await _export(tester, controller, maxDimension: 1024);
        expect(export.width, 512);
        expect(export.height, 512);
      },
    );

    testWidgets('scales the PNG down until it fits the configured byte cap', (
      tester,
    ) async {
      final controller = DrawingCanvasController();
      const cap = 2048;
      await _pumpCanvas(
        tester,
        controller: controller,
        config: const DrawingCanvasConfig(maxPngBytes: cap),
        clearPolicy: CanvasClearPolicy.selfOnly,
      );

      // Dense multi-color scribbles so a 512x512 PNG exceeds the tiny cap.
      for (var stroke = 0; stroke < 6; stroke++) {
        await _tapKey(tester, DrawingCanvas.colorKey(stroke % 5));
        await _tapKey(tester, DrawingCanvas.brushKey(stroke % 3));
        final points = <Offset>[];
        for (var i = 0; i <= 30; i++) {
          final t = i / 30;
          points.add(
            Offset(
              0.05 + 0.9 * t,
              0.1 + 0.8 * ((i + stroke) % 2 == 0 ? t : 1 - t),
            ),
          );
        }
        await _draw(tester, points);
      }

      final export = await _export(tester, controller);
      expect(export.bytes.length, lessThanOrEqualTo(cap));
      expect(export.width, lessThan(512));
      expect(export.width, greaterThanOrEqualTo(1));
      expect(export.width, export.height);
      expect(export.bytes.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);

      final decoded = await _decodePng(tester, export.bytes);
      expect(decoded.width, export.width);
      expect(decoded.height, export.height);
    });

    testWidgets('cancels an in-progress stroke timer when disposed', (
      tester,
    ) async {
      final batches = <StrokeBatch>[];
      await _pumpCanvas(tester, onStrokeBatch: batches.add);

      final gesture = await tester.startGesture(
        _canvasGlobal(tester, const Offset(0.5, 0.5)),
      );
      await gesture.moveBy(const Offset(20, 20));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 200));
      // No final batch or timer callback fires after the widget is gone.
      expect(batches, isEmpty);
      await gesture.up();
      await tester.pump();
      expect(batches, isEmpty);
    });
  });
}
