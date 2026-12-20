import 'dart:async';
import 'dart:typed_data';

// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:togetherdraw_client/togetherdraw_client.dart';

import '../drawing/drawing_canvas.dart';
import '../drawing/drawing_models.dart';
import '../realtime/room_realtime_client.dart';
import 'mode1_game_screen.dart' show formatCountdown;

/// Mode 2 game screen: one shared word, a private local canvas per phone, and
/// a staggered gallery of every drawing with its server score.
///
/// Strokes never leave this widget. When the server's `GameEnded` arrives the
/// screen exports the local PNG once and uploads it inside the 5 s server
/// window. Everything else (word, timer, gallery order, scores, no
/// submission) is server-authoritative state from [client].
class Mode2GameScreen extends StatefulWidget {
  const Mode2GameScreen({super.key, required this.client});

  final RoomRealtimeClient client;

  static const Key startKey = ValueKey<String>('mode2.start');
  static const Key leaveKey = ValueKey<String>('mode2.leave');
  static const Key lobbyTextKey = ValueKey<String>('mode2.lobbyText');
  static const Key hostBadgeKey = ValueKey<String>('mode2.hostBadge');
  static const Key wordKey = ValueKey<String>('mode2.word');
  static const Key countdownKey = ValueKey<String>('mode2.countdown');
  static const Key uploadStatusKey = ValueKey<String>('mode2.uploadStatus');
  static const Key retryUploadKey = ValueKey<String>('mode2.retryUpload');
  static const Key scoringKey = ValueKey<String>('mode2.scoring');
  static const Key galleryKey = ValueKey<String>('mode2.gallery');
  static const Key closedKey = ValueKey<String>('mode2.closed');

  static Key galleryEntryKey(int index) =>
      ValueKey<String>('mode2.gallery.entry.$index');
  static Key galleryImageKey(int index) =>
      ValueKey<String>('mode2.gallery.image.$index');
  static Key galleryScoreKey(int index) =>
      ValueKey<String>('mode2.gallery.score.$index');
  static Key galleryNoSubmissionKey(int index) =>
      ValueKey<String>('mode2.gallery.noSubmission.$index');

  /// Delay between two gallery cards appearing, lowest score first.
  static const Duration revealInterval = Duration(milliseconds: 800);

  @override
  State<Mode2GameScreen> createState() => _Mode2GameScreenState();
}

class _Mode2GameScreenState extends State<Mode2GameScreen> {
  final DrawingCanvasController _canvasController = DrawingCanvasController();

  bool _uploadStarted = false;
  bool _uploading = false;
  bool _uploaded = false;
  Object? _uploadError;

  @override
  void initState() {
    super.initState();
    widget.client.addListener(_onClientChanged);
    widget.client.start();
  }

  @override
  void didUpdateWidget(covariant Mode2GameScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.client, widget.client)) {
      oldWidget.client.removeListener(_onClientChanged);
      widget.client.addListener(_onClientChanged);
      _resetUploadState();
      widget.client.start();
    }
  }

  @override
  void dispose() {
    widget.client.removeListener(_onClientChanged);
    super.dispose();
  }

  void _resetUploadState() {
    _uploadStarted = false;
    _uploading = false;
    _uploaded = false;
    _uploadError = null;
  }

  void _onClientChanged() {
    final client = widget.client;
    if (client.isSoloMode) {
      if (client.room?.phase == RoomPhase.playing) {
        if (_uploadStarted ||
            _uploading ||
            _uploaded ||
            _uploadError != null) {
          _resetUploadState();
        }
      } else if (client.isUploadWindowOpen && !_uploadStarted) {
        _uploadStarted = true;
        // Wait for the frame that shows the canvas, so its controller is
        // attached even when the upload window is entered via a snapshot.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !widget.client.isUploadWindowOpen) return;
          unawaited(_exportAndUpload());
        });
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _exportAndUpload() async {
    if (!mounted || _uploading || _uploaded) return;
    setState(() {
      _uploading = true;
      _uploadError = null;
    });
    try {
      if (!_canvasController.isAttached) {
        throw StateError('The drawing canvas is not attached.');
      }
      final DrawingExport export = await _canvasController.exportPng();
      await widget.client.submitSoloDrawing(ByteData.sublistView(export.bytes));
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _uploaded = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _uploadError = error;
      });
    }
  }

  Future<void> _runAction(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      final message = error is RoomException
          ? error.message
          : 'Something went wrong. Please try again.';
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.client,
      builder: (context, _) {
        final client = widget.client;
        final inRoom = client.room != null;
        return Scaffold(
          appBar: AppBar(
            title: const Text('TogetherDraw'),
            actions: [
              if (inRoom)
                IconButton(
                  key: Mode2GameScreen.leaveKey,
                  tooltip: 'Leave room',
                  icon: const Icon(Icons.logout),
                  onPressed: () => _runAction(client.leaveRoom),
                ),
            ],
          ),
          body: SafeArea(child: _buildBody(context, client)),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, RoomRealtimeClient client) {
    final room = client.room;
    if (room == null) return _buildNoRoom(context, client);

    if (room.phase == RoomPhase.lobby) {
      return _buildLobby(context, client);
    }

    if (client.hasGallery) {
      return _SoloGalleryView(
        entries: client.gallery,
        word: client.word,
        revealInterval: Mode2GameScreen.revealInterval,
      );
    }

    return _buildRound(context, client);
  }

  Widget _buildLobby(BuildContext context, RoomRealtimeClient client) {
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Room ${client.room?.code ?? ''}',
              style: textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              'Everyone gets the same word. Draw on your own phone; '
              'drawings stay private until the gallery.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            if (client.isHost) ...[
              Container(
                key: Mode2GameScreen.hostBadgeKey,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Host',
                  style: textTheme.labelMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: Mode2GameScreen.startKey,
                onPressed: () => _runAction(client.startGame),
                icon: const Icon(Icons.play_arrow),
                label: const Text('Start game'),
              ),
            ] else
              Text(
                'Waiting for the host to start…',
                key: Mode2GameScreen.lobbyTextKey,
                style: textTheme.bodyMedium,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildRound(BuildContext context, RoomRealtimeClient client) {
    final playing = client.room?.phase == RoomPhase.playing;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        if (client.status == RoomConnectionStatus.reconnecting)
          const LinearProgressIndicator(minHeight: 2),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  client.word ?? '',
                  key: Mode2GameScreen.wordKey,
                  style: textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                key: Mode2GameScreen.countdownKey,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  formatCountdown(client.remainingMs),
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
        if (!playing) _buildUploadStatus(context, client),
        Expanded(
          child: IgnorePointer(
            ignoring: !playing,
            child: Opacity(
              opacity: playing ? 1 : 0.45,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: DrawingCanvas(
                  controller: _canvasController,
                  clearPolicy: CanvasClearPolicy.selfOnly,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUploadStatus(BuildContext context, RoomRealtimeClient client) {
    final textTheme = Theme.of(context).textTheme;
    if (client.isSoloScoring) {
      return Padding(
        key: Mode2GameScreen.scoringKey,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 8),
            Text('Scoring drawings…', style: textTheme.titleSmall),
          ],
        ),
      );
    }

    final String status;
    if (_uploadError != null) {
      final error = _uploadError;
      status = error is RoomException
          ? 'Upload failed: ${error.message}'
          : 'Upload failed.';
    } else if (_uploaded) {
      status = 'Drawing uploaded. Waiting for others…';
    } else if (_uploading) {
      status = 'Uploading drawing…';
    } else {
      status = 'Preparing upload…';
    }

    return Padding(
      key: Mode2GameScreen.uploadStatusKey,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        children: [
          Text(
            'Upload window: ${formatCountdown(client.remainingMs)}',
            style: textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          Text(
            status,
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium,
          ),
          if (_uploadError != null && client.isUploadWindowOpen) ...[
            const SizedBox(height: 6),
            TextButton.icon(
              key: Mode2GameScreen.retryUploadKey,
              onPressed: () => unawaited(_exportAndUpload()),
              icon: const Icon(Icons.refresh),
              label: const Text('Retry upload'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNoRoom(BuildContext context, RoomRealtimeClient client) {
    final textTheme = Theme.of(context).textTheme;
    final String message;
    if (client.hasLeft) {
      message = 'You left the room.';
    } else if (client.status == RoomConnectionStatus.failed) {
      message = 'Could not connect to the room.';
    } else if (client.status == RoomConnectionStatus.closed) {
      message = 'The room has ended.';
    } else {
      message = 'Connecting…';
    }
    final waiting =
        client.status == RoomConnectionStatus.connecting ||
        client.status == RoomConnectionStatus.reconnecting ||
        client.status == RoomConnectionStatus.idle;
    return Center(
      child: Column(
        key: Mode2GameScreen.closedKey,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (waiting) const CircularProgressIndicator(),
          if (waiting) const SizedBox(height: 12),
          Text(message, style: textTheme.titleMedium),
        ],
      ),
    );
  }
}

/// Shows each gallery entry in server order (lowest score first), revealing
/// one card every [revealInterval].
class _SoloGalleryView extends StatefulWidget {
  const _SoloGalleryView({
    required this.entries,
    required this.word,
    required this.revealInterval,
  });

  final List<SoloGalleryEntry> entries;
  final String? word;
  final Duration revealInterval;

  @override
  State<_SoloGalleryView> createState() => _SoloGalleryViewState();
}

class _SoloGalleryViewState extends State<_SoloGalleryView> {
  Timer? _revealTimer;
  int _revealedCount = 0;

  @override
  void initState() {
    super.initState();
    _startReveal();
  }

  @override
  void didUpdateWidget(covariant _SoloGalleryView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.entries, widget.entries)) {
      _revealTimer?.cancel();
      _startReveal();
    }
  }

  @override
  void dispose() {
    _revealTimer?.cancel();
    super.dispose();
  }

  void _startReveal() {
    _revealTimer?.cancel();
    _revealTimer = null;
    _revealedCount = widget.entries.isEmpty ? 0 : 1;
    if (widget.entries.length <= 1) return;
    _revealTimer = Timer.periodic(widget.revealInterval, (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_revealedCount >= widget.entries.length) {
        timer.cancel();
        _revealTimer = null;
        return;
      }
      setState(() => _revealedCount++);
      if (_revealedCount >= widget.entries.length) {
        timer.cancel();
        _revealTimer = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final visible = widget.entries.take(_revealedCount).toList();
    return SingleChildScrollView(
      key: Mode2GameScreen.galleryKey,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.word != null && widget.word!.isNotEmpty)
            Text(
              'Gallery for “${widget.word}”',
              textAlign: TextAlign.center,
              style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
          const SizedBox(height: 4),
          Text(
            'Lowest score first',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < visible.length; i++)
            Padding(
              key: Mode2GameScreen.galleryEntryKey(i),
              padding: const EdgeInsets.only(bottom: 16),
              child: _GalleryCard(entry: visible[i], index: i),
            ),
        ],
      ),
    );
  }
}

class _GalleryCard extends StatelessWidget {
  const _GalleryCard({required this.entry, required this.index});

  final SoloGalleryEntry entry;
  final int index;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final png = entry.imagePng;
    return Card(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    entry.nickname,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  '${entry.score}/100',
                  key: Mode2GameScreen.galleryScoreKey(index),
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (entry.noSubmission || png == null)
              Container(
                key: Mode2GameScreen.galleryNoSubmissionKey(index),
                height: 160,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.hide_image_outlined,
                      size: 40,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'no submission',
                      style: textTheme.titleMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              )
            else
              AspectRatio(
                aspectRatio: 1,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(
                    png.buffer.asUint8List(
                      png.offsetInBytes,
                      png.lengthInBytes,
                    ),
                    key: Mode2GameScreen.galleryImageKey(index),
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
