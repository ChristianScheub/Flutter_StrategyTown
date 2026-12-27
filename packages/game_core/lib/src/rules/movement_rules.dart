import '../models/list_changes.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/map/tile.dart';
import '../models/units/civilian/unit_base_classes.dart';
import '../models/units/unit.dart';
import 'action_result.dart';
import 'air/air_bases.dart';
import 'air_rules.dart';
import 'combat_rules.dart';
import 'covert_rules.dart';
import 'diplomacy_rules.dart';
import 'engineering_rules.dart';
import 'fog_of_war.dart';
import 'naval_rules.dart';
import 'path_finder.dart';
import 'rule_helpers.dart';
import 'research_rules.dart';
import 'era_rules.dart';
import 'stealth_rules.dart';
import 'terrain_events.dart';
import 'territory.dart';
import 'territory_rules.dart';
import 'border_crossing.dart';
import 'swim_rules.dart';

class MovementRules {
  MovementRules._();

  static int strideOf(GameState state, Unit unit) =>
      unit.isNaval || unit.isAir || unit.spec.expendable || unit.type == UnitType.virtualTower || state.isEmbarked(unit.id)
          ? 1
          : ResearchRules.landStride(state.researchOf(unit.ownerID));

  /// The tiles of other than own land that [unit] can still walk, [reserve] whole actions held back. Own land goes twice as far.
  static int reachBudget(GameState state, Unit unit, {int reserve = 0}) =>
      _budget(state, unit, reserve) ~/ 2;

  /// The most tiles [unit] can still walk: what it would do on own land alone (twice [reachBudget], where its owner holds land).
  static int maxReach(GameState state, Unit unit, {int reserve = 0}) => Territory.of(state).owners.contains(unit.ownerID)
      ? _budget(state, unit, reserve)
      : reachBudget(state, unit, reserve: reserve);

  /// What [unit] has left to walk with, in half tiles.
  static int _budget(GameState state, Unit unit, int reserve) =>
      (unit.moveHalves - 2 * reserve) * strideOf(state, unit);

  /// What the steps of [route] cost, in half tiles: 1 onto own land, 2 else.
  static int routeCost(GameState state, Unit unit, Iterable<Position> route) {
    final land = Territory.of(state);
    var cost = 0;
    for (final p in route) {
      cost += land.ownerIdAt(p.x, p.y) == unit.ownerID ? 1 : 2;
    }
    return cost;
  }

  /// Whether [unit] can walk the whole of [route] now.
  static bool fitsNow(GameState state, Unit unit, List<Position> route) =>
      routeCost(state, unit, route) <= _budget(state, unit, 0) &&
      // A step into water is the last one of a turn.
      (!SwimRules.canSwim(state, unit) ||
          !route.take(route.length - 1).any((p) => SwimRules.isOpenWater(state, p)));

  static int fullReach(GameState state, Unit unit) =>
      unit.maxActions * strideOf(state, unit);

  /// Estimate a rival's stride from its public era.
  static int observedStride(GameState state, String viewer, Unit unit, {Set<String>? visibleRivals}) {
    if (unit.isAir || unit.isNaval || unit.spec.expendable || unit.type == UnitType.virtualTower ||
        state.isEmbarked(unit.id)) {
      return 1;
    }
    if (unit.ownerID == viewer) return strideOf(state, unit);
    final visible = visibleRivals ?? EraRules.visibleRivals(state, viewer);
    return visible.contains(unit.ownerID) && EraRules.eraOf(state, unit.ownerID) >= 6 ? 2 : 1;
  }

  /// Cut a route at the action budget. A shore builder must stop on the
  /// last land tile instead of entering the water it plans to build on.
  static Position? legEnd(GameState state, Unit unit, List<Position> route,
      {int reserve = 0, bool stopBeforeGoal = false}) {
    final budget = _budget(state, unit, reserve);
    final land = Territory.of(state);
    Position? end;
    var cost = 0;
    for (var i = 0; i < route.length - (stopBeforeGoal ? 1 : 0); i++) {
      cost += land.ownerIdAt(route[i].x, route[i].y) == unit.ownerID ? 1 : 2;
      if (cost > budget) break;
      end = route[i];
      if (SwimRules.swimsOnto(state, unit, route[i])) break;
    }
    return end;
  }

  /// The half action points a walk of [halfTiles] uses.
  static int _halfPoints(int halfTiles, int stride) => (halfTiles + stride - 1) ~/ stride;

  /// The whole actions of [unit] that walking [route] takes (`actionsLeft` goes down by them; a held half point pays first).
  static int walkCost(GameState state, Unit unit, List<Position> route) =>
      (_halfPoints(routeCost(state, unit, route), strideOf(state, unit)) - (unit.halfPoint ? 1 : 0) + 1) ~/ 2;

  /// Entering closed territory requires confirmation. A stealth unit already
  /// inside must be able to leave without declaring war (6.2.3 rule 9).
  static bool continuesCovertly(GameState state, Unit unit) =>
      unit.spec.stealth != null && TerritoryRules.isClosedAt(state, unit.ownerID, unit.position);

  /// Moves a unit to [target] along a walkable route. Walking costs actions according to the unit's stride; terrain, hostile walls and hostile units block the route.
  /// A fighter that ends on a hostile building (not a tower, fortress or
  /// flak tower, which have to be attacked) takes it over.
  ///
  /// With [covert] (the flag of the command `MoveUnit`, 6.2.3 rule 1) a unit with a stealth treats closed land as closed on the tiles with a
  /// building of the land owners only; a covert move that crossed closed land and ended outside it is checked by `CovertRules.checkPath`
  /// (an incident when the land owner's side would have found the unit on the way). The flag is ignored for every other unit.
  static ActionResult moveUnit(
      GameState state, String playerId, String unitId, Position target, {bool covert = false}) {
    final (unit, err) = RuleLookup.ownedUnit(state, playerId, unitId);
    if (unit == null) return ActionResult.fail(state, err!);
    // Aircraft with a base only fly air orders from it.
    if (unit.spec.expendable || AirBases.isBased(unit)) return ActionResult.fail(state, ActionError.wrongUnitType);
    final cov = covert && unit.spec.stealth != null;
    if (!unit.canMove) return ActionResult.fail(state, ActionError.cannotAct);
    // A boat on the seabed of a drought cannot sail until the water is back.
    if (unit.isNaval && TerrainEvents.stranded(state, unit)) return ActionResult.fail(state, ActionError.stranded);
    final targetTile = state.map.getTile(target);
    final landOk = targetTile.isWalkable || CombatRules.damAt(state, target) || SwimRules.swimsOnto(state, unit, target);
    if (unit.isAir) {
      // Aircraft fly anywhere.
    } else if (unit.isNaval ? targetTile.type != TileType.water || CombatRules.damAt(state, target) : !landOk) {
      return ActionResult.fail(state, ActionError.notWalkable);
    }
    if (unit.position.manhattanDistance(target) > maxReach(state, unit)) {
      return ActionResult.fail(state, ActionError.outOfRange);
    }
    // Two own carriers may not share a tile: the base of an aircraft would be unclear.
    if (unit.spec.hangar > 0 && target != unit.position && AirBases.carrierAt(state, playerId, target) != null) {
      return ActionResult.fail(state, ActionError.occupied);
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
    final costs = PathFinder.moveCosts(state, unit, covert: cov);
    final cost = costs[target];
    if (cost == null) {
      // Close enough but no route: the border, a wall, a hostile building or terrain is in the way.
      if (BorderCrossing.closesTheWay(state, unit, target, covert: cov)) return ActionResult.fail(state, ActionError.borderClosed);
      // Farther than it goes on other than own land: too far, however the way runs.
      return ActionResult.fail(state,
          unit.position.manhattanDistance(target) > reachBudget(state, unit) ? ActionError.outOfRange : ActionError.noPath);
    }


    // The bump (6.2.2 rule 10): the path finder lets a stealth unit that no detector of the mover's side found count as a free tile, so the
    // move was not refused and nothing revealed it; the route is walked here, tile by tile, and the mover stops on the last free tile (it stays
    // where it is when the first tile of the route is the occupied one), loses its remaining actions, and both units are exposed. Only at
    // war and only inside the layer, as the path finder blocks. Sea mines: an enemy mine on the way stops a boat there and hurts it; a
    // minesweeper clears every mine it sails over. The first thing on the route decides.
    final stride = strideOf(state, unit);
    var end = target;
    var used = _halfPoints(cost, stride);
    var mines = state.mines;
    var hit = false;
    var walkedOnMine = 0;
    var bumped = const <String>[];
    final concealed = StealthRules.anyStealth(state.units)
        ? StealthRules.concealedFrom(state, Vision.sideOf(state, playerId))
        : const <String>{};
    List<Position>? route;
    if (concealed.isNotEmpty || (unit.isNaval && mines.isNotEmpty) || cov) {
      route = PathFinder.path(state, unit, target, covert: cov);
      // The shortest way may not be the cheapest one, or be more than the unit can pay for.
      if (route == null || !fitsNow(state, unit, route)) {
        route = PathFinder.cheapestRoute(state, unit, costs, target, covert: cov);
      }
      for (var i = 0; i < route.length; i++) {
        if (concealed.isNotEmpty) {
          final there = _concealedEnemiesAt(state, unit, concealed, route[i]);
          if (there.isNotEmpty) {
            bumped = there;
            end = i == 0 ? unit.position : route[i - 1];
            used = _halfPoints(routeCost(state, unit, route.take(i)), stride);
            break;
          }
        }
        if (!unit.isNaval || mines.isEmpty) continue;
        final key = GameState.mineKey(route[i]);
        final owner = mines[key];
        if (owner == null || owner == playerId || !DiplomacyRules.atWar(state, playerId, owner)) continue;
        mines = {...mines}..remove(key);
        if (unit.type == UnitType.minesweeper || unit.type == UnitType.unmannedSubmarine) {
          continue; // defused safely
        }
        end = route[i];
        used = _halfPoints(routeCost(state, unit, route.take(i + 1)), stride);
        walkedOnMine = i + 1;
        hit = true;
        break;
      }
    }

    // A carrier stopped on the way does not stay on another of its owner's: it stays where it was.
    if (unit.spec.hangar > 0 && end != target && end != unit.position && AirBases.carrierAt(state, playerId, end) != null) {
      end = unit.position;
    }
    var units = state.units.sublist(0); // a copy (sublist copies in one go)
    final replaced = GameState.placesOf(state.units, unit.id);
    for (final i in replaced) {
      final u = units[i];
      final left = hit || bumped.isNotEmpty ? 0 : u.moveHalves - used;
      units[i] = u.copyWith(position: end, actionsLeft: left ~/ 2, halfPoint: left.isOdd);
    }
    ListChanges.replaced(units, state.units, replaced);
    if (hit) units = units.map((u) => u.id == unit.id ? _hurt(u, EngineeringRules.mineDamage) : u).whereType<Unit>().toList();
    // Passengers travel with their boat.
    final carried = state.cargo[unit.id] ?? const <String>[];
    final withCargo = carried.isEmpty
        ? units
        : units.map((u) => carried.contains(u.id) ? u.copyWith(position: end) : u).toList();
    var moved = state.copyWith(units: withCargo, mines: mines);
    // The aircraft based on a carrier move with it (and what their transport planes carry). A carrier sunk on the way takes
    // none along: they are left where it set out, without a base ([AirLosses.settle]).
    if (unit.spec.hangar > 0 && end != unit.position && GameState.unitById(moved.units, unit.id) != null) {
      final based = {for (final a in AirBases.aircraftAt(state, unit.ownerID, unit.position)) a.id};
      if (based.isNotEmpty) {
        final along = {...based, for (final id in based) ...?state.cargo[id]};
        moved = moved.copyWith(units: [for (final u in moved.units) along.contains(u.id) ? u.copyWith(position: end) : u]);
      }
    }
    // A covert move that crossed closed land and ended outside it is judged here (the round-end check would not see it): the way it went is
    // the route up to where it stopped.
    if (cov && route != null && route.isNotEmpty) {
      final walked = hit ? walkedOnMine : (bumped.isNotEmpty ? (end == unit.position ? 0 : route.indexOf(end) + 1) : route.length);
      moved = CovertRules.checkPath(moved, unit, route.sublist(0, walked.clamp(0, route.length)));
    }
    // A stealth unit that hit a mine, or that bumped into another or was bumped into, is exposed for two rounds (6.2.2 rule 6); one without
    // a capability (the unarmed spy and drone) cannot be.
    if (hit && unit.spec.stealth != null) moved = StealthRules.expose(moved, [unit.id]);
    if (bumped.isNotEmpty) moved = StealthRules.expose(moved, [unit.id, ...bumped]);
    if (hostileBuilding != null && !hit && bumped.isEmpty) {
      return ActionResult.ok(CombatRules.captureBuilding(moved, hostileBuilding, playerId));
    }
    return ActionResult.ok(moved);
  }

  /// The unit list of [state] with the units of [unitIds] moved to [target] like [templateId] was (from [before] to
  /// [state]), and how many of them were: from the first on, for as long as each stands as the template's unit stood.
  /// Only what [moveUnit] changes about the unit itself; the caller sees that the template changed nothing else.
  static (List<Unit>, int) moveAlike(
      GameState before, GameState state, String templateId, Position target, List<String> unitIds) {
    final none = (state.units, 0);
    final was = GameState.unitById(before.units, templateId), now = GameState.unitById(state.units, templateId);
    if (was == null || now == null || now.position != target || state.cargo.containsKey(templateId) || was.spec.hangar > 0) {
      return none;
    }
    if (now.moveHalves >= was.moveHalves) return none;
    final units = state.units.sublist(0);
    final replaced = <int>[];
    var moved = 0;
    for (final id in unitIds) {
      final places = GameState.placesOf(state.units, id);
      if (places.length != 1) break;
      final i = places.first;
      final u = units[i];
      if (u.ownerID != was.ownerID ||
          u.type != was.type ||
          u.position != was.position ||
          u.actionsLeft != was.actionsLeft ||
          u.halfPoint != was.halfPoint ||
          state.isEmbarked(id) ||
          state.cargo.containsKey(id)) {
        break;
      }
      units[i] = u.copyWith(position: target, actionsLeft: now.actionsLeft, halfPoint: now.halfPoint);
      replaced.add(i);
      moved++;
    }
    if (moved == 0) return none;
    ListChanges.replaced(units, state.units, replaced..sort());
    return (units, moved);
  }

  /// The ids of the units concealed from the mover's side that stand on [at], of a player the mover is at war with, in the mover's layer
  /// and not on board: what the mover bumps into (6.2.2 rule 10).
  static List<String> _concealedEnemiesAt(GameState state, Unit mover, Set<String> concealed, Position at) {
    final places = CombatRules.unitPlacesAt(state.units, at.x, at.y);
    if (places == null) return const [];
    final out = <String>[];
    for (final i in places) {
      final u = state.units[i];
      if (!concealed.contains(u.id) || u.isAir != mover.isAir || state.isEmbarked(u.id)) continue;
      if (DiplomacyRules.atWar(state, mover.ownerID, u.ownerID)) out.add(u.id);
    }
    return out;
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
    if (!unit.canMove && !state.isEmbarked(unit.id)) return false;
    return validMoves(state, unit).contains(target);
  }

  /// The boat of [unit]'s owner on [target] that the unit could step on, if any.
  static Unit? boardableBoat(GameState state, Unit unit, Position target) {
    // A stealth unit is no passenger (6.2.2 rule 12).
    if (unit.isNaval || unit.isAir || unit.spec.stealth != null || state.isEmbarked(unit.id) || !unit.canAct) return null;
    if (unit.position.manhattanDistance(target) != 1) return null;
    // Only the units on the tile are looked at (a tile's places come in no order: the first boat in the list counts).
    final units = state.units;
    final here = CombatRules.unitPlacesAt(units, target.x, target.y);
    if (here == null) return null;
    var first = units.length;
    for (final i in here) {
      final boat = units[i];
      if (i < first &&
          boat.ownerID == unit.ownerID &&
          NavalRules.capacity(boat.type) > (state.cargo[boat.id]?.length ?? 0)) {
        first = i;
      }
    }
    return first < units.length ? units[first] : null;
  }

  /// All tiles [unit] can reach with its remaining action points: by walking
  /// (boats: sailing), onto a boat next to it, or, for a passenger, onto land
  /// beside its boat.
  static List<Position> validMoves(GameState state, Unit unit) {
    if (unit.spec.expendable || AirBases.isBased(unit)) return const [];
    if (state.isEmbarked(unit.id)) {
      final boat = state.units.where((b) => (state.cargo[b.id] ?? const []).contains(unit.id)).firstOrNull;
      // Nobody leaves a plane that is not on its runway.
      if (boat == null || NavalRules.runwayMissing(state, boat)) return [];
      return [
        for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)])
          if (NavalRules.canLandOn(state, unit.ownerID, Position(x: boat.position.x + d.$1, y: boat.position.y + d.$2)))
            Position(x: boat.position.x + d.$1, y: boat.position.y + d.$2),
      ];
    }
    if (!unit.canMove) return [];
    final moves = PathFinder.moveCosts(state, unit, covert: continuesCovertly(state, unit))
        .keys
        .where((p) => p != unit.position)
        .toList();
    // Two own carriers may not share a tile.
    if (unit.spec.hangar > 0) {
      final taken = {for (final c in AirRules.carriersOf(state, unit.ownerID)) if (c.id != unit.id) c.position};
      moves.removeWhere(taken.contains);
    }
    // A tap on an own transport means boarding it, never swimming under it (the boats in reach are added below).
    if (SwimRules.canSwim(state, unit)) {
      final transports = {
        for (final b in state.units)
          if (b.ownerID == unit.ownerID && b.isNaval && NavalRules.capacity(b.type) > 0) b.position,
      };
      moves.removeWhere((p) => transports.contains(p) && SwimRules.isOpenWater(state, p));
    }
    if (!unit.isNaval && !unit.isAir) {
      for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final p = Position(x: unit.position.x + d.$1, y: unit.position.y + d.$2);
        if (boardableBoat(state, unit, p) != null) moves.add(p);
      }
    }
    return moves;
  }
}
