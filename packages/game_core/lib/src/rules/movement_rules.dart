import '../models/game/game_state.dart';
import '../models/map/position.dart';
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
}
