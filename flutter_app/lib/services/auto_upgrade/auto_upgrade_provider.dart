import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/auto_harvest_save.dart';
import 'auto_upgrade_runner.dart';

/// The human player's auto-upgrade and the runner that carries it out,
/// giving its commands through the game controller like the buttons do.
final autoUpgradeProvider = ChangeNotifierProvider<AutoUpgradeRunner>((ref) {
  return AutoUpgradeRunner(
    read: () => ref.read(gameStateProvider),
    dispatch: (command) => ref.read(gameControllerProvider).dispatch(command),
  );
});

/// What the game screen calls on every change of the game state: a loaded
/// game brings its settings, a new game starts with the default (off), and
/// otherwise the runner looks for the start of a turn.
void autoUpgradeOnGameChanged(AutoUpgradeRunner runner, GameState? before, GameState next) {
  final loaded = AutoHarvestSave.pendingUpgrade;
  if (loaded != null) {
    AutoHarvestSave.pendingUpgrade = null;
    runner.restore(loaded);
    return;
  }
  if (before == null ||
      next.turn < before.turn ||
      next.map.seed != before.map.seed ||
      next.playerManager.playerIds.length != before.playerManager.playerIds.length) {
    runner.clearAll();
    return;
  }
  runner.observe(before, next);
}
