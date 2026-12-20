import 'dart:async';
import 'dart:math' as math;

// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:togetherdraw_client/togetherdraw_client.dart'
    show CanvasStroke, StrokeTool;

import '../drawing/canvas_config.dart';
import '../drawing/canvas_painter.dart';
import '../drawing/drawing_models.dart';
import 'player_palette.dart';

/// Server-authoritative drawing surface for the shared canvas (Mode 1).
///
/// It never commits strokes locally. Instead it renders [strokes] exactly in
/// the order the server assigned and, while the local player draws, overlays
/// their own live stroke in [tintColor]. Raw points leave the widget only
/// through [onStrokeBatch]; the server assigns author, tint, stroke order and
/// the final verdict on undo/clear. The live stroke stays visible until the
/// server echoes an updated [strokes] list (or input is frozen).
class SharedCanvas extends StatefulWidget {
  const SharedCanvas({
    super.key,
    required this.strokes,
    required this.tintColor,
    required this.isPlaying,
    this.config = DrawingCanvasConfig.defaults,
    this.canUndo = false,
    this.canClear = false,
    this.onStrokeBatch,
    this.onUndo,
    this.onClear,
  });

  /// Committed strokes in server order. Strokes carry their author and
  /// server-assigned tint index.
  final List<CanvasStroke> strokes;

  /// Pen color for the local player, derived from the server-assigned tint.
  final Color tintColor;

  /// Drawing, undo and clear are only enabled while the round is playing.
  final bool isPlaying;

  final DrawingCanvasConfig config;

  /// Whether this player has an own stroke the server could undo.
  final bool canUndo;

  /// Whether the local player may request a clear (host with strokes).
  final bool canClear;

  /// Called with batches of raw normalized points for the stroke being drawn.
  final ValueChanged<StrokeBatch>? onStrokeBatch;

  /// Called when the player taps Undo. The server removes the stroke and
  /// broadcasts `StrokeUndone`.
  final VoidCallback? onUndo;

  /// Called when the host taps Clear. The server clears and broadcasts
  /// `CanvasCleared`.
  final VoidCallback? onClear;

  static const Key surfaceKey = ValueKey<String>('sharedCanvas.surface');
  static const Key penKey = ValueKey<String>('sharedCanvas.tool.pen');
  static const Key eraserKey = ValueKey<String>('sharedCanvas.tool.eraser');
  static const Key undoKey = ValueKey<String>('sharedCanvas.action.undo');
  static const Key clearKey = ValueKey<String>('sharedCanvas.action.clear');

  static Key brushKey(int index) =>
      ValueKey<String>('sharedCanvas.brush.$index');

  @override
  State<SharedCanvas> createState() => _SharedCanvasState();
}

class _SharedCanvasState extends State<SharedCanvas> {
  static const double _surfaceGap = 8;
  static const double _toolbarHeight = 44;

  static const List<String> _brushLabels = [
    'Small brush',
    'Medium brush',
    'Large brush',
  ];
  static const List<double> _brushDotSizes = [8, 13, 18];

  late final LiveStrokeState _liveStroke;
  late final LiveStrokePainter _livePainter;

  DrawingTool _tool = DrawingTool.pen;
  int _brushIndex = 1;
  int _strokeCounter = 0;
  int? _activePointer;
  _LocalStroke? _active;
  bool _awaitingEcho = false;
  final List<NormalizedPoint> _pendingBatch = [];
  Timer? _batchTimer;
  double _canvasSide = 0;

  @override
  void initState() {
    super.initState();
    assert(widget.config.brushWidths.length == 3);
    assert(widget.config.brushWidths.isNotEmpty);
    assert(widget.config.batchInterval > Duration.zero);
    assert(widget.config.maxPointsPerBatch > 0);
    _liveStroke = LiveStrokeState();
    _livePainter = LiveStrokePainter(liveStroke: _liveStroke);
  }

  @override
  void didUpdateWidget(covariant SharedCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isPlaying) {
      // Deadline reached or round closed: freeze immediately and drop any
      // stroke still under a finger.
      _abortActive();
      if (_awaitingEcho) {
        _awaitingEcho = false;
        _liveStroke.clear();
      }
      return;
    }
    if (!identical(oldWidget.strokes, widget.strokes) &&
        _awaitingEcho &&
        _active == null) {
      // The server echoed the finished stroke into the committed list.
      _awaitingEcho = false;
      _liveStroke.clear();
    }
  }

  @override
  void dispose() {
    _batchTimer?.cancel();
    _batchTimer = null;
    _active = null;
    _liveStroke.dispose();
    super.dispose();
  }

  void _abortActive() {
    _batchTimer?.cancel();
    _batchTimer = null;
    _pendingBatch.clear();
    _active = null;
    _activePointer = null;
    if (_liveStroke.stroke != null) _liveStroke.clear();
  }

  // ---------------------------------------------------------------------------
  // Pointer input and batching
  // ---------------------------------------------------------------------------

  void _onPointerDown(PointerDownEvent event) {
    if (!widget.isPlaying || _activePointer != null || _canvasSide <= 0) {
      return;
    }
    _activePointer = event.pointer;
    final point = NormalizedPoint.fromLocal(event.localPosition, _canvasSide);
    final stroke = DrawingStroke(
      id: 'local-${DateTime.now().microsecondsSinceEpoch}-${++_strokeCounter}',
      tool: _tool,
      color: widget.tintColor,
      width: widget.config.brushWidths[_brushIndex],
      points: <NormalizedPoint>[point],
    );
    final active = _LocalStroke(stroke);
    _active = active;
    _awaitingEcho = false;
    _pendingBatch.add(point);
    _liveStroke.begin(stroke);
    _batchTimer?.cancel();
    _batchTimer = Timer.periodic(widget.config.batchInterval, (_) {
      _flushPending(active, isFinal: false);
    });
    setState(() {});
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (event.pointer != _activePointer || _active == null) return;
    _appendPoint(event.localPosition);
  }

  void _onPointerUp(PointerUpEvent event) {
    if (event.pointer != _activePointer || _active == null) return;
    _appendPoint(event.localPosition);
    _finishActiveStroke();
  }

  void _onPointerCancel(PointerCancelEvent event) {
    if (event.pointer != _activePointer || _active == null) return;
    _finishActiveStroke();
  }

  void _appendPoint(Offset localPosition) {
    final active = _active;
    if (active == null) return;
    final point = NormalizedPoint.fromLocal(localPosition, _canvasSide);
    if (active.stroke.points.last == point) return;
    active.stroke.points.add(point);
    _pendingBatch.add(point);
    _liveStroke.update();
  }

  void _finishActiveStroke() {
    final active = _active;
    if (active == null) {
      _activePointer = null;
      return;
    }
    _batchTimer?.cancel();
    _batchTimer = null;
    _active = null;
    _activePointer = null;

    final emitted = _flushPending(active, isFinal: true);
    _pendingBatch.clear();
    if (emitted && widget.onStrokeBatch != null) {
      // Keep painting the local stroke until the server's echo arrives.
      _awaitingEcho = true;
    } else {
      _awaitingEcho = false;
      _liveStroke.clear();
    }
    if (mounted) setState(() {});
  }

  /// Sends pending points for [active] as batches of at most
  /// `maxPointsPerBatch`, marking the last emitted batch final when [isFinal].
  /// Returns whether at least one batch was emitted.
  bool _flushPending(_LocalStroke active, {required bool isFinal}) {
    if (!identical(_active, active) && !isFinal) return false;
    if (!widget.isPlaying && !isFinal) return false;
    final maxPoints = widget.config.maxPointsPerBatch;
    var emitted = false;

    if (_pendingBatch.isEmpty) {
      if (isFinal) {
        widget.onStrokeBatch?.call(
          _batchFor(active, const <NormalizedPoint>[], isFinal: true),
        );
        active.firstBatchSent = true;
        emitted = true;
      }
      return emitted;
    }

    while (_pendingBatch.isNotEmpty) {
      final take = math.min(maxPoints, _pendingBatch.length);
      final chunk = List<NormalizedPoint>.unmodifiable(
        _pendingBatch.take(take),
      );
      _pendingBatch.removeRange(0, take);
      final isLast = isFinal && _pendingBatch.isEmpty;
      widget.onStrokeBatch?.call(_batchFor(active, chunk, isFinal: isLast));
      active.firstBatchSent = true;
      emitted = true;
    }
    return emitted;
  }

  StrokeBatch _batchFor(
    _LocalStroke active,
    List<NormalizedPoint> points, {
    required bool isFinal,
  }) {
    final stroke = active.stroke;
    return StrokeBatch(
      strokeId: stroke.id,
      tool: stroke.tool,
      color: stroke.color,
      width: stroke.width,
      points: points,
      isFirst: !active.firstBatchSent,
      isFinal: isFinal,
    );
  }

  // ---------------------------------------------------------------------------
  // Tools (requests only; the server owns the outcome)
  // ---------------------------------------------------------------------------

  void _selectTool(DrawingTool tool) {
    if (!widget.isPlaying || _tool == tool) return;
    setState(() => _tool = tool);
  }

  void _selectBrush(int index) {
    if (!widget.isPlaying || _brushIndex == index) return;
    setState(() => _brushIndex = index);
  }

  bool get _actionsEnabled =>
      widget.isPlaying && _active == null && !_awaitingEcho;

  void _undo() {
    if (!_actionsEnabled || !widget.canUndo) return;
    widget.onUndo?.call();
  }

  void _clear() {
    if (!_actionsEnabled || !widget.canClear) return;
    widget.onClear?.call();
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 400.0;
        final heightBudget = constraints.maxHeight.isFinite
            ? constraints.maxHeight - _surfaceGap - _toolbarHeight
            : maxWidth;
        final side = math.max(0.0, math.min(maxWidth, heightBudget));
        _canvasSide = side;

        return Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox.square(dimension: side, child: _buildSurface(side)),
            const SizedBox(height: _surfaceGap),
            _buildToolbar(context),
          ],
        );
      },
    );
  }

  Widget _buildSurface(double side) {
    return RepaintBoundary(
      key: SharedCanvas.surfaceKey,
      child: ClipRect(
        child: ColoredBox(
          color: canvasBackgroundColor,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _onPointerDown,
            onPointerMove: _onPointerMove,
            onPointerUp: _onPointerUp,
            onPointerCancel: _onPointerCancel,
            child: Stack(
              fit: StackFit.expand,
              children: [
                RepaintBoundary(
                  child: CustomPaint(
                    size: Size.square(side),
                    isComplex: true,
                    willChange: false,
                    painter: _ServerStrokesPainter(widget.strokes),
                  ),
                ),
                RepaintBoundary(
                  child: CustomPaint(
                    size: Size.square(side),
                    isComplex: false,
                    willChange: true,
                    painter: _livePainter,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildToolbar(BuildContext context) {
    final config = widget.config;
    final playing = widget.isPlaying;
    final actionsEnabled = _actionsEnabled;
    return Material(
      type: MaterialType.transparency,
      child: SizedBox(
        height: _toolbarHeight,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ToolButton(
                key: SharedCanvas.penKey,
                icon: Icons.edit,
                label: 'Pen',
                selected: _tool == DrawingTool.pen,
                onPressed: playing ? () => _selectTool(DrawingTool.pen) : null,
              ),
              _ToolButton(
                key: SharedCanvas.eraserKey,
                icon: Icons.auto_fix_normal,
                label: 'Eraser',
                selected: _tool == DrawingTool.eraser,
                onPressed: playing
                    ? () => _selectTool(DrawingTool.eraser)
                    : null,
              ),
              const SizedBox(width: 6),
              for (var i = 0; i < config.brushWidths.length; i++)
                _BrushSizeButton(
                  key: SharedCanvas.brushKey(i),
                  label: _brushLabels[i],
                  dotSize: _brushDotSizes[i],
                  selected: _brushIndex == i,
                  onTap: playing ? () => _selectBrush(i) : null,
                ),
              const SizedBox(width: 6),
              _ToolButton(
                key: SharedCanvas.undoKey,
                icon: Icons.undo,
                label: 'Undo',
                selected: false,
                onPressed: actionsEnabled && widget.canUndo ? _undo : null,
              ),
              _ToolButton(
                key: SharedCanvas.clearKey,
                icon: Icons.delete_outline,
                label: 'Clear',
                selected: false,
                onPressed: actionsEnabled && widget.canClear ? _clear : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LocalStroke {
  _LocalStroke(this.stroke);

  final DrawingStroke stroke;
  bool firstBatchSent = false;
}

/// Paints the server-ordered committed strokes with each author's tint.
class _ServerStrokesPainter extends CustomPainter {
  _ServerStrokesPainter(this.strokes);

  final List<CanvasStroke> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height);
    for (final stroke in strokes) {
      paintStroke(canvas, _toDrawingStroke(stroke), side);
    }
  }

  @override
  bool shouldRepaint(covariant _ServerStrokesPainter oldDelegate) =>
      !identical(oldDelegate.strokes, strokes);
}

DrawingStroke _toDrawingStroke(CanvasStroke stroke) => DrawingStroke(
  id: stroke.strokeId,
  tool: stroke.tool == StrokeTool.eraser ? DrawingTool.eraser : DrawingTool.pen,
  color: playerTintColor(stroke.tintIndex),
  width: stroke.width,
  points: [
    for (final point in stroke.points)
      NormalizedPoint(
        point.x.clamp(0.0, 1.0).toDouble(),
        point.y.clamp(0.0, 1.0).toDouble(),
      ),
  ],
);

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = onPressed != null;
    final foreground = !enabled
        ? scheme.onSurface.withValues(alpha: 0.38)
        : selected
        ? scheme.onPrimaryContainer
        : scheme.onSurfaceVariant;

    return Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      label: label,
      child: SizedBox.square(
        dimension: 36,
        child: Material(
          color: selected ? scheme.primaryContainer : Colors.transparent,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onPressed,
            child: Icon(icon, size: 20, color: foreground),
          ),
        ),
      ),
    );
  }
}

class _BrushSizeButton extends StatelessWidget {
  const _BrushSizeButton({
    super.key,
    required this.label,
    required this.dotSize,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final double dotSize;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = onTap != null;
    final dotColor = !enabled
        ? scheme.onSurface.withValues(alpha: 0.38)
        : selected
        ? scheme.onPrimaryContainer
        : scheme.onSurfaceVariant;
    return Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 32,
          height: 36,
          child: Center(
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: selected ? scheme.primaryContainer : Colors.transparent,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Container(
                  width: dotSize,
                  height: dotSize,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
