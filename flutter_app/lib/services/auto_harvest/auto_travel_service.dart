import 'package:game_core/game_core.dart';
// The AI's own map helper: how its units walk to a far goal turn by turn.
// ignore: implementation_imports
import 'package:game_core/src/agents/rule_based/map_scan.dart';

import 'auto_harvest_service.dart';
import 'auto_order.dart';

/// Why a destination cannot be given to a unit.
enum TravelRefusal {
  /// Not a unit of the current, human player.
  notYours,

  /// Aircraft (fuel) and units on board a boat are not sent this way.
  notSupported,

  /// The unit cannot stand on that tile (water for a land unit, land for a
  /// boat, a foreign building).
  cannotEnter,

  /// Farther than [AutoTravelService.maxDistance].
  tooFar,

  /// The unit already stands there.
  alreadyThere,
}

/// What the game knows about a trip before it starts.
class TravelEstimate {
  /// Steps along the route, or null if no complete route was found (the unit
  /// then heads for the reachable tile closest to the destination, as the AI
  /// does).
  final int? steps;

  /// Turns until arrival (the first one with the actions left now), or null
  /// without a route.
  final int? turns;

  const TravelEstimate(this.steps, this.turns);
}

/// Plans "travel" orders: a unit of the human player walks to a destination
/// over several turns, choosing its way each turn as the rule-based AI moves
/// its own units ([MapScan.stepToward]: the shortest route as far as the
/// action points go; without a complete route, the reachable tile closest to
/// the goal). Civilians keep out of enemy reach on the way, as the AI keeps its
/// units out of danger tiles.
///
/// Pure: reads the game state and returns ordinary [MoveUnit] commands, worked
/// out with the movement rule itself.
class AutoTravelService {
  AutoTravelService._();

  /// The farthest destination (Manhattan distance) a unit can be sent to.
  static const int maxDistance = 60;

  /// Nodes for one route search (the AI uses 3000 to 8000 for far goals).
  static const int routeNodes = 6000;

  /// Turns without getting closer before the order is given up.
  static const int maxStuckTurns = 3;

  /// Whether [unit] can be given a travel order at all.
  static bool supports(GameState state, Unit unit) => !unit.isAir && !state.isEmbarked(unit.id);

  /// Why [unit] cannot be sent to [destination] now, or null if it can.
  static TravelRefusal? check(GameState state, Unit unit, Position destination) {
    if (unit.ownerID != state.currentPlayerId || !state.isHumanPlayer(unit.ownerID)) {
      return TravelRefusal.notYours;
    }
    if (!supports(state, unit)) return TravelRefusal.notSupported;
    if (unit.position == destination) return TravelRefusal.alreadyThere;
    if (unit.position.manhattanDistance(destination) > maxDistance) return TravelRefusal.tooFar;
    if (!canStandOn(state, unit, destination)) return TravelRefusal.cannotEnter;
    return null;
  }

  /// Whether [unit] could ever end a move on [p] (terrain and buildings; a
  /// unit standing there may move away).
  static bool canStandOn(GameState state, Unit unit, Position p) {
    final tile = state.map.getTile(p);
    if (unit.isNaval) {
      if (tile.type != TileType.water || state.hasDamAt(p)) return false;
    } else if (!tile.isWalkable && !state.hasDamAt(p)) {
      return false;
    }
    final building = state.getBuildingAt(p);
    return building == null || building.ownerID == unit.ownerID;
  }

  /// How long the trip of [unit] to [destination] takes, by the route the
  /// path finder finds now.
  static TravelEstimate estimate(GameState state, Unit unit, Position destination) {
    final route = PathFinder.path(state, unit, destination, maxNodes: routeNodes);
    if (route == null) return const TravelEstimate(null, null);
    final steps = route.length;
    if (steps == 0) return const TravelEstimate(0, 0);
    final first = unit.actionsLeft;
    if (steps <= first) return TravelEstimate(steps, first > 0 ? 1 : 2);
    final per = unit.maxActions < 1 ? 1 : unit.maxActions;
    final rest = steps - first;
    return TravelEstimate(steps, (first > 0 ? 1 : 0) + (rest + per - 1) ~/ per);
  }

  /// The commands for [unitId] this turn on its way to the order's
  /// destination, and the state they lead to. [dropped] holds the unit when
  /// it has arrived (or is gone): its order is done.
  static UnitPlan planUnit(GameState state, String playerId, String unitId, AutoOrder order) {
    final steps = <AutoStep>[];
    final notices = <AutoNotice>[];
    final goal = order.destination;
    final unit = GameState.unitById(state.units, unitId);
    if (goal == null) return UnitPlan(steps, notices, const {}, state);
    if (unit == null || unit.ownerID != playerId) return UnitPlan(steps, notices, {unitId}, state);
    if (!state.isHumanPlayer(playerId)) return UnitPlan(steps, notices, const {}, state);
    final name = unit.spec.name;
    if (unit.position == goal) {
      notices.add(AutoNotice(unitId, AutoNoticeKind.arrived, '$name arrived at (${goal.x}, ${goal.y})'));
      return UnitPlan(steps, notices, {unitId}, state);
    }
    if (!canStandOn(state, unit, goal)) {
      notices.add(AutoNotice(unitId, AutoNoticeKind.removed, '$name: (${goal.x}, ${goal.y}) cannot be reached any more'));
      return UnitPlan(steps, notices, {unitId}, state);
    }
    if (!unit.canAct || state.isEmbarked(unitId) || unit.isAir) return UnitPlan(steps, notices, const {}, state);

    final enemies = AutoHarvestService.enemiesOf(state, playerId);
    if (unit.isCombatUnit) {
      // A fighter is not walked into a fight: with an enemy in reach the
      // player decides.
      if (enemies.any((e) => e.position.manhattanDistance(unit.position) <= _reachOf(unit))) {
        notices.add(AutoNotice(unitId, AutoNoticeKind.enemyNear, '$name stopped: enemy in reach'));
        return UnitPlan(steps, notices, const {}, state);
      }
    } else if (enemies.any((e) => e.position.manhattanDistance(unit.position) <= AutoHarvestService.dangerRadius)) {
      notices.add(AutoNotice(unitId, AutoNoticeKind.enemyNear, '$name stopped: enemy near'));
      return UnitPlan(steps, notices, const {}, state);
    }

    // Civilians keep out of enemy reach, as the AI keeps out of danger tiles
    // (the goal itself excepted: the player chose it). Like the AI, a unit
    // goes along its route only as far as it is safe and waits there.
    final danger = unit.isCombatUnit || enemies.isEmpty
        ? null
        : (Position p) => p != goal && AutoHarvestService.inEnemyReach(p, enemies);
    final step = MapScan(state, danger: danger).stepToward(unit, goal);
    if ((step == null || step == unit.position) &&
        danger != null &&
        MapScan(state).stepToward(unit, goal) != null) {
      notices.add(AutoNotice(unitId, AutoNoticeKind.enemyNear, '$name stopped: enemy on the way'));
      return UnitPlan(steps, notices, const {}, state);
    }
    if (step == null || step == unit.position) {
      notices.add(AutoNotice(unitId, AutoNoticeKind.blocked, '$name: the way to (${goal.x}, ${goal.y}) is blocked, waiting'));
      return UnitPlan(steps, notices, const {}, state);
    }
    final r = MovementRules.moveUnit(state, playerId, unitId, step);
    if (!r.ok) {
      notices.add(AutoNotice(unitId, AutoNoticeKind.blocked, '$name: the way to (${goal.x}, ${goal.y}) is blocked, waiting'));
      return UnitPlan(steps, notices, const {}, state);
    }
    steps.add(AutoStep(unitId, MoveUnit(playerId, unitId, step)));
    if (step == goal) {
      notices.add(AutoNotice(unitId, AutoNoticeKind.arrived, '$name arrived at (${goal.x}, ${goal.y})'));
      return UnitPlan(steps, notices, {unitId}, r.state);
    }
    return UnitPlan(steps, notices, const {}, r.state);
  }

  /// How far a fighter can strike in its next turn (as the AI reckons it).
  static int _reachOf(Unit u) => u.maxActions - 1 + (u.combatCapability?.attackRange ?? 1);
}
