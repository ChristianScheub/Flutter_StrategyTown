// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../services/save_game_service.dart';
import '../../services/settings_service.dart';
import '../game_screen.dart';
import 'load_game_screen.dart';
import 'new_game_screen.dart';

/// What the buttons of the start screen do: pick a setup and start, continue the newest save,
/// or load one. Each ends in the game screen, pushed on top of the start screen.
class StartFlow {
  StartFlow._();

  static Future<void> newGame(BuildContext context, WidgetRef ref) async {
    final saved = await SettingsService.loadGameSetup();
    if (!context.mounted) return;
    final setup = await Navigator.of(context).push<GameSetup>(MaterialPageRoute(builder: (_) => NewGameScreen(initial: saved)));
    if (setup == null || !context.mounted) return;
    await SettingsService.saveGameSetup(setup);
    ref.read(initGameForGuiServiceProvider).initSinglePlayerGame(setup: setup);
    if (!context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => GameScreen(startSetup: setup)));
  }

  /// Loads the save with [key] and opens the game; false if it could not be loaded.
  static Future<bool> open(BuildContext context, WidgetRef ref, String key) async {
    final state = await SaveGameService.loadGame(key);
    if (state == null || !context.mounted) return false;
    ref.read(gameStateProvider.notifier).loadGameState(state);
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GameScreen()));
    return true;
  }

  static Future<void> continueGame(BuildContext context, WidgetRef ref) async {
    final latest = await SaveGameService.latestAutoOrQuickSave();
    if (latest == null || !context.mounted) return;
    final ok = await open(context, ref, latest['key'] as String);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('That save could not be loaded.')));
    }
  }

  static Future<void> loadGame(BuildContext context, WidgetRef ref) async {
    final key = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => const LoadGameScreen()));
    if (key == null || !context.mounted) return;
    final ok = await open(context, ref, key);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('That save could not be loaded.')));
    }
  }
}
