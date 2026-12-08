import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/map/tile.dart';
import '../models/units/unit.dart';
import 'action_result.dart';
import 'combat_rules.dart';
import 'naval_rules.dart';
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
    final targetTile = state.map.getTile(target);
    if (unit.isNaval ? targetTile.type != TileType.water : !targetTile.isWalkable) {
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
    // Passengers travel with their boat.
    final carried = state.cargo[unit.id] ?? const <String>[];
    final withCargo = carried.isEmpty
        ? units
        : units.map((u) => carried.contains(u.id) ? u.copyWith(position: target) : u).toList();
    final moved = state.copyWith(units: withCargo);
    if (hostileBuilding != null) {
      return ActionResult.ok(CombatRules.captureBuilding(moved, hostileBuilding, playerId));
    }
    return ActionResult.ok(moved);
  }

  /// Whether [unit] could move to [target] right now (standing still counts).
  static bool isValidMove(GameState state, Unit unit, Position target) {
    if (unit.position == target) return true;
    if (!unit.canAct && !state.isEmbarked(unit.id)) return false;
    return validMoves(state, unit).contains(target);
  }

  /// The boat of [unit]'s owner on [target] that the unit could step on, if any.
  static Unit? boardableBoat(GameState state, Unit unit, Position target) {
    if (unit.isNaval || state.isEmbarked(unit.id) || !unit.canAct) return null;
    if (unit.position.manhattanDistance(target) != 1) return null;
    for (final boat in state.units) {
      if (boat.ownerID == unit.ownerID &&
          boat.position == target &&
          NavalRules.capacity(boat.type) > (state.cargo[boat.id]?.length ?? 0) &&
          (state.cargo[boat.id]?.length ?? 0) < NavalRules.capacity(boat.type)) {
        return boat;
      }
    }
    return null;
  }

  /// All tiles [unit] can reach with its remaining action points: by walking
  /// (boats: sailing), onto a boat next to it, or, for a passenger, onto land
  /// beside its boat.
  static List<Position> validMoves(GameState state, Unit unit) {
    if (state.isEmbarked(unit.id)) {
      final boat = state.units.where((b) => (state.cargo[b.id] ?? const []).contains(unit.id)).firstOrNull;
      if (boat == null) return [];
      return [
        for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)])
          if (NavalRules.canLandOn(state, unit.ownerID, Position(x: boat.position.x + d.$1, y: boat.position.y + d.$2)))
            Position(x: boat.position.x + d.$1, y: boat.position.y + d.$2),
      ];
    }
    if (!unit.canAct) return [];
    final moves = PathFinder.reachable(state, unit, unit.actionsLeft)
        .keys
        .where((p) => p != unit.position)
        .toList();
    if (!unit.isNaval) {
      for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final p = Position(x: unit.position.x + d.$1, y: unit.position.y + d.$2);
        if (boardableBoat(state, unit, p) != null) moves.add(p);
      }
    }
    return moves;
  }
}
