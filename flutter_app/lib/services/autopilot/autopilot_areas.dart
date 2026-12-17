import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/auto_harvest_save.dart';
import 'research_provider.dart';
import 'research_settings.dart';

/// What the game screen calls on every change of the game state for the new
/// autopilot areas (research, later architects and training): a loaded game
/// brings their settings, a new game starts with the defaults, and otherwise
/// each area looks at what changed.
void autopilotAreasOnGameChanged(WidgetRef ref, GameState? before, GameState next) {
  final loaded = AutoHarvestSave.pendingAreas;
  final research = ref.read(researchAutopilotProvider);
  if (loaded != null) {
    AutoHarvestSave.pendingAreas = null;
    research.restore(ResearchSettings.fromJson(loaded['research']));
    return;
  }
  if (before == null ||
      next.turn < before.turn ||
      next.map.seed != before.map.seed ||
      next.playerManager.playerIds.length != before.playerManager.playerIds.length) {
    research.clearAll();
    return;
  }
  research.observe(before, next);
}
