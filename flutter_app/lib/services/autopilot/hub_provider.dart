import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/auto_harvest_provider.dart';
import '../auto_harvest/auto_harvest_save.dart';
import '../auto_upgrade/auto_upgrade_provider.dart';
import '../blueprint/blueprint_runner.dart';
import 'hub_settings.dart';
import 'savings.dart';
import 'architect_provider.dart';
import 'repair_provider.dart';
import 'research_provider.dart';
import 'rotation_provider.dart';
import 'combat_provider.dart';
import 'settler_provider.dart';
import 'training_provider.dart';

/// The state of the autopilot hub: "Stop all" and the order of the money.
/// The areas look at [paused] before they act.
class AutopilotHubState extends ChangeNotifier {
  HubSettings _settings = HubSettings.standard;
  void Function(bool paused)? onPaused;

  /// What the saving areas keep back (set by the provider, which knows the areas).
  late final Savings savings;

  HubSettings get settings => _settings;
  bool get paused => _settings.areasPaused;

  void update(HubSettings next) {
    if (next == _settings) return;
    final pausedChanged = next.areasPaused != _settings.areasPaused;
    _settings = next;
    if (pausedChanged) onPaused?.call(next.areasPaused);
    notifyListeners();
  }

  /// Takes over what a save brought (the standard for none).
  void restore(HubSettings next) {
    _settings = next;
    onPaused?.call(next.areasPaused);
    notifyListeners();
  }

  void clearAll() => restore(HubSettings.standard);
}

final ChangeNotifierProvider<AutopilotHubState> autopilotHubProvider = ChangeNotifierProvider<AutopilotHubState>((ref) {
  final hub = AutopilotHubState();
  final harvest = ref.read(autoHarvestProvider);
  final upgrade = ref.read(autoUpgradeProvider);
  final research = ref.read(researchAutopilotProvider);
  final architects = ref.read(architectAutopilotProvider);
  final training = ref.read(trainingAutopilotProvider);
  final repair = ref.read(repairAutopilotProvider);
  final rotation = ref.read(rotationAutopilotProvider);
  final combat = ref.read(combatAutopilotProvider);
  final settlers = ref.read(settlerAutopilotProvider);
  hub.onPaused = (paused) {
    harvest.paused = paused;
    upgrade.paused = paused;
    research.paused = paused;
    architects.paused = paused;
    training.paused = paused;
    repair.paused = paused;
    rotation.paused = paused;
    combat.paused = paused;
    settlers.paused = paused;
  };
  // Kept from every area, whatever the money order says: a new capital, and the next round of the player's blueprints.
  Map<ResourceType, int> first(GameState state, String me) {
    final out = <ResourceType, int>{...CapitalRules.reserve(state, me)};
    for (final e in ref.read(blueprintProvider).reserve(state, me).entries) {
      out[e.key] = (out[e.key] ?? 0) + e.value;
    }
    return out;
  }

  final savings = Savings(settings: () => hub.settings, first: first, targets: {
    AutopilotArea.workers: harvest.savingTarget,
    AutopilotArea.research: research.savingTarget,
    AutopilotArea.architects: architects.savingTarget,
    AutopilotArea.training: training.savingTarget,
    AutopilotArea.upgrades: upgrade.savingTarget,
  });
  hub.savings = savings;
  harvest.held = savings.heldFrom;
  research.held = (state, me) => savings.heldFrom(AutopilotArea.research, state, me);
  architects.held = (state, me) => savings.heldFrom(AutopilotArea.architects, state, me);
  training.held = (state, me) => savings.heldFrom(AutopilotArea.training, state, me);
  upgrade.held = (state, me) => savings.heldFrom(AutopilotArea.upgrades, state, me);
  AutoHarvestSave.hubToSave = () => hub.settings;
  // A game starts by hand: the areas rest until the player chooses Selective.
  hub.onPaused?.call(hub.settings.areasPaused);
  return hub;
});

/// Called with the game state like the other areas: a loaded game brings its
/// hub settings, a new game starts with the standard.
void autopilotHubOnGameChanged(AutopilotHubState hub, bool newGame) {
  final loaded = AutoHarvestSave.pendingHub;
  if (loaded != null) {
    AutoHarvestSave.pendingHub = null;
    hub.restore(loaded);
    return;
  }
  if (newGame) hub.clearAll();
}
