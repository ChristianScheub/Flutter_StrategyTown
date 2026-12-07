import '../models/game/game_state.dart';
import '../models/buildings/wall.dart';
import '../models/map/position.dart';
import '../models/units/unit.dart';
import 'action_result.dart';
import 'combat_rules.dart';
import 'rule_helpers.dart';

class MovementRules {
  MovementRules._();

  /// Moves a unit to [target] if it is walkable and within the unit's
  /// remaining action points (Manhattan distance).
  static ActionResult moveUnit(
      GameState state, String playerId, String unitId, Position target) {
    final (unit, err) = RuleLookup.ownedUnit(state, playerId, unitId);
    if (unit == null) return ActionResult.fail(state, err!);
    if (!unit.canAct) return ActionResult.fail(state, ActionError.cannotAct);
    if (!state.map.getTile(target).isWalkable) {
      return ActionResult.fail(state, ActionError.notWalkable);
    }
    final distance = unit.position.manhattanDistance(target);
    if (distance > unit.actionsLeft) {
      return ActionResult.fail(state, ActionError.outOfRange);
    }
    // Hostile units must be attacked, not walked onto.
    if (CombatRules.hostileUnitAt(state, playerId, target) != null) {
      return ActionResult.fail(state, ActionError.occupied);
    }
    // Walking onto a hostile building takes it over (fighters only; walls block).
    final hostileBuilding = CombatRules.hostileBuildingAt(state, playerId, target);
    if (hostileBuilding != null &&
        (unit.combatCapability == null || hostileBuilding is Wall)) {
      return ActionResult.fail(state, ActionError.occupied);
    }
    final units = state.units
        .map((u) => u.id == unit.id
            ? u.copyWith(position: target, actionsLeft: u.actionsLeft - distance)
            : u)
        .toList();
    final moved = state.copyWith(units: units);
    if (hostileBuilding != null) {
      return ActionResult.ok(CombatRules.captureBuilding(moved, hostileBuilding, playerId));
    }
    return ActionResult.ok(state.copyWith(units: units));
  }

  /// Whether [unit] could move to [target] right now (standing still counts).
  static bool isValidMove(GameState state, Unit unit, Position target) {
    if (!state.map.getTile(target).isWalkable) return false;
    if (unit.position == target) return true;
    final distance = unit.position.manhattanDistance(target);
    return distance > 0 && distance <= unit.actionsLeft;
  }

  /// All walkable tiles [unit] can reach with its remaining action points.
  static List<Position> validMoves(GameState state, Unit unit) {
    if (!unit.canAct) return [];
    final range = unit.actionsLeft;
    final result = <Position>[];
    for (int dx = -range; dx <= range; dx++) {
      for (int dy = -range; dy <= range; dy++) {
        if (dx.abs() + dy.abs() > range || (dx == 0 && dy == 0)) continue;
        final p = Position(x: unit.position.x + dx, y: unit.position.y + dy);
        if (state.map.getTile(p).isWalkable) result.add(p);
      }
    }
    return result;
  }
}
