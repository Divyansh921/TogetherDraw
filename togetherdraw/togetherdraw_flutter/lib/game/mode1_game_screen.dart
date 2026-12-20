import 'dart:async';

// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:togetherdraw_client/togetherdraw_client.dart';

import '../drawing/drawing_models.dart';
import '../realtime/room_realtime_client.dart';
import 'player_palette.dart';
import 'shared_canvas.dart';

/// Formats a server-provided remaining time in milliseconds as `m:ss`.
///
/// Partial seconds round up, so any positive remaining time shows at least
/// `0:01` and zero shows `0:00`.
String formatCountdown(int? remainingMs) {
  final ms = remainingMs == null || remainingMs <= 0 ? 0 : remainingMs;
  final totalSeconds = (ms / 1000).ceil();
  final minutes = totalSeconds ~/ 60;
  final seconds = totalSeconds % 60;
  return '$minutes:${seconds.toString().padLeft(2, '0')}';
}

/// Converts a raw canvas batch from [SharedCanvas] into the protocol input.
///
/// The color is intentionally not sent: the server always paints a player's
/// strokes with that player's server-assigned tint.
StrokeBatchInput strokeBatchToInput(StrokeBatch batch) => StrokeBatchInput(
  strokeId: batch.strokeId,
  tool: batch.tool == DrawingTool.eraser ? StrokeTool.eraser : StrokeTool.pen,
  width: batch.width,
  points: [
    for (final point in batch.points) StrokePoint(x: point.x, y: point.y),
  ],
  isFirst: batch.isFirst,
  isFinal: batch.isFinal,
);

/// Mode 1 game screen: shared canvas on one team.
///
/// Everything shown is server-authoritative state from [client]: the word,
/// the countdown, the server-ordered strokes with per-player tints, the frozen
/// canvas at the deadline, and the final artwork with the team score and
/// one-line comment. The screen takes an already-connected [client] and starts
/// its watch stream if it has not been started yet; the caller owns and closes
/// the client.
class Mode1GameScreen extends StatefulWidget {
  const Mode1GameScreen({super.key, required this.client});

  final RoomRealtimeClient client;

  static const Key wordKey = ValueKey<String>('mode1.word');
  static const Key countdownKey = ValueKey<String>('mode1.countdown');
  static const Key hostBadgeKey = ValueKey<String>('mode1.hostBadge');
  static const Key startKey = ValueKey<String>('mode1.start');
  static const Key leaveKey = ValueKey<String>('mode1.leave');
  static const Key lobbyTextKey = ValueKey<String>('mode1.lobbyText');
  static const Key closedKey = ValueKey<String>('mode1.closed');
  static const Key scoringKey = ValueKey<String>('mode1.scoring');
  static const Key resultViewKey = ValueKey<String>('mode1.resultView');
  static const Key resultImageKey = ValueKey<String>('mode1.resultImage');
  static const Key resultScoreKey = ValueKey<String>('mode1.resultScore');
  static const Key resultCommentKey = ValueKey<String>('mode1.resultComment');

  @override
  State<Mode1GameScreen> createState() => _Mode1GameScreenState();
}

class _Mode1GameScreenState extends State<Mode1GameScreen> {
  @override
  void initState() {
    super.initState();
    widget.client.start();
  }

  @override
  void didUpdateWidget(covariant Mode1GameScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.client, widget.client)) {
      widget.client.start();
    }
  }

  Future<void> _runAction(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      _showError(error);
    }
  }

  void _showError(Object error) {
    final message = error is RoomException
        ? error.message
        : 'Something went wrong. Please try again.';
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.showSnackBar(SnackBar(content: Text(message)));
  }

  void _submitBatch(RoomRealtimeClient client, StrokeBatch batch) {
    final input = strokeBatchToInput(batch);
    // A batch can be rejected once the round has closed; the frozen canvas and
    // the incoming score already communicate that, so do not interrupt drawing
    // with an error for a late in-flight batch.
    unawaited(
      client
          .submitStrokeBatch(input)
          .then<void>(
            (_) {},
            onError: (Object _) {},
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.client,
      builder: (context, _) {
        final client = widget.client;
        final result = client.result;
        final inRoom = client.room != null;
        return Scaffold(
          appBar: AppBar(
            title: const Text('TogetherDraw'),
            actions: [
              if (inRoom && result == null)
                IconButton(
                  key: Mode1GameScreen.leaveKey,
                  tooltip: 'Leave room',
                  icon: const Icon(Icons.logout),
                  onPressed: () => _runAction(client.leaveRoom),
                ),
            ],
          ),
          body: SafeArea(
            child: result != null
                ? _ResultView(result: result, word: client.word)
                : _buildBody(context, client),
          ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, RoomRealtimeClient client) {
    final room = client.room;
    if (room == null) {
      return _buildNoRoom(client);
    }

    final phase = room.phase;
    return Column(
      children: [
        if (client.status == RoomConnectionStatus.reconnecting)
          const LinearProgressIndicator(minHeight: 2),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: _buildHeader(context, client, phase),
        ),
        if (phase == RoomPhase.lobby)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: client.isHost
                ? FilledButton.icon(
                    key: Mode1GameScreen.startKey,
                    onPressed: () => _runAction(client.startGame),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Start game'),
                  )
                : Text(
                    'Waiting for the host to start…',
                    key: Mode1GameScreen.lobbyTextKey,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
          ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SharedCanvas(
              strokes: client.strokes,
              tintColor: playerTintColor(client.tintIndex),
              isPlaying: client.isPlaying,
              canUndo: client.hasOwnStroke,
              canClear: client.isHost && client.strokes.isNotEmpty,
              onStrokeBatch: (batch) => _submitBatch(client, batch),
              onUndo: () => _runAction(() async {
                await client.undoStroke();
              }),
              onClear: () => _runAction(client.clearCanvas),
            ),
          ),
        ),
        if (phase == RoomPhase.finished && client.result == null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Row(
              key: Mode1GameScreen.scoringKey,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 8),
                Text(
                  'Scoring…',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildHeader(
    BuildContext context,
    RoomRealtimeClient client,
    RoomPhase phase,
  ) {
    final textTheme = Theme.of(context).textTheme;
    final badge = client.isHost
        ? Container(
            key: Mode1GameScreen.hostBadgeKey,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              'Host',
              style: textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onPrimaryContainer,
              ),
            ),
          )
        : null;

    if (phase == RoomPhase.lobby) {
      return Row(
        children: [
          Expanded(
            child: Text(
              'Room ${client.room?.code ?? ''}',
              style: textTheme.titleMedium,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ?badge,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(
            client.word ?? '',
            key: Mode1GameScreen.wordKey,
            style: textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (badge != null) ...[badge, const SizedBox(width: 8)],
        Container(
          key: Mode1GameScreen.countdownKey,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
    );
  }

  Widget _buildNoRoom(RoomRealtimeClient client) {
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
    return Center(
      child: Column(
        key: Mode1GameScreen.closedKey,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (client.status == RoomConnectionStatus.connecting ||
              client.status == RoomConnectionStatus.reconnecting ||
              client.status == RoomConnectionStatus.idle)
            const CircularProgressIndicator(),
          if (client.status == RoomConnectionStatus.connecting ||
              client.status == RoomConnectionStatus.reconnecting ||
              client.status == RoomConnectionStatus.idle)
            const SizedBox(height: 12),
          Text(message, style: textTheme.titleMedium),
        ],
      ),
    );
  }
}

/// Full-screen final artwork with the one team score and the one-line comment.
class _ResultView extends StatelessWidget {
  const _ResultView({required this.result, required this.word});

  final RoundResult result;
  final String? word;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final png = result.imagePng.buffer.asUint8List(
      result.imagePng.offsetInBytes,
      result.imagePng.lengthInBytes,
    );
    return Container(
      key: Mode1GameScreen.resultViewKey,
      width: double.infinity,
      height: double.infinity,
      color: scheme.surface,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        children: [
          if (word != null && word!.isNotEmpty)
            Text(
              '“$word”',
              style: textTheme.titleMedium,
              overflow: TextOverflow.ellipsis,
            ),
          const SizedBox(height: 8),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 1,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.memory(
                    png,
                    key: Mode1GameScreen.resultImageKey,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Team score',
            style: textTheme.labelLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          Text(
            '${result.score}/100',
            key: Mode1GameScreen.resultScoreKey,
            style: textTheme.displaySmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            result.comment,
            key: Mode1GameScreen.resultCommentKey,
            textAlign: TextAlign.center,
            style: textTheme.titleMedium,
          ),
        ],
      ),
    );
  }
}
