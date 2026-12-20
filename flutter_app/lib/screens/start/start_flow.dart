// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../services/save_game_service.dart';
import '../game_screen.dart';
import 'load_game_screen.dart';
import 'game_setup_screen.dart';
import 'scenario_menu_screen.dart';

/// What the buttons of the start screen do: pick a setup and start, continue the newest save,
/// or load one. Each ends in the game screen, pushed on top of the start screen.
class StartFlow {
  StartFlow._();

  static Future<void> newGame(BuildContext context, WidgetRef ref) async {
    final choice = await GameSetupScreen.ask(context, Scenario.free);
    if (choice == null || !context.mounted) return;
    final setup = choice.setup;
    ref.read(initGameForGuiServiceProvider).initSinglePlayerGame(setup: setup);
    if (!context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => GameScreen(startSetup: setup)));
  }

  /// The scenario menu, then the set-up of the scenario, then the game. Only Europe so far. Back
  /// from the set-up returns to the menu, Back from the menu to the start screen.
  static Future<void> scenarioGame(BuildContext context, WidgetRef ref) async {
    while (true) {
      final scenario = await Navigator.of(context).push<Scenario>(MaterialPageRoute(builder: (_) => const ScenarioMenuScreen()));
      if (scenario == null || !context.mounted) return;
      // The set-up shows the factions of the scenario: its map and region layer are loaded first.
      final start = scenario.start;
      if (start is SiteStart) {
        try {
          await Maps.ensureLoaded(start.mapId, layerId: start.regions, loader: ref.read(mapBytesLoaderProvider));
        } catch (e) {
          debugPrint('The map of ${scenario.id} could not be loaded: $e');
          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('The scenario could not be loaded.')));
          return;
        }
      }
      if (!context.mounted) return;
      final choice = await GameSetupScreen.ask(context, scenario);
      if (!context.mounted) return;
      if (choice == null) continue;
      final setup = choice.setup;
      // The scenario game starts through the starter (the free game through the façade).
      final outcome = await ref.read(gameStarterProvider).start(scenario, setup, faction: choice.faction);
      if (outcome is StartBusy) return; // a start is already running: this tap is the second one
      if (outcome is StartFailed) debugPrint('The scenario could not be started: ${outcome.error}\n${outcome.trace}');
      if (outcome is! GameStarted) {
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('The scenario could not be started.')));
        return;
      }
      if (!context.mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => GameScreen(startSetup: setup)));
      return;
    }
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
