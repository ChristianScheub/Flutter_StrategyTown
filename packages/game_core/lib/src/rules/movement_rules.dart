import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/units/unit.dart';
import 'action_result.dart';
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
    final units = state.units
        .map((u) => u.id == unit.id
            ? u.copyWith(position: target, actionsLeft: u.actionsLeft - distance)
            : u)
        .toList();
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
