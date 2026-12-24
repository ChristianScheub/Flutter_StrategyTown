import 'dart:async';

import 'package:game_core/game_core.dart' show turnRunningProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auto_harvest/auto_harvest_provider.dart';
import '../auto_upgrade/auto_upgrade_provider.dart';
import 'architect_provider.dart';
import 'conductor.dart';
import 'hub_provider.dart';
import 'hub_settings.dart';
import 'repair_provider.dart';
import 'research_provider.dart';
import 'rotation_provider.dart';
import 'combat_provider.dart';
import 'settler_provider.dart';
import 'training_provider.dart';

/// The conductor of the autopilot areas: it starts their turns in the order
/// of the hub, so the areas no longer start by themselves.
final autopilotConductorProvider = Provider<AutopilotConductor>((ref) {
  final harvest = ref.read(autoHarvestProvider)..deferTurn = true;
  final upgrade = ref.read(autoUpgradeProvider)..deferTurn = true;
  final research = ref.read(researchAutopilotProvider)..deferTurn = true;
  final architects = ref.read(architectAutopilotProvider)..deferTurn = true;
  final training = ref.read(trainingAutopilotProvider)..deferTurn = true;
  final repair = ref.read(repairAutopilotProvider)..deferTurn = true;
  final rotation = ref.read(rotationAutopilotProvider)..deferTurn = true;
  // The new state can arrive while the turn service still owns the
  // command lock. Wait for the unlock notification, even across frames.
  final pending = <void Function()>[];
  var disposed = false;
  void schedule(void Function() run) {
    scheduleMicrotask(() {
      if (disposed) return;
      if (ref.read(turnRunningProvider)) {
        pending.add(run);
      } else {
        run();
      }
    });
  }
  ref.listen<bool>(turnRunningProvider, (_, busy) {
    if (busy) return;
    for (final run in pending) {
      schedule(run);
    }
    pending.clear();
  });
  ref.onDispose(() {
    disposed = true;
    pending.clear();
  });
  return AutopilotConductor(
    schedule: schedule,
    order: () => ref.read(autopilotHubProvider).settings.order,
    steps: {
      AutopilotArea.workers: harvest.startTurn,
      AutopilotArea.research: research.startTurn,
      AutopilotArea.architects: architects.startTurn,
      AutopilotArea.training: training.startTurn,
      AutopilotArea.upgrades: upgrade.startTurn,
      AutopilotArea.repair: repair.startTurn,
      AutopilotArea.rotation: rotation.startTurn,
      AutopilotArea.combat: ref.read(combatAutopilotProvider).startTurn,
      AutopilotArea.settlers: ref.read(settlerAutopilotProvider).startTurn,
    },
  );
});
