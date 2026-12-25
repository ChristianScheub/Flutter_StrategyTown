import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import 'auto_harvest_runner.dart';
import 'auto_harvest_save.dart';
import 'send_build.dart';

/// The human player's auto-harvest orders and the runner that carries them
/// out, giving its commands through the game controller like the buttons do.
final autoHarvestProvider = ChangeNotifierProvider<AutoHarvestRunner>((ref) {
  // The game as the player knows it: with fog of war the orders plan only
  // with what the player sees (the commands change the game itself). Kept
  // while the game is unchanged, as the runner reads it once per order.
  GameState? real, known;
  GameState asKnown(GameState state) {
    if (identical(state, known)) return state;
    if (!identical(state, real)) {
      real = state;
      known = Perception.of(state, state.currentPlayerId);
    }
    return known!;
  }

  return AutoHarvestRunner(
    read: () => asKnown(ref.read(gameStateProvider)),
    asKnown: asKnown,
    dispatch: (command) => ref.read(gameControllerProvider).dispatch(command),
  );
});

/// The unit the player is choosing a destination for ("Send to…" was
/// pressed): the next tap on the map is its destination. Null: none.
final travelPickProvider = StateProvider<String?>((ref) => null);

/// While "Send to…" waits for the destination of a builder: the city
/// building it is to put up there (the unit's id and the building), so the
/// map shows the free city tiles for it and the sheet has it chosen. Null:
/// none.
final buildSitePickProvider = StateProvider<(String, BuildingType)?>((ref) => null);

/// A builder unit's destination was tapped: the player chooses what it
/// builds there before it is sent. Null: none.
final sendBuildDraftProvider = StateProvider<SendBuildDraft?>((ref) => null);

/// What the game screen calls on every change of the game state: a loaded
/// game brings its orders, a new game starts without any, and otherwise the
/// runner looks at what changed (see [AutoHarvestRunner.observe]).
void autoHarvestOnGameChanged(AutoHarvestRunner runner, GameState? before, GameState next) {
  final loaded = AutoHarvestSave.pendingOrders;
  if (loaded != null) {
    AutoHarvestSave.pendingOrders = null;
    runner.restore(loaded, next);
    final workers = AutoHarvestSave.pendingWorkers;
    AutoHarvestSave.pendingWorkers = null;
    runner.restoreWorkers(workers);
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
