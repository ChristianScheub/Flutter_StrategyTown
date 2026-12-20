import '../models/list_changes.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/map/tile.dart';
import '../models/units/civilian/unit_base_classes.dart';
import '../models/units/unit.dart';
import 'action_result.dart';
import 'combat_rules.dart';
import 'diplomacy_rules.dart';
import 'engineering_rules.dart';
import 'naval_rules.dart';
import 'path_finder.dart';
import 'rule_helpers.dart';
import 'terrain_events.dart';
import 'border_crossing.dart';

class MovementRules {
  MovementRules._();

  /// Moves a unit to [target] along a walkable route. Every step costs one
  /// action point; terrain, hostile walls and hostile units block the route.
  /// A fighter that ends on a hostile building (not a tower, fortress or
  /// flak tower, which have to be attacked) takes it over.
  static ActionResult moveUnit(
      GameState state, String playerId, String unitId, Position target) {
    final (unit, err) = RuleLookup.ownedUnit(state, playerId, unitId);
    if (unit == null) return ActionResult.fail(state, err!);
    if (!unit.canAct) return ActionResult.fail(state, ActionError.cannotAct);
    // A boat on the seabed of a drought cannot sail until the water is back.
    if (unit.isNaval && TerrainEvents.stranded(state, unit)) return ActionResult.fail(state, ActionError.stranded);
    final targetTile = state.map.getTile(target);
    final landOk = targetTile.isWalkable || state.hasDamAt(target);
    if (unit.isAir) {
      // Aircraft fly anywhere.
    } else if (unit.isNaval ? targetTile.type != TileType.water || state.hasDamAt(target) : !landOk) {
      return ActionResult.fail(state, ActionError.notWalkable);
    }
    if (unit.position.manhattanDistance(target) > unit.actionsLeft) {
      return ActionResult.fail(state, ActionError.outOfRange);
    }
    // Hostile units must be attacked, not walked onto.
    if (PathFinder.blocked(state, unit, target)) {
      return ActionResult.fail(state, ActionError.occupied);
    }
    final hostileBuilding =
        unit.isAir ? null : CombatRules.hostileBuildingAt(state, playerId, target);
    if (hostileBuilding != null && CombatRules.fallsByDamage(hostileBuilding)) {
      // Not to be entered: only attacked (breached, then taken or demolished).
      return ActionResult.fail(state, ActionError.occupied);
    }
    final steps = PathFinder.reachable(state, unit, unit.actionsLeft)[target];
    if (steps == null) {
      // Close enough but no route: the border, a wall, a hostile building or terrain is in the way.
      return ActionResult.fail(state, BorderCrossing.closesTheWay(state, unit, target) ? ActionError.borderClosed : ActionError.noPath);
    }


    // Sea mines: an enemy mine on the way stops a boat there and hurts it; a
    // minesweeper clears every mine it sails over.
    var end = target;
    var used = steps;
    var mines = state.mines;
    var hit = false;
    if (unit.isNaval && mines.isNotEmpty) {
      final route = PathFinder.path(state, unit, target) ?? const <Position>[];
      for (var i = 0; i < route.length; i++) {
        final key = GameState.mineKey(route[i]);
        final owner = mines[key];
        if (owner == null || owner == playerId || !DiplomacyRules.atWar(state, playerId, owner)) continue;
        mines = {...mines}..remove(key);
        if (unit.type == UnitType.minesweeper) continue; // defused safely
        end = route[i];
        used = i + 1;
        hit = true;
        break;
      }
    }

    var units = state.units.sublist(0); // a copy (sublist copies in one go)
    final replaced = GameState.placesOf(state.units, unit.id);
    for (final i in replaced) {
      final u = units[i];
      units[i] = u.copyWith(position: end, actionsLeft: hit ? 0 : u.actionsLeft - used);
    }
    ListChanges.replaced(units, state.units, replaced);
    if (hit) units = units.map((u) => u.id == unit.id ? _hurt(u, EngineeringRules.mineDamage) : u).whereType<Unit>().toList();
    // Passengers travel with their boat.
    final carried = state.cargo[unit.id] ?? const <String>[];
    final withCargo = carried.isEmpty
        ? units
        : units.map((u) => carried.contains(u.id) ? u.copyWith(position: end) : u).toList();
    final moved = state.copyWith(units: withCargo, mines: mines);
    if (hostileBuilding != null && !hit) {
      return ActionResult.ok(CombatRules.captureBuilding(moved, hostileBuilding, playerId));
    }
    return ActionResult.ok(moved);
  }

  /// [unit] with [damage] taken (null when it does not survive).
  static Unit? _hurt(Unit unit, int damage) {
    final cap = unit.combatCapability;
    final left = unit.currentHealth - damage;
    if (left <= 0) return null;
    if (cap != null) return unit.copyWith(combatCapability: cap.copyWith(currentHealth: left));
    return (unit as CivilianUnit).copyWithBase(currentHealth: left);
  }

  /// Whether [unit] could move to [target] right now (standing still counts).
  static bool isValidMove(GameState state, Unit unit, Position target) {
    if (unit.position == target) return true;
    if (!unit.canAct && !state.isEmbarked(unit.id)) return false;
    return validMoves(state, unit).contains(target);
  }

  /// The boat of [unit]'s owner on [target] that the unit could step on, if any.
  static Unit? boardableBoat(GameState state, Unit unit, Position target) {
    if (unit.isNaval || unit.isAir || state.isEmbarked(unit.id) || !unit.canAct) return null;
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
    if (!unit.isNaval && !unit.isAir) {
      for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final p = Position(x: unit.position.x + d.$1, y: unit.position.y + d.$2);
        if (boardableBoat(state, unit, p) != null) moves.add(p);
      }
    }
    return moves;
  }
}
