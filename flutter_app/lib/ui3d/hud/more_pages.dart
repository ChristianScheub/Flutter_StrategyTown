// The pages of the More window that need the game: AI difficulty, recording, players.
// (The frame and its "‹" and "✕" are the More window's, see hud_nav.)
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import '../../services/recording/recording_session.dart';
import 'version_line.dart';
import '../../services/save_game_service.dart';
import '../../services/settings_service.dart';
import '../../utils/amounts.dart';
import 'difficulty_3d.dart';
import 'hud_style.dart';
import '../../l10n/player_names.dart';

String _nameOf(GameState state, String playerId) => playerNameIn(state, playerId);

void _tell(BuildContext context, String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

/// How strong the computer players are: all of them, or each on its own.
class DifficultyPage extends ConsumerWidget {
  /// A level was chosen for all of them.
  final VoidCallback onPickedForAll;

  const DifficultyPage({super.key, required this.onPickedForAll});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(gameControllerProvider);
    final state = ref.watch(gameStateProvider);
    return Difficulty3D(
      embedded: true,
      current: controller.aiDifficulty,
      opponents: [
        for (final p in state.playerManager.allPlayers)
          if (p.isAI && !state.isEliminated(p.id)) (id: p.id, name: playerNameIn(state, p.id), level: controller.aiDifficultyOf(p.id)),
      ],
      onPick: (level) {
        controller.setAiDifficulty(level.name);
        SettingsService.saveAiDifficulty(level.name);
        _tell(context, context.t('gameScreen:aiDifficultySet', args: {'level': level.nameIn(context)}));
        onPickedForAll();
      },
      onPickOne: (playerId, level) {
        if (controller.setAiDifficultyFor(playerId, level.name)) {
          _tell(context, '${playerNameIn(state, playerId)}: ${level.nameIn(context)}');
        }
      },
    );
  }
}

/// The recording of this game: how much there is, saved in the browser's
/// storage or copied to the clipboard (to keep as a file).
class RecordingPage extends ConsumerWidget {
  /// Copied or saved.
  final VoidCallback onDone;

  const RecordingPage({super.key, required this.onDone});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (RecordingSession.parts == 0) {
      // Nothing yet: say so.
      return ListView(key: const ValueKey('recordingEmpty'), padding: const EdgeInsets.all(16), children: [
        Text(context.t('gameScreen:recordingEmptyText')),
        const SizedBox(height: 8),
        Text(_appLine(context)),
      ]);
    }
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text(context.t('gameScreen:recordingText', args: {
        'entries': RecordingSession.entries,
        'kb': (RecordingSession.length / 1024).round(),
        'parts': context.t('gameScreen:parts', count: RecordingSession.parts),
        'version': rulesVersion,
      })),
      const SizedBox(height: 8),
      Text(_appLine(context)),
      const SizedBox(height: 16),
      Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(88, HudStyle.touch)),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: RecordingSession.text));
            if (!context.mounted) return;
            _tell(context, context.t('gameScreen:recordingCopied'));
            onDone();
          },
          child: Text(context.t('gameScreen:copy')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(88, HudStyle.touch)),
          onPressed: () async {
            // Saves the game with its recording (a Quick Save).
            final ok = await SaveGameService.saveGame(ref.read(gameStateProvider), name: 'Quick Save');
            if (!context.mounted) return;
            _tell(context, SaveGameService.saveMessage(ok, context.t('gameScreen:gameAndRecordingSaved')));
            onDone();
          },
          child: Text(context.t('gameScreen:saveGame')),
        ),
      ]),
    ]);
  }
}

/// Which build writes the recording (it stands in every part's start line too).
String _appLine(BuildContext context) =>
    versionLine(context, key: 'gameScreen:recordingApp', buildKey: 'gameScreen:recordingAppBuild');

/// The players of this game, and switching to one of them.
class ManagePlayersPage extends ConsumerWidget {
  /// Switched to another player.
  final VoidCallback onDone;

  const ManagePlayersPage({super.key, required this.onDone});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gameController = ref.watch(gameControllerProvider);
    final gameState = ref.watch(gameStateProvider);

    void playing(String playerId) {
      _tell(context, context.t('gameScreen:nowPlaying', args: {'name': _nameOf(ref.read(gameStateProvider), playerId)}));
      onDone();
    }

    final humanNow = gameState.isCurrentPlayerHuman;
    final tone = humanNow ? Colors.blue : Colors.red;
    return ListView(padding: const EdgeInsets.all(12), children: [
      Text(context.t('gameScreen:currentGameMultiplayer')),
      const SizedBox(height: 16),

      // Current player info
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: tone.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: tone),
        ),
        child: Column(children: [
          Row(children: [
            Icon(humanNow ? Icons.person : Icons.computer, color: tone),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                context.t('gameScreen:currentPlayer', args: {'name': _nameOf(gameState, gameState.currentPlayerId)}),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            Text(context.t('gameScreen:unitsCount', args: {'count': gameController.currentPlayerUnits.length})),
            Text(context.t('gameScreen:buildingsCount', args: {'count': gameController.currentPlayerBuildings.length})),
          ]),
        ]),
      ),
      const SizedBox(height: 16),

      // Player list
      Text(context.t('gameScreen:allPlayers'), style: const TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      for (final playerId in gameController.getAllPlayerIds())
        _player(context, gameController, gameState, playerId, playing),

      if (gameState.isMultiplayer) ...[
        const SizedBox(height: 8),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size(88, HudStyle.touch)),
          onPressed: () {
            gameController.switchToNextPlayer();
            playing(gameController.currentPlayerId);
          },
          icon: const Icon(Icons.skip_next),
          label: Text(context.t('gameScreen:nextPlayer')),
        ),
      ],
    ]);
  }

  Widget _player(BuildContext context, GameController gameController, GameState gameState, String playerId,
      void Function(String) playing) {
    final isHuman = gameState.isHumanPlayer(playerId);
    final isCurrent = playerId == gameState.currentPlayerId;
    final tone = isHuman ? Colors.blue : Colors.red;
    return Card(
      color: isCurrent ? tone.withValues(alpha: 0.1) : null,
      child: ListTile(
        leading: Icon(isHuman ? Icons.person : Icons.computer, color: tone),
        title: Text(
          _nameOf(gameState, playerId),
          style: TextStyle(fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal),
        ),
        subtitle: Text(context.t('gameScreen:playerPoints', args: {
          'kind': isHuman ? context.t('gameScreen:human') : context.t('gameScreen:ai'),
          'points': shortAmount(ScoreService.getPlayerPoints(gameState, playerId)),
        })),
        trailing: isCurrent
            ? const Icon(Icons.star, color: Colors.amber)
            : IconButton(
                icon: const Icon(Icons.switch_account),
                onPressed: () {
                  gameController.switchToPlayer(playerId);
                  playing(playerId);
                },
              ),
      ),
    );
  }
}
