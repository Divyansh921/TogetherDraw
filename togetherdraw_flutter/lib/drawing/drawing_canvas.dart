import 'dart:async';
import 'dart:math' as math;

// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'canvas_config.dart';
import 'canvas_painter.dart';
import 'drawing_models.dart';

/// Optional handle for actions that are not tied to a toolbar button, such as
/// exporting the canvas to PNG for scoring.
///
/// Attach it to a [DrawingCanvas] with [DrawingCanvas.controller]. Only one
/// canvas may be attached at a time.
class DrawingCanvasController {
  _DrawingCanvasState? _state;

  /// Whether a live [DrawingCanvas] is currently attached.
  bool get isAttached => _state != null;

  /// Renders the committed strokes to a PNG, at most 512x512 and never larger
  /// than `DrawingCanvasConfig.maxPngBytes`.
  ///
  /// [maxDimension] can request a smaller export; it is clamped to the
  /// config's `exportMaxDimension` (which is itself at most 512). If the
  /// encoded PNG exceeds the byte cap, the image is scaled down and re-encoded
  /// until it fits. The stroke currently under a finger is not included.
  Future<DrawingExport> exportPng({int? maxDimension}) {
    final state = _state;
    if (state == null) {
      throw StateError('DrawingCanvasController is not attached to a canvas.');
    }
    return state._exportPng(maxDimension: maxDimension);
  }

  void _attach(_DrawingCanvasState state) {
    assert(
      _state == null || identical(_state, state),
      'A DrawingCanvasController can only be attached to one canvas at a time.',
    );
    _state = state;
  }

  void _detach(_DrawingCanvasState state) {
    if (identical(_state, state)) _state = null;
  }
}

/// Reusable, network-free drawing surface.
///
/// The canvas is always a 1:1 square centered in the available space
/// (letterboxed) with a compact two-row tool palette underneath. Pointer
/// input is stored in normalized `0..1` coordinates and rendered with smooth
/// quadratic curves; only raw points leave the widget through [onStrokeBatch].
///
/// Rendering is split into two cached layers:
/// * committed strokes in a [RepaintBoundary] driven only by committed changes,
/// * the live stroke in its own [RepaintBoundary] repainted on each sample.
///
/// The widget never performs networking. It only reports:
/// * [onStrokeBatch] — batched raw points (every `batchInterval`, at most
///   `maxPointsPerBatch` per call), with `isFirst` / `isFinal` flags,
/// * [onUndo] — id of the player's own stroke that was undone,
/// * [onClear] — the clear policy that was applied.
class DrawingCanvas extends StatefulWidget {
  const DrawingCanvas({
    super.key,
    this.config = DrawingCanvasConfig.defaults,
    this.clearPolicy = CanvasClearPolicy.hostOnly,
    this.isHost = false,
    this.controller,
    this.onStrokeBatch,
    this.onUndo,
    this.onClear,
  });

  final DrawingCanvasConfig config;

  /// Mode 1 (shared canvas): [CanvasClearPolicy.hostOnly] (default) — only the
  /// host can clear. Mode 2 (solo canvas): [CanvasClearPolicy.selfOnly] — the
  /// player can clear their own strokes.
  final CanvasClearPolicy clearPolicy;

  /// Whether this player is the host. Only consulted for
  /// [CanvasClearPolicy.hostOnly].
  final bool isHost;

  final DrawingCanvasController? controller;

  /// Called with batches of raw normalized points for the stroke being drawn.
  final ValueChanged<StrokeBatch>? onStrokeBatch;

  /// Called with the id of this player's last stroke when it is undone.
  final ValueChanged<String>? onUndo;

  /// Called after the local clear with the policy that was applied.
  final ValueChanged<CanvasClearPolicy>? onClear;

  /// Key of the square surface (the [RepaintBoundary] captured by golden
  /// tests and hit by pointer input).
  static const Key surfaceKey = ValueKey<String>('drawing.surface');

  static const Key penKey = ValueKey<String>('drawing.tool.pen');
  static const Key eraserKey = ValueKey<String>('drawing.tool.eraser');
  static const Key undoKey = ValueKey<String>('drawing.action.undo');
  static const Key clearKey = ValueKey<String>('drawing.action.clear');

  static Key colorKey(int index) => ValueKey<String>('drawing.color.$index');
  static Key brushKey(int index) => ValueKey<String>('drawing.brush.$index');

  @override
  State<DrawingCanvas> createState() => _DrawingCanvasState();
}

class _DrawingCanvasState extends State<DrawingCanvas> {
  static const double _surfaceGap = 8;
  static const double _toolbarHeight = 76;

  static const List<String> _colorLabels = [
    'Black',
    'Red',
    'Orange',
    'Green',
    'Blue',
  ];
  static const List<String> _brushLabels = [
    'Small brush',
    'Medium brush',
    'Large brush',
  ];
  static const List<double> _brushDotSizes = [8, 13, 18];

  late final ValueNotifier<List<DrawingStroke>> _committed;
  late final LiveStrokeState _liveStroke;
  late final CommittedStrokesPainter _committedPainter;
  late final LiveStrokePainter _livePainter;

  final List<String> _ownStrokeIds = [];
  DrawingTool _tool = DrawingTool.pen;
  int _colorIndex = 0;
  int _brushIndex = 1;
  int _strokeCounter = 0;
  int? _activePointer;
  _ActiveStroke? _active;
  final List<NormalizedPoint> _pendingBatch = [];
  Timer? _batchTimer;
  double _canvasSide = 0;

  @override
  void initState() {
    super.initState();
    _assertValidConfig(widget.config);
    _committed = ValueNotifier<List<DrawingStroke>>(const <DrawingStroke>[]);
    _liveStroke = LiveStrokeState();
    _committedPainter = CommittedStrokesPainter(strokes: _committed);
    _livePainter = LiveStrokePainter(liveStroke: _liveStroke);
    widget.controller?._attach(this);
  }

  @override
  void didUpdateWidget(covariant DrawingCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    _assertValidConfig(widget.config);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller?._detach(this);
      widget.controller?._attach(this);
    }
  }

  @override
  void dispose() {
    _batchTimer?.cancel();
    _batchTimer = null;
    _active = null;
    widget.controller?._detach(this);
    _committed.dispose();
    _liveStroke.dispose();
    super.dispose();
  }

  void _assertValidConfig(DrawingCanvasConfig config) {
    assert(config.colors.length == 5, 'DrawingCanvas requires 5 colors.');
    assert(
      config.brushWidths.length == 3,
      'DrawingCanvas requires 3 brush sizes.',
    );
    assert(config.colors.isNotEmpty);
    assert(config.brushWidths.isNotEmpty);
    assert(config.batchInterval > Duration.zero);
    assert(config.maxPointsPerBatch > 0);
    assert(config.exportMaxDimension >= 1);
    assert(
      config.exportMaxDimension <= DrawingCanvasConfig.maxExportDimension,
      'Export dimension cannot exceed 512.',
    );
    assert(config.maxPngBytes > 0);
  }

  // ---------------------------------------------------------------------------
  // Pointer input and batching
  // ---------------------------------------------------------------------------

  void _onPointerDown(PointerDownEvent event) {
    if (_activePointer != null || _canvasSide <= 0) return;
    _activePointer = event.pointer;

    final point = NormalizedPoint.fromLocal(event.localPosition, _canvasSide);
    final stroke = DrawingStroke(
      id: 'local-${DateTime.now().microsecondsSinceEpoch}-${++_strokeCounter}',
      tool: _tool,
      color: widget.config.colors[_colorIndex],
      width: widget.config.brushWidths[_brushIndex],
      points: <NormalizedPoint>[point],
    );
    final active = _ActiveStroke(stroke);
    _active = active;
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

  /// Adds one raw pointer sample to the active stroke and its pending batch.
  /// Consecutive duplicate samples are ignored.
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
    _ownStrokeIds.add(active.stroke.id);
    _committed.value = List<DrawingStroke>.unmodifiable([
      ..._committed.value,
      active.stroke,
    ]);
    _liveStroke.clear();
    _flushPending(active, isFinal: true);
    _pendingBatch.clear();

    if (mounted) setState(() {});
  }

  /// Sends pending points for [active] as batches of at most
  /// `maxPointsPerBatch`. While the stroke is active this runs every
  /// `batchInterval`; on pointer up ([isFinal]) it runs once more and the last
  /// emitted batch is marked final. If nothing is pending on pointer up, an
  /// end-only final batch (no points) is emitted.
  void _flushPending(_ActiveStroke active, {required bool isFinal}) {
    if (!identical(_active, active) && !isFinal) return;
    final maxPoints = widget.config.maxPointsPerBatch;

    if (_pendingBatch.isEmpty) {
      if (isFinal) {
        widget.onStrokeBatch?.call(
          _batchFor(active, const <NormalizedPoint>[], isFinal: true),
        );
        active.firstBatchSent = true;
      }
      return;
    }

    while (_pendingBatch.isNotEmpty) {
      final take = math.min(maxPoints, _pendingBatch.length);
      final chunk = List<NormalizedPoint>.unmodifiable(
        _pendingBatch.take(take),
      );
      _pendingBatch.removeRange(0, take);
      final isLast = isFinal && _pendingBatch.isEmpty;
      final batch = _batchFor(active, chunk, isFinal: isLast);
      active.firstBatchSent = true;
      widget.onStrokeBatch?.call(batch);
    }
  }

  StrokeBatch _batchFor(
    _ActiveStroke active,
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
  // Tools
  // ---------------------------------------------------------------------------

  bool get _canUndo => _active == null && _ownStrokeIds.isNotEmpty;

  bool get _canClear {
    if (_active != null) return false;
    if (widget.clearPolicy == CanvasClearPolicy.hostOnly && !widget.isHost) {
      return false;
    }
    return widget.clearPolicy == CanvasClearPolicy.selfOnly
        ? _ownStrokeIds.isNotEmpty
        : _committed.value.isNotEmpty;
  }

  void _selectTool(DrawingTool tool) {
    if (_tool == tool) return;
    setState(() => _tool = tool);
  }

  void _selectColor(int index) {
    setState(() {
      _colorIndex = index;
      // Picking a color is a request to draw with it.
      _tool = DrawingTool.pen;
    });
  }

  void _selectBrush(int index) {
    if (_brushIndex == index) return;
    setState(() => _brushIndex = index);
  }

  /// Undoes this player's own last committed stroke, leaving any other
  /// strokes in place.
  void _undo() {
    if (!_canUndo) return;
    final id = _ownStrokeIds.removeLast();
    _committed.value = List<DrawingStroke>.unmodifiable([
      for (final stroke in _committed.value)
        if (stroke.id != id) stroke,
    ]);
    widget.onUndo?.call(id);
    setState(() {});
  }

  /// Clears according to [CanvasClearPolicy]: self only removes this player's
  /// own strokes, host only removes everything (and is enabled only for the
  /// host).
  void _clear() {
    if (!_canClear) return;
    if (widget.clearPolicy == CanvasClearPolicy.selfOnly) {
      final own = _ownStrokeIds.toSet();
      _committed.value = List<DrawingStroke>.unmodifiable([
        for (final stroke in _committed.value)
          if (!own.contains(stroke.id)) stroke,
      ]);
    } else {
      _committed.value = const <DrawingStroke>[];
    }
    _ownStrokeIds.clear();
    widget.onClear?.call(widget.clearPolicy);
    setState(() {});
  }

  // ---------------------------------------------------------------------------
  // PNG export
  // ---------------------------------------------------------------------------

  Future<DrawingExport> _exportPng({int? maxDimension}) async {
    final config = widget.config;
    final cap = config.exportMaxDimension.clamp(
      1,
      DrawingCanvasConfig.maxExportDimension,
    );
    var dimension = (maxDimension ?? cap).clamp(1, cap);
    final strokes = _committed.value;

    while (true) {
      final bytes = await encodeCanvasPng(
        strokes: strokes,
        dimension: dimension,
      );
      if (bytes.length <= config.maxPngBytes) {
        return DrawingExport(
          bytes: bytes,
          width: dimension,
          height: dimension,
        );
      }
      if (dimension <= 1) {
        throw StateError(
          'PNG export is ${bytes.length} bytes, above the configured cap of '
          '${config.maxPngBytes} bytes.',
        );
      }
      dimension = (dimension * 0.75).floor().clamp(1, dimension - 1);
    }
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
            SizedBox.square(
              dimension: side,
              child: _buildSurface(side),
            ),
            const SizedBox(height: _surfaceGap),
            _buildToolbar(context),
          ],
        );
      },
    );
  }

  Widget _buildSurface(double side) {
    return RepaintBoundary(
      key: DrawingCanvas.surfaceKey,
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
                // Committed layer: only repaints when strokes are committed,
                // undone, or cleared.
                RepaintBoundary(
                  child: CustomPaint(
                    size: Size.square(side),
                    isComplex: true,
                    willChange: false,
                    painter: _committedPainter,
                  ),
                ),
                // Live layer: repaints per pointer sample; isolated so the
                // committed layer above never repaints while drawing.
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
    return Material(
      type: MaterialType.transparency,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ToolButton(
                  key: DrawingCanvas.penKey,
                  icon: Icons.edit,
                  label: 'Pen',
                  selected: _tool == DrawingTool.pen,
                  onPressed: () => _selectTool(DrawingTool.pen),
                ),
                _ToolButton(
                  key: DrawingCanvas.eraserKey,
                  icon: Icons.auto_fix_normal,
                  label: 'Eraser',
                  selected: _tool == DrawingTool.eraser,
                  onPressed: () => _selectTool(DrawingTool.eraser),
                ),
                const SizedBox(width: 6),
                for (var i = 0; i < config.brushWidths.length; i++)
                  _BrushSizeButton(
                    key: DrawingCanvas.brushKey(i),
                    label: _brushLabels[i],
                    dotSize: _brushDotSizes[i],
                    selected: _brushIndex == i,
                    onTap: () => _selectBrush(i),
                  ),
                const SizedBox(width: 6),
                _ToolButton(
                  key: DrawingCanvas.undoKey,
                  icon: Icons.undo,
                  label: 'Undo',
                  selected: false,
                  onPressed: _canUndo ? _undo : null,
                ),
                _ToolButton(
                  key: DrawingCanvas.clearKey,
                  icon: Icons.delete_outline,
                  label: 'Clear',
                  selected: false,
                  onPressed: _canClear ? _clear : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < config.colors.length; i++)
                  _ColorSwatchButton(
                    key: DrawingCanvas.colorKey(i),
                    label: _colorLabels[i],
                    color: config.colors[i],
                    selected: _colorIndex == i,
                    onTap: () => _selectColor(i),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActiveStroke {
  _ActiveStroke(this.stroke);

  final DrawingStroke stroke;
  bool firstBatchSent = false;
}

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

class _ColorSwatchButton extends StatelessWidget {
  const _ColorSwatchButton({
    super.key,
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox.square(
          dimension: 36,
          child: Center(
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? scheme.primary : scheme.outlineVariant,
                  width: selected ? 3 : 1,
                ),
              ),
            ),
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
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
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
                    color: selected
                        ? scheme.onPrimaryContainer
                        : scheme.onSurfaceVariant,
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
