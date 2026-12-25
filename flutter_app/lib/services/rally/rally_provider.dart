import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/auto_harvest_provider.dart';
import '../auto_harvest/auto_harvest_save.dart';
import '../auto_harvest/worker_autopilot.dart';
import '../autopilot/architect_provider.dart';
import '../autopilot/hub_provider.dart';
import '../autopilot/hub_settings.dart';
import '../autopilot/settler_provider.dart';
import '../blueprint/blueprint_runner.dart';
import 'rally_runner.dart';

/// The human player's rally points.
final ChangeNotifierProvider<RallyRunner> rallyProvider = ChangeNotifierProvider<RallyRunner>((ref) {
  final harvest = ref.read(autoHarvestProvider);
  // With fog of war a point is judged by what the player knows of the map, as the orders are (the way there included).
  GameState? real, known;
  final runner = RallyRunner(
    read: () {
      final state = ref.read(gameStateProvider);
      if (!identical(state, real)) {
        real = state;
        known = Perception.of(state, state.currentPlayerId);
      }
      return known!;
    },
    trainedIn: () => switch (ref.read(gameStateProvider.notifier).commandBeingApplied) {
      final TrainUnit c => c.buildingId,
      _ => null,
    },
    send: harvest.sendToRally,
    turnsOf: harvest.travelTurns,
    computerPlays: () => ref.read(autopilotHubProvider).settings.mode == ControlMode.full,
    ownAutopilot: (unit) {
      // An architect who took up a blueprint has work: the rally point does not send him away.
      if (ref.read(blueprintProvider).has(unit.id)) return true;
      // "Stop all" and Manual pause the autopilots: then the rally point applies.
      if (ref.read(autopilotHubProvider).paused) return false;
      return switch (unit.type) {
        UnitType.settler => ref.read(settlerAutopilotProvider).enabled,
        UnitType.architect => ref.read(architectAutopilotProvider).settings.enabled,
        _ => harvest.autopilot.modeOf(unit.type) != WorkerMode.off,
      };
    },
  );
  AutoHarvestSave.areaToSave['rally'] = () => runner.toJson(harvest.waitingAtRally, ref.read(gameStateProvider));
  return runner;
});

/// The building whose rally point the player is choosing, the tile chosen so far and whether the city's other buildings get
/// it too. Null: none.
final rallyPickProvider = StateProvider<RallyPick?>((ref) => null);

class RallyPick {
  final String buildingId;
  final Position? at;
  final bool wholeCity;
  const RallyPick(this.buildingId, {this.at, this.wholeCity = false});

  RallyPick copyWith({Position? at, bool? wholeCity}) =>
      RallyPick(buildingId, at: at ?? this.at, wholeCity: wholeCity ?? this.wholeCity);
}
