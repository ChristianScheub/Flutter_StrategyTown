import 'terrain_events.dart';
import '../models/buildings/building.dart';
import '../models/buildings/wall.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/map/tile.dart';
import '../models/resource/resource.dart';
import '../models/units/unit.dart';
import 'action_result.dart';
import 'build_rules.dart';
import 'research_rules.dart';
import 'rule_helpers.dart';

/// Mines, sea barriers and dams: shaping the water.
class EngineeringRules {
  EngineeringRules._();

  /// What laying one mine costs.
  static const mineCost = {ResourceType.iron: 30, ResourceType.wood: 20};

  /// Damage a mine does to the first enemy boat that touches it.
  static const mineDamage = 60;

  /// A minelayer lays a mine on the water tile it is on. Enemy boats that
  /// sail into it are hit hard; the owner's boats are not.
  static ActionResult layMine(GameState state, String playerId, String unitId) {
    final (unit, err) = RuleLookup.ownedUnit(state, playerId, unitId);
    if (unit == null) return ActionResult.fail(state, err!);
    if (unit.type != UnitType.minelayer) return ActionResult.fail(state, ActionError.wrongUnitType);
    if (!unit.canAct) return ActionResult.fail(state, ActionError.cannotAct);
    if (state.map.getTile(unit.position).type != TileType.water) {
      return ActionResult.fail(state, ActionError.notWater);
    }
    final key = GameState.mineKey(unit.position);
    if (state.mines.containsKey(key)) return ActionResult.fail(state, ActionError.alreadyMined);
    final resources = state.getPlayerResources(playerId);
    if (!resources.hasEnoughMultiple(mineCost)) {
      return ActionResult.fail(state, ActionError.notEnoughResources);
    }
    final paid = state.updatePlayerResources(playerId, resources.subtractMultiple(mineCost));
    final units = paid.units
        .map((u) => u.id == unit.id ? u.copyWith(actionsLeft: u.actionsLeft - 1) : u)
        .toList();
    return ActionResult.ok(paid.copyWith(units: units, mines: {...paid.mines, key: playerId}));
  }

  /// The actions building [type] on water takes: a dam one, like a wall, so
  /// an architect can walk and build in the same round; a sea barrier two.
  static int waterActionCost(BuildingType type) => type == BuildingType.dam ? 1 : 2;

  /// Builds a sea barrier (a wall on water, by a minelayer) or a dam (by an
  /// architect on the shore) on the water tile [target] right next to the unit.
  static ActionResult buildOnWater(GameState state, String playerId, String unitId,
      BuildingType type, Position target) {
    final (unit, err) = RuleLookup.ownedUnit(state, playerId, unitId);
    if (unit == null) return ActionResult.fail(state, err!);
    if (!unit.canAct) return ActionResult.fail(state, ActionError.cannotAct);
    final isBarrier = type == BuildingType.wall;
    if (!isBarrier && type != BuildingType.dam) {
      return ActionResult.fail(state, ActionError.cannotBuildHere);
    }
    if (isBarrier ? unit.type != UnitType.minelayer : unit.type != UnitType.architect) {
      return ActionResult.fail(state, ActionError.wrongUnitType);
    }
    final needed = isBarrier ? 'harbour_defences' : 'hydraulics';
    if (!state.researchOf(playerId).completed.contains(needed)) {
      return ActionResult.fail(state, ActionError.notResearched);
    }
    if (unit.position.manhattanDistance(target) != 1) {
      return ActionResult.fail(state, ActionError.notAdjacent);
    }
    final tile = state.map.getTile(target);
    if (tile.type != TileType.water) return ActionResult.fail(state, ActionError.notWater);
    // Water is land of whoever claims it: no wall or dam in the water of another player.
    final zone = BuildRules.zoneError(state, playerId, type, target);
    if (zone != null) return ActionResult.fail(state, zone);
    // No dam in the water of a flood (it would be a rescue against the rule).
    if (TerrainEvents.isFlooded(state, target)) return ActionResult.fail(state, ActionError.cannotBuildHere);
    if (tile.hasBuilding ||
        state.buildings.any((b) => b.position == target) ||
        state.units.any((u) => u.position == target)) {
      return ActionResult.fail(state, ActionError.occupied);
    }
    final actions = waterActionCost(type);
    if (unit.actionsLeft < actions) return ActionResult.fail(state, ActionError.cannotAct);
    final cost = ResearchRules.buildCost(state, playerId, type);
    final resources = state.getPlayerResources(playerId);
    if (!resources.hasEnoughMultiple(cost)) {
      return ActionResult.fail(state, ActionError.notEnoughResources);
    }
    final building = ResearchRules.shapeNewBuilding(state, playerId,
        isBarrier ? Wall.create(target, ownerID: playerId) : state.createBuilding(type, target, ownerID: playerId));
    final paid = state.updatePlayerResources(playerId, resources.subtractMultiple(cost));
    final units = paid.units
        .map((u) => u.id == unit.id ? u.copyWith(actionsLeft: u.actionsLeft - actions) : u)
        .toList();
    return ActionResult.ok(paid.copyWith(
      units: units,
      buildings: withAdded<Building>(paid.buildings, building),
      map: paid.map.withTile(tile.copyWith(hasBuilding: true)),
    ));
  }
}
