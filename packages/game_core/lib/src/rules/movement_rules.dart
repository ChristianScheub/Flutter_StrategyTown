import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/units/unit.dart';
import 'action_result.dart';
import 'combat_rules.dart';
import 'path_finder.dart';
import 'rule_helpers.dart';

class MovementRules {
  MovementRules._();

  /// Moves a unit to [target] along a walkable route. Every step costs one
  /// action point; terrain, hostile walls and hostile units block the route.
  /// A fighter that ends on a hostile building takes it over.
  static ActionResult moveUnit(
      GameState state, String playerId, String unitId, Position target) {
    final (unit, err) = RuleLookup.ownedUnit(state, playerId, unitId);
    if (unit == null) return ActionResult.fail(state, err!);
    if (!unit.canAct) return ActionResult.fail(state, ActionError.cannotAct);
    if (!state.map.getTile(target).isWalkable) {
      return ActionResult.fail(state, ActionError.notWalkable);
    }
    if (unit.position.manhattanDistance(target) > unit.actionsLeft) {
      return ActionResult.fail(state, ActionError.outOfRange);
    }
    // Hostile units must be attacked, not walked onto.
    if (CombatRules.hostileUnitAt(state, playerId, target) != null) {
      return ActionResult.fail(state, ActionError.occupied);
    }
    final steps = PathFinder.reachable(state, unit, unit.actionsLeft)[target];
    if (steps == null) {
      // Close enough but no route: a wall, a hostile building or terrain is in the way.
      return ActionResult.fail(state, ActionError.noPath);
    }
    final hostileBuilding = CombatRules.hostileBuildingAt(state, playerId, target);
    final units = state.units
        .map((u) => u.id == unit.id
            ? u.copyWith(position: target, actionsLeft: u.actionsLeft - steps)
            : u)
        .toList();
    final moved = state.copyWith(units: units);
    if (hostileBuilding != null) {
      return ActionResult.ok(CombatRules.captureBuilding(moved, hostileBuilding, playerId));
    }
    return ActionResult.ok(moved);
  }

  /// Whether [unit] could move to [target] right now (standing still counts).
  static bool isValidMove(GameState state, Unit unit, Position target) {
    if (unit.position == target) return true;
    if (!unit.canAct) return false;
    return PathFinder.reachable(state, unit, unit.actionsLeft).containsKey(target);
  }

  /// All tiles [unit] can reach with its remaining action points.
  static List<Position> validMoves(GameState state, Unit unit) {
    if (!unit.canAct) return [];
    return PathFinder.reachable(state, unit, unit.actionsLeft)
        .keys
        .where((p) => p != unit.position)
        .toList();
  }
}
