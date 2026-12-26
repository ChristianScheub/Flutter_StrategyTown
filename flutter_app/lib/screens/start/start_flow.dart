// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

import '../../l10n/app_texts.dart';
import '../../services/save_game_service.dart';
import '../../services/settings_service.dart';
import '../game_screen.dart';
import '../../l10n/engine_texts.dart';
import 'campaign_common.dart';
import 'campaign_screen.dart';
import 'load_game_screen.dart';
import 'removed_mission_dialog.dart';
import 'game_setup_screen.dart';
import 'scenario_menu_screen.dart';
import '../store/full_version_window.dart';

/// What the buttons of the start screen do: pick a setup and start, continue the newest save,
/// or load one. Each ends in the game screen, pushed on top of the start screen.
class StartFlow {
  StartFlow._();

  static Future<void> newGame(BuildContext context, WidgetRef ref) async {
    final choice = await GameSetupScreen.ask(context, Scenario.free);
    if (choice == null || !context.mounted) return;
    final setup = choice.setup;
    final started = ref.read(initGameForGuiServiceProvider).initSinglePlayerGame(setup: setup, drawn: choice.drawn, endless: choice.endless, leaderName: leaderNameOf);
    if (!context.mounted) return;
    if (!started) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t(choice.drawn == null ? 'start:scenarioNotStarted' : 'editor:notStarted'))));
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GameScreen()));
  }

  /// The scenario menu, then the set-up of the scenario, then the game. Back
  /// from the set-up returns to the menu, Back from the menu to the start screen.
  static Future<void> scenarioGame(BuildContext context, WidgetRef ref) async {
    if (!await FullVersionWindow.require(context, (a) => a.scenarios)) return;
    while (true) {
      if (!context.mounted) return;
      final scenario = await Navigator.of(context).push<Scenario>(MaterialPageRoute(builder: (_) => const ScenarioMenuScreen()));
      if (scenario == null || !context.mounted) return;
      // The set-up shows the factions of the scenario: its map and region layer are loaded first.
      final start = scenario.start;
      if (start is SiteStart) {
        try {
          await Maps.ensureLoaded(start.mapId, layerId: start.regions, loader: ref.read(mapBytesLoaderProvider));
        } catch (e) {
          debugPrint('The map of ${scenario.id} could not be loaded: $e');
          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('start:scenarioNotLoaded'))));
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
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('start:scenarioNotStarted'))));
        return;
      }
      if (!context.mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GameScreen()));
      return;
    }
  }

  /// The chapters and missions; the chosen one is briefed and started.
  static Future<void> campaign(BuildContext context, WidgetRef ref) async {
    final mission = await Navigator.of(context).push<Scenario>(campaignRoute(context, (_) => const CampaignScreen()));
    if (mission == null || !context.mounted) return;
    if (!await startMission(context, ref, mission) || !context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GameScreen()));
  }

  /// Puts the game of [mission] in place; false (and a message) when it cannot.
  static Future<bool> startMission(BuildContext context, WidgetRef ref, Scenario mission) async {
    if (!await FullVersionWindow.require(context, (a) => a.mission(mission.id)) || !context.mounted) return false;
    final outcome = await ref.read(gameStarterProvider).start(mission, mission.setup.preset);
    if (outcome is GameStarted) {
      // Also a mission begun from the end of the one before: the campaign opens on its chapter.
      final chapter = Campaign.chapters.where((c) => c.missions.any((m) => m.id == mission.id)).firstOrNull;
      if (chapter != null) await SettingsService.saveCampaignChapter(chapter.id);
      return true;
    }
    if (outcome is StartFailed) debugPrint('The mission could not be started: ${outcome.error}\n${outcome.trace}');
    if (outcome is! StartBusy && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('start:scenarioNotStarted'))));
    }
    return false;
  }

  /// Loads the save with [key] and opens the game; false if it could not be loaded.
  static Future<bool> open(BuildContext context, WidgetRef ref, String key) async {
    final state = await FullVersionWindow.loadSave(context, key);
    if (state == null || !context.mounted) return false;
    ref.read(gameStateProvider.notifier).loadGameState(state);
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GameScreen()));
    return true;
  }

  /// Says why a save was not loaded; for a rebuilt mission in a dialog that leads to the campaign.
  static Future<void> _notLoaded(BuildContext context, WidgetRef ref) async {
    // The window of the full version has said it.
    if (SaveGameService.lastLoadProblem == LoadProblem.needsFullVersion) return;
    if (SaveGameService.lastLoadProblem == LoadProblem.removedMission) {
      if (await RemovedMissionDialog.ask(context) && context.mounted) await campaign(context, ref);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(SaveGameService.loadMessage(context.t('start:saveNotLoaded')))));
  }

  static Future<void> continueGame(BuildContext context, WidgetRef ref) async {
    final latest = await SaveGameService.latestAutoOrQuickSave(running: true);
    if (latest == null || !context.mounted) return;
    final ok = await open(context, ref, latest['key'] as String);
    if (!ok && context.mounted) await _notLoaded(context, ref);
  }

  static Future<void> loadGame(BuildContext context, WidgetRef ref) async {
    final key = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => const LoadGameScreen()));
    if (key == null || !context.mounted) return;
    final ok = await open(context, ref, key);
    if (!ok && context.mounted) await _notLoaded(context, ref);
  }
}
