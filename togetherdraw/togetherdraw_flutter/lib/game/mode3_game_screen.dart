import 'dart:async';

// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:togetherdraw_client/togetherdraw_client.dart';

import '../drawing/drawing_models.dart';
import '../realtime/room_realtime_client.dart';
import 'mode1_game_screen.dart' show formatCountdown, strokeBatchToInput;
import 'player_palette.dart';
import 'shared_canvas.dart';

/// Mode 3 game screen: turn-based draw-and-guess.
///
/// The current drawer privately receives three words and draws live on the
/// server-authoritative canvas. Guessers see the drawing live and a single
/// guess field. Correct guessers see a green "Correct" state only for
/// themselves; everyone else sees only "a player guessed it" with their
/// nickname. The secret word is revealed to all only when a round ends.
class Mode3GameScreen extends StatefulWidget {
  const Mode3GameScreen({super.key, required this.client});

  final RoomRealtimeClient client;

  static const Key startKey = ValueKey<String>('mode3.start');
  static const Key leaveKey = ValueKey<String>('mode3.leave');
  static const Key hostBadgeKey = ValueKey<String>('mode3.hostBadge');
  static const Key cyclesKey = ValueKey<String>('mode3.cycles');
  static const Key cyclesLabelKey = ValueKey<String>('mode3.cyclesLabel');
  static const Key lobbyWaitingKey = ValueKey<String>('mode3.lobbyWaiting');
  static const Key choosingKey = ValueKey<String>('mode3.choosing');
  static const Key choicesKey = ValueKey<String>('mode3.choices');
  static const Key choicesLoadingKey = ValueKey<String>('mode3.choicesLoading');
  static const Key waitingForChoiceKey = ValueKey<String>(
    'mode3.waitingChoice',
  );
  static const Key wordKey = ValueKey<String>('mode3.word');
  static const Key drawingHintKey = ValueKey<String>('mode3.drawingHint');
  static const Key countdownKey = ValueKey<String>('mode3.countdown');
  static const Key canvasKey = ValueKey<String>('mode3.canvas');
  static const Key guessFieldKey = ValueKey<String>('mode3.guessField');
  static const Key guessSubmitKey = ValueKey<String>('mode3.guessSubmit');
  static const Key guessPanelKey = ValueKey<String>('mode3.guessPanel');
  static const Key correctStatusKey = ValueKey<String>('mode3.correctStatus');
  static const Key guessedListKey = ValueKey<String>('mode3.guessedList');
  static const Key wrongGuessesKey = ValueKey<String>('mode3.wrongGuesses');
  static const Key revealKey = ValueKey<String>('mode3.reveal');
  static const Key revealWordKey = ValueKey<String>('mode3.revealWord');
  static const Key finishedKey = ValueKey<String>('mode3.finished');
  static const Key scoresKey = ValueKey<String>('mode3.scores');
  static const Key closedKey = ValueKey<String>('mode3.closed');

  static Key cyclesOptionKey(int cycles) =>
      ValueKey<String>('mode3.cyclesOption.$cycles');
  static Key choiceKey(String word) => ValueKey<String>('mode3.choice.$word');
  static Key guessedEntryKey(UuidValue playerId) =>
      ValueKey<String>('mode3.guessed.${playerId.uuid}');
  static Key wrongGuessKey(int index) =>
      ValueKey<String>('mode3.wrongGuess.$index');
  static Key scoreEntryKey(UuidValue playerId) =>
      ValueKey<String>('mode3.score.${playerId.uuid}');

  @override
  State<Mode3GameScreen> createState() => _Mode3GameScreenState();
}

class _Mode3GameScreenState extends State<Mode3GameScreen> {
  final TextEditingController _guessController = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.client.start();
  }

  @override
  void didUpdateWidget(covariant Mode3GameScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.client, widget.client)) {
      widget.client.start();
    }
  }

  @override
  void dispose() {
    _guessController.dispose();
    super.dispose();
  }

  Future<void> _runAction(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      _showError(error);
    }
  }

  Future<void> _submitGuess(RoomRealtimeClient client) async {
    final text = _guessController.text;
    try {
      await client.submitGuess(text);
      if (mounted) _guessController.clear();
    } catch (error) {
      if (!mounted) return;
      _showError(error);
    }
  }

  void _showError(Object error) {
    final message = error is RoomException
        ? error.message
        : 'Something went wrong. Please try again.';
    ScaffoldMessenger.maybeOf(
      context,
    )?.showSnackBar(SnackBar(content: Text(message)));
  }

  void _submitBatch(RoomRealtimeClient client, StrokeBatch batch) {
    final input = strokeBatchToInput(batch);
    // Late in-flight batches after the drawing deadline are ignored; the
    // authoritative frozen canvas is already shown.
    unawaited(
      client
          .submitStrokeBatch(input)
          .then<void>((_) {}, onError: (Object _) {}),
    );
  }

  String _nickname(RoomRealtimeClient client, UuidValue playerId) {
    final players = client.room?.players ?? const <Player>[];
    for (final player in players) {
      if (player.playerId == playerId) return player.nickname;
    }
    return 'A player';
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
                  key: Mode3GameScreen.leaveKey,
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
    if (client.isPickGameFinished) {
      return _buildFinished(context, client);
    }
    if (client.isPickReveal) {
      return _buildReveal(context, client);
    }
    return _buildTurn(context, client);
  }

  Widget _buildLobby(BuildContext context, RoomRealtimeClient client) {
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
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
              'Take turns drawing. Everyone else guesses live.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            if (client.isHost) ...[
              Container(
                key: Mode3GameScreen.hostBadgeKey,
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
              const SizedBox(height: 12),
              Text(
                'Cycles: ${client.pickCycles}',
                key: Mode3GameScreen.cyclesLabelKey,
                style: textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              SegmentedButton<int>(
                key: Mode3GameScreen.cyclesKey,
                segments: [
                  ButtonSegment(
                    value: 1,
                    label: Text(
                      '1',
                      key: Mode3GameScreen.cyclesOptionKey(1),
                    ),
                  ),
                  ButtonSegment(
                    value: 2,
                    label: Text(
                      '2',
                      key: Mode3GameScreen.cyclesOptionKey(2),
                    ),
                  ),
                  ButtonSegment(
                    value: 3,
                    label: Text(
                      '3',
                      key: Mode3GameScreen.cyclesOptionKey(3),
                    ),
                  ),
                ],
                selected: {client.pickCycles},
                onSelectionChanged: (selection) => _runAction(
                  () => client.setPickAndGuessCycles(selection.first),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: Mode3GameScreen.startKey,
                onPressed: () => _runAction(client.startGame),
                icon: const Icon(Icons.play_arrow),
                label: const Text('Start game'),
              ),
            ] else
              Text(
                'Waiting for the host to start.',
                key: Mode3GameScreen.lobbyWaitingKey,
                style: textTheme.bodyMedium,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTurn(BuildContext context, RoomRealtimeClient client) {
    if (client.pickStage == PickAndGuessStage.choosing) {
      return _buildChoosing(context, client);
    }
    return _buildDrawing(context, client);
  }

  Widget _buildChoosing(BuildContext context, RoomRealtimeClient client) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      key: Mode3GameScreen.choosingKey,
      children: [
        if (client.status == RoomConnectionStatus.reconnecting)
          const LinearProgressIndicator(minHeight: 2),
        _buildHeader(context, client),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: client.isPickDrawer
                  ? _buildChoices(context, client)
                  : Text(
                      'Waiting for ${_nickname(client, client.pickDrawerId!)} '
                      'to choose a word.',
                      key: Mode3GameScreen.waitingForChoiceKey,
                      textAlign: TextAlign.center,
                      style: textTheme.titleMedium,
                    ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildChoices(BuildContext context, RoomRealtimeClient client) {
    final textTheme = Theme.of(context).textTheme;
    final choices = client.wordChoices;
    if (choices.isEmpty) {
      return Padding(
        key: Mode3GameScreen.choicesLoadingKey,
        padding: const EdgeInsets.all(24),
        child: const CircularProgressIndicator(),
      );
    }
    return Column(
      key: Mode3GameScreen.choicesKey,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Choose a word to draw',
          style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 16),
        for (final word in choices)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                key: Mode3GameScreen.choiceKey(word),
                onPressed: () => _runAction(
                  () async => client.choosePickWord(word),
                ),
                child: Text(word),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildDrawing(BuildContext context, RoomRealtimeClient client) {
    final drawer = client.isPickDrawer;
    return Column(
      children: [
        if (client.status == RoomConnectionStatus.reconnecting)
          const LinearProgressIndicator(minHeight: 2),
        _buildHeader(context, client),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SharedCanvas(
              key: Mode3GameScreen.canvasKey,
              strokes: client.strokes,
              tintColor: playerTintColor(client.tintIndex),
              isPlaying: client.isDrawingPickRound,
              canUndo:
                  client.isDrawingPickRound &&
                  client.strokes.any(
                    (stroke) => stroke.playerId == client.playerId,
                  ),
              canClear: client.isDrawingPickRound && client.strokes.isNotEmpty,
              onStrokeBatch: drawer
                  ? (batch) => _submitBatch(client, batch)
                  : null,
              onUndo: drawer && client.isDrawingPickRound
                  ? () => _runAction(() async {
                      await client.undoStroke();
                    })
                  : null,
              onClear: drawer && client.isDrawingPickRound
                  ? () => _runAction(client.clearCanvas)
                  : null,
            ),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 230),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: _buildGuessPanel(context, client),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(BuildContext context, RoomRealtimeClient client) {
    final textTheme = Theme.of(context).textTheme;
    final turn = client.pickTurn;
    final choosing = client.pickStage == PickAndGuessStage.choosing;
    final drawer = client.isPickDrawer;
    final String label;
    if (choosing) {
      label = drawer ? 'Choose a word' : 'Another player is choosing';
    } else if (drawer) {
      label = client.word ?? '';
    } else {
      label = 'Draw & guess';
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  key: choosing || !drawer
                      ? Mode3GameScreen.drawingHintKey
                      : Mode3GameScreen.wordKey,
                  style: textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                key: Mode3GameScreen.countdownKey,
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
          if (turn != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                'Turn ${turn.turnNumber} · Cycle ${turn.cycleIndex + 1} of '
                '${turn.totalCycles}',
                style: textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildGuessPanel(BuildContext context, RoomRealtimeClient client) {
    if (client.isPickDrawer) {
      return Column(
        key: Mode3GameScreen.guessPanelKey,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Your drawing is shown live to the guessers.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          _buildWrongGuesses(context, client),
        ],
      );
    }

    final scheme = Theme.of(context).colorScheme;
    final mine = client.hasGuessedCorrectly;
    return Column(
      key: Mode3GameScreen.guessPanelKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (mine)
          Container(
            key: Mode3GameScreen.correctStatusKey,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.green.shade600,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Text(
              'Correct',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 18,
              ),
            ),
          )
        else ...[
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: Mode3GameScreen.guessFieldKey,
                  controller: _guessController,
                  enabled: client.canGuess,
                  maxLength: 200,
                  textInputAction: TextInputAction.send,
                  decoration: const InputDecoration(
                    hintText: 'Type your guess',
                    counterText: '',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onSubmitted: (_) {
                    if (client.canGuess) _submitGuess(client);
                  },
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                key: Mode3GameScreen.guessSubmitKey,
                onPressed: client.canGuess ? () => _submitGuess(client) : null,
                child: const Text('Guess'),
              ),
            ],
          ),
        ],
        _buildGuessedList(context, client),
        _buildWrongGuesses(context, client),
        if (client.wrongGuesses.isEmpty && !mine) ...[
          const SizedBox(height: 4),
          Text(
            'Wrong guesses show up here.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildGuessedList(BuildContext context, RoomRealtimeClient client) {
    final others = [
      for (final id in client.correctPlayerIds)
        if (id != client.playerId) id,
    ];
    if (others.isEmpty) return const SizedBox.shrink();
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      key: Mode3GameScreen.guessedListKey,
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final id in others)
            Text(
              '${_nickname(client, id)} guessed it',
              key: Mode3GameScreen.guessedEntryKey(id),
              style: textTheme.bodyMedium,
            ),
        ],
      ),
    );
  }

  Widget _buildWrongGuesses(
    BuildContext context,
    RoomRealtimeClient client,
  ) {
    if (client.wrongGuesses.isEmpty) return const SizedBox.shrink();
    final textTheme = Theme.of(context).textTheme;
    return Container(
      key: Mode3GameScreen.wrongGuessesKey,
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < client.wrongGuesses.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 1),
              child: Text(
                '${client.wrongGuesses[i].nickname}: '
                '${client.wrongGuesses[i].text}',
                key: Mode3GameScreen.wrongGuessKey(i),
                style: textTheme.bodyMedium,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildReveal(BuildContext context, RoomRealtimeClient client) {
    final textTheme = Theme.of(context).textTheme;
    return SingleChildScrollView(
      key: Mode3GameScreen.revealKey,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Round over',
            textAlign: TextAlign.center,
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            'The word was',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: 4),
          Text(
            client.word ?? '',
            key: Mode3GameScreen.revealWordKey,
            textAlign: TextAlign.center,
            style: textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Next turn in ${formatCountdown(client.remainingMs)}',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          _buildScores(context, client),
          _buildGuessedList(context, client),
        ],
      ),
    );
  }

  Widget _buildFinished(BuildContext context, RoomRealtimeClient client) {
    final textTheme = Theme.of(context).textTheme;
    return SingleChildScrollView(
      key: Mode3GameScreen.finishedKey,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Game over',
            textAlign: TextAlign.center,
            style: textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          if (client.word != null) ...[
            const SizedBox(height: 4),
            Text(
              'Last word: ${client.word}',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium,
            ),
          ],
          const SizedBox(height: 16),
          _buildScores(context, client),
        ],
      ),
    );
  }

  Widget _buildScores(BuildContext context, RoomRealtimeClient client) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      key: Mode3GameScreen.scoresKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Scores',
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        if (client.scores.isEmpty)
          Text(
            'Scores appear after the first correct guess.',
            style: textTheme.bodySmall,
          ),
        for (final score in client.scores)
          Padding(
            key: Mode3GameScreen.scoreEntryKey(score.playerId),
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Expanded(child: Text(score.nickname)),
                Text(
                  '${score.score}',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
      ],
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
      message = 'Connecting.';
    }
    final waiting =
        client.status == RoomConnectionStatus.connecting ||
        client.status == RoomConnectionStatus.reconnecting ||
        client.status == RoomConnectionStatus.idle;
    return Center(
      child: Column(
        key: Mode3GameScreen.closedKey,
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
