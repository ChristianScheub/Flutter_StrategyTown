import '../models/game/game_state.dart';
import '../models/list_changes.dart';
import '../models/units/unit_abilities.dart';
import 'action_result.dart';
import 'objectives/objective_library.dart';
import 'rule_helpers.dart';

class HarvestRules {
  HarvestRules._();

  /// Harvests the resource on the tile the unit stands on.
  static ActionResult harvest(GameState state, String playerId, String unitId) {
    final (unit, err) = RuleLookup.ownedUnit(state, playerId, unitId);
    if (unit == null) return ActionResult.fail(state, err!);
    if (!unit.canAct) return ActionResult.fail(state, ActionError.cannotAct);
    if (ObjectiveLibrary.namedTagOf(state, unit.id) != null) return ActionResult.fail(state, ActionError.missionLocked);
    if (unit is! HarvesterUnit) {
      return ActionResult.fail(state, ActionError.wrongUnitType);
    }
    final harvester = unit as HarvesterUnit;
    final tile = state.map.getTile(unit.position);
    if (tile.resourceType == null || tile.resourceAmount <= 0) {
      return ActionResult.fail(state, ActionError.nothingToHarvest);
    }
    final type = tile.resourceType!;
    if (!harvester.canHarvest(type, tile)) {
      return ActionResult.fail(state, ActionError.cannotHarvest);
    }
    final wanted = harvester.getHarvestAmount(type);
    final amount = tile.resourceAmount < wanted ? tile.resourceAmount : wanted;
    final remaining = tile.resourceAmount - amount;
    final map = state.map.withTile(tile.copyWith(
      resourceAmount: remaining,
      resourceType: remaining <= 0 ? null : type,
    ));
    final cost = harvester.getHarvestActionCost(type);
    // Every unit of that id, found by the id index, and the change noted.
    final units = state.units.sublist(0); // a copy (sublist copies in one go)
    final places = GameState.placesOf(state.units, unit.id);
    for (final i in places) {
      final u = units[i];
      units[i] = u.copyWith(actionsLeft: u.actionsLeft - cost);
    }
    ListChanges.replaced(units, state.units, places);
    final updated = state.updatePlayerResources(
        playerId, state.getPlayerResources(playerId).add(type, amount));
    return ActionResult.ok(updated.copyWith(units: units, map: map));
  }
}
