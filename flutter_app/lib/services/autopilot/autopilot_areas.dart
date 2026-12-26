import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/auto_harvest_provider.dart';
import '../auto_harvest/auto_harvest_save.dart';
import '../blueprint/blueprint_runner.dart';
import '../rally/rally_provider.dart';
import 'architect_provider.dart';
import 'conductor_provider.dart';
import 'repair_provider.dart';
import 'repair_settings.dart';
import 'mode_provider.dart';
import 'research_provider.dart';
import 'rotation_provider.dart';
import 'combat_provider.dart';
import 'settler_provider.dart';
import 'rotation_runner.dart';
import 'training_provider.dart';
import 'research_settings.dart';

/// What the game screen calls on every change of the game state for the new
/// autopilot areas (research, later architects and training): a loaded game
/// brings their settings, a new game starts with the defaults, and otherwise
/// each area looks at what changed.
void autopilotAreasOnGameChanged(WidgetRef ref, GameState? before, GameState next) {
  final loaded = AutoHarvestSave.pendingAreas;
  final research = ref.read(researchAutopilotProvider);
  final architects = ref.read(architectAutopilotProvider);
  final training = ref.read(trainingAutopilotProvider);
  final repair = ref.read(repairAutopilotProvider);
  final rotation = ref.read(rotationAutopilotProvider);
  final combat = ref.read(combatAutopilotProvider);
  final settlers = ref.read(settlerAutopilotProvider);
  final conductor = ref.read(autopilotConductorProvider);
  final mode = ref.read(modeRunnerProvider);
  final blueprints = ref.read(blueprintProvider);
  final rally = ref.read(rallyProvider);
  if (loaded != null) {
    AutoHarvestSave.pendingAreas = null;
    // The screen took the blueprints over when it opened on this game: this change is already one of its turns. (A load
    // in the running game brings its own, which the screen takes over as the game enters.)
    if (!AutoHarvestSave.blueprintPending && before != null) blueprints.observe(before, next);
    research.restore(ResearchSettings.fromJson(loaded['research']));
    architects.restore(loaded['architects']);
    training.restore(loaded['training']);
    repair.restore(RepairSettings.fromJson(loaded['repair']));
    repair.restoreOff(loaded['repair']);
    final (rotationSettings, sent, released) = RotationRunner.fromJson(loaded['rotation']);
    rotation.restore(rotationSettings, sent, released);
    combat.restore(loaded['combat']);
    settlers.restore(loaded['settlers']);
    // (the orders are restored before: a waiting unit has none)
    ref.read(autoHarvestProvider).restoreWaiting(rally.restore(loaded['rally']), next);
    // A blueprint drawn before this first change could not end the saved trip of its architect: now it does.
    if (!AutoHarvestSave.blueprintPending) {
      for (final id in blueprints.plans.keys.toList()) {
        blueprints.onTaken?.call(id);
      }
    }
    conductor.clear();
    // The digests of the rounds played are of the game before (they are not saved).
    mode.clearAll();
    return;
  }
  if (before == null ||
      next.turn < before.turn ||
      next.map.seed != before.map.seed ||
      next.playerManager.playerIds.length != before.playerManager.playerIds.length) {
    research.clearAll();
    architects.clearAll();
    training.clearAll();
    repair.clearAll();
    rotation.clearAll();
    combat.restore(null);
    settlers.clearAll();
    rally.clearAll();
    conductor.clear();
    mode.clearAll();
    blueprints.clearAll();
    return;
  }
  // Before the areas: they leave the architects with a blueprint alone, and its money.
  blueprints.observe(before, next);
  // The areas start their turn together, in the order of the hub's money order.
  research.observe(before, next);
  architects.observe(before, next);
  training.observe(before, next);
  repair.observe(before, next);
  settlers.observe(before, next);
  rally.observe(before, next);
  conductor.observe(before, next);
  mode.observe(before, next);
}
