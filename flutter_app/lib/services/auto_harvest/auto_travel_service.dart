import 'march_service.dart';
import 'package:game_core/game_core.dart';
// The AI's own map helper: how its units walk to a far goal turn by turn.
// ignore: implementation_imports
import 'package:game_core/src/agents/rule_based/map_scan.dart';

import 'auto_harvest_service.dart';
import 'auto_order.dart';
import 'send_build.dart';
import '../../l10n/app_texts.dart';
import '../../utils/unit_names.dart';

/// Why a destination cannot be given to a unit.
enum TravelRefusal {
  /// Not a unit of the current, human player.
  notYours,

  /// Aircraft (fuel) and units on board a boat are not sent this way.
  notSupported,

  /// The unit cannot stand on that tile (water for a land unit, land for a
  /// boat, a foreign building).
  cannotEnter,

  /// The land of a player the unit's owner is at peace or in a pact with (it is closed to the unit, see `TerritoryRules`): no
  /// order can walk there; war opens it. The screen asks the war question first (`AutoTravelService.warOwners`) and gives the order
  /// after a yes, so this is only told where a war would not open a way: none can be declared (a pact, the peace lock after a treaty),
  /// or the way is not by land (the sea, a wall), or the order is given where nobody asks (the founding button, the needs panel).
  closedLand,

  /// Farther than [AutoTravelService.maxDistance].
  tooFar,

  /// The unit already stands there.
  alreadyThere,

  /// The own ship there has no free place.
  shipFull,

  /// The own ship there has no land next to it that the unit has a way to.
  shipOutOfReach,
}

/// The long routes of travelling units, kept between turns (in memory only:
/// after loading a game they are worked out again).
class TravelRoutes {
  /// [plain]: the way of the fewest tiles, for units that are walked that way (the settler autopilot), so the line shows the walk.
  TravelRoutes({this.plain = false});

  final bool plain;
  final Map<String, _Route> _byUnit = {};

  void forget(String unitId) => _byUnit.remove(unitId);

  /// Steps left on the kept route of [unitId] from [at] to [goal], or null
  /// when no route to [goal] is kept or [at] is not on it.
  int? stepsLeft(String unitId, Position at, Position goal) {
    final r = _byUnit[unitId];
    final tiles = r?.tiles;
    if (r == null || tiles == null || r.goal != goal) return null;
    final i = tiles.indexOf(at);
    return i < 0 ? null : tiles.length - 1 - i;
  }
  void clear() => _byUnit.clear();
  int get length => _byUnit.length;
}

/// The way a travelling unit is expected to walk, for the map.
class TravelRoute {
  final String unitId;
  final Position goal;

  /// The tiles still to walk, after the unit's own tile; the last is [goal].
  final List<Position> tiles;

  /// Where in [tiles] the unit should stand at the end of turn 1, 2, ...
  /// (counted as [AutoTravelService.estimateFor] counts turns); the last one
  /// is the goal.
  final List<int> turnEnds;

  const TravelRoute(this.unitId, this.goal, this.tiles, this.turnEnds);

  /// Turns until arrival.
  int get turns => turnEnds.length;
}

class _Route {
  final Position goal;

  /// The tiles from the unit's position then (first) to the goal (last);
  /// null: no route was found.
  final List<Position>? tiles;
  final int turn;
  final bool covert;

  /// Whose land was whose when it was worked out, and where the enemies in sight stood.
  final int land, enemies;
  const _Route(this.goal, this.tiles, this.turn, this.covert, this.land, this.enemies);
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
  static const int maxDistance = 500;

  /// Nodes for one search of the whole route. The AI's own searches stop at
  /// 4000 to 8000 nodes, which often finds no route beyond about 250 tiles;
  /// this many found routes of 400 tiles in 5 to 30 ms on generated maps.
  static const int routeNodes = 200000;

  /// Up to this distance the unit heads straight for the destination as the
  /// AI does; farther away it heads for a waypoint on its long route.
  static const int nearRange = 40;

  /// How far ahead on the long route the waypoint of a turn lies.
  static const int waypointAhead = 30;

  /// Turns before a route that was not found is searched for again.
  static const int retryTurns = 5;

  /// Turns without getting closer before the order is given up.
  static const int maxStuckTurns = 3;

  /// Whether [unit] can be given a travel order at all.
  static bool supports(GameState state, Unit unit) => !unit.isAir && !state.isEmbarked(unit.id);

  /// Why [unit] cannot be sent to [destination] now, or null if it can.
  static TravelRefusal? check(GameState state, Unit unit, Position destination, {bool attack = true}) {
    if (unit.ownerID != state.currentPlayerId || !state.isHumanPlayer(unit.ownerID)) {
      return TravelRefusal.notYours;
    }
    if (!supports(state, unit)) return TravelRefusal.notSupported;
    if (unit.position == destination) return TravelRefusal.alreadyThere;
    if (unit.position.manhattanDistance(destination) > maxDistance) return TravelRefusal.tooFar;
    if (!canStandOn(state, unit, destination)) {
      final foe = CombatRules.hostileBuildingAt(state, unit.ownerID, destination);
      // ([attack] false: a trip that is no order to attack, as to a rally point.)
      if (foe != null) return attack && canAssault(unit, foe) ? null : TravelRefusal.cannotEnter;
      final other = state.getBuildingAt(destination);
      // A building behind the closed border of a player at peace: the war question (nothing without a yes).
      if (attack && other != null && canAssault(unit, other) && TerritoryRules.isClosedAt(state, unit.ownerID, destination)) {
        return TravelRefusal.closedLand;
      }
      final ship = shipAt(state, unit, destination);
      if (ship == null) return TravelRefusal.cannotEnter;
      if (!hasRoom(state, ship)) return TravelRefusal.shipFull;
      return boardingTile(state, unit, ship) == null ? TravelRefusal.shipOutOfReach : null;
    }
    if (!MovementRules.continuesCovertly(state, unit) && TerritoryRules.isClosedAt(state, unit.ownerID, destination)) return TravelRefusal.closedLand;
    return null;
  }

  /// The ship of the unit's owner on [p] that [unit] could board (one with a free place first), or null.
  static Unit? shipAt(GameState state, Unit unit, Position p) {
    if (unit.isNaval || unit.isAir || unit.spec.stealth != null) return null;
    Unit? full;
    for (final u in state.units) {
      if (u.position != p || u.ownerID != unit.ownerID || !u.isNaval || NavalRules.capacity(u.type) == 0) continue;
      if (hasRoom(state, u)) return u;
      full = u;
    }
    return full;
  }

  static bool hasRoom(GameState state, Unit ship) => NavalRules.capacity(ship.type) > (state.cargo[ship.id]?.length ?? 0);

  /// The land tile next to [ship] that [unit] walks to for boarding: the nearest one it has a way to. Null: the ship is out of reach.
  static Position? boardingTile(GameState state, Unit unit, Unit ship) {
    if (unit.position.manhattanDistance(ship.position) <= 1) return unit.position;
    final beside = [
      for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)])
        Position(x: ship.position.x + d.$1, y: ship.position.y + d.$2),
    ]..removeWhere((p) => !canStandOn(state, unit, p) || TerritoryRules.isClosedAt(state, unit.ownerID, p));
    beside.sort((a, b) => unit.position.manhattanDistance(a).compareTo(unit.position.manhattanDistance(b)));
    for (final p in beside) {
      if (routeFor(state, unit, p) != null) return p;
    }
    return null;
  }

  /// The turns, after what the unit can still do now, until [unit] is on board [ship]: the walk to the tile next to it, and one more
  /// turn when no action is left there to step on with. Null: no way there.
  static int? boardingTurns(GameState state, Unit unit, Unit ship) {
    final beside = boardingTile(state, unit, ship);
    return beside == null ? null : turnsToAct(state, unit, beside);
  }

  /// Where the way of [unit] to [goal] ends on land: [goal] itself, or the tile next to the own ship lying there.
  static Position landGoal(GameState state, Unit unit, Position goal) {
    if (canStandOn(state, unit, goal)) return goal;
    final foe = CombatRules.hostileBuildingAt(state, unit.ownerID, goal);
    if (foe != null && canAssault(unit, foe)) return assaultTile(state, unit, foe) ?? goal;
    final ship = shipAt(state, unit, goal);
    return ship == null ? goal : boardingTile(state, unit, ship) ?? goal;
  }

  /// Whether [unit] can be sent against [building]: a land fighter that takes it by walking in, or whose attack hurts or takes it. Never a
  /// nuclear weapon or a unit that is used up by striking.
  static bool canAssault(Unit unit, Building building) {
    final spec = unit.spec;
    if (unit.combatCapability == null || unit.isAir || unit.isNaval || spec.nuclearBlast || spec.expendable || spec.role == CombatRole.gas) {
      return false;
    }
    return CombatRules.fallsByDamage(building) || building is Wall || unit.isSiege || unit.canCapture;
  }

  /// The tile [unit] goes to against [building]: onto it where walking in takes it, else the nearest tile it can strike it from and has
  /// a way to. Null: none.
  static Position? assaultTile(GameState state, Unit unit, Building building) {
    // The screens ask at every rebuild: one search per game state.
    final asked = _spots[state] ??= {};
    final key = (unit.id, unit.position, building.position);
    if (asked.containsKey(key)) return asked[key];
    return asked[key] = _assaultTile(state, unit, building);
  }

  static final Expando<Map<(String, Position, Position), Position?>> _spots = Expando();

  static Position? _assaultTile(GameState state, Unit unit, Building building) {
    final at = building.position;
    if (unit.canCapture && !unit.isSiege && !CombatRules.fallsByDamage(building) && building is! Wall) return at;
    final cap = unit.combatCapability!;
    if (cap.canAttackAt(unit.position, at)) return unit.position;
    final range = cap.attackRange;
    final spots = [
      for (var dx = -range; dx <= range; dx++)
        for (var dy = -range; dy <= range; dy++)
          Position(x: at.x + dx, y: at.y + dy),
    ]..removeWhere((p) => p == at || !cap.canAttackAt(p, at) || !canStandOn(state, unit, p));
    spots.sort((a, b) => unit.position.manhattanDistance(a).compareTo(unit.position.manhattanDistance(b)));
    for (final p in spots.take(8)) {
      if (routeFor(state, unit, p) != null) return p;
    }
    return null;
  }

  /// Whether an attack order waits because [unit] standing on [at] would be destroyed by the enemy's fire at the end of this round
  /// or of the next: waiting within reach does not save a unit, so it is told while a turn is left to take it away. Fired
  /// as the round's end fires it (towers, fortresses, flak towers, with their shots and researched range), with every shot that can
  /// reach going to this unit: its comrades may have moved by then.
  static bool tooRisky(GameState state, Unit unit, Position at) {
    final moved = unit.copyWith(position: at);
    var world = state.copyWith(units: [
      for (final u in state.units)
        if (u.id == unit.id) moved else if (u.ownerID != unit.ownerID) u,
    ]);
    // Two rounds' fire.
    for (final b in [...state.buildings, ...state.buildings]) {
      if (!DiplomacyRules.atWar(state, unit.ownerID, b.ownerID)) continue;
      final DefensiveTower? tower = b.type == BuildingType.fortress
          // (made directly, not with create: a check draws no id from the game's random numbers)
          ? DefensiveTower(id: '', position: b.position, level: b.level, baseAttackValue: TowerBalance.baseAttack, ownerID: b.ownerID)
          : (b is DefensiveTower ? b : null);
      final bonus = ResearchRules.towerRangeBonus(world, b.ownerID);
      if (b is FlakTower) {
        world = b.performAutoAttack(world, rangeBonus: bonus);
      } else if (tower != null) {
        world = tower.performAutoAttack(world, rangeBonus: bonus);
      }
      if (GameState.unitById(world.units, unit.id) == null) return true;
    }
    return false;
  }

  /// The turns, after what the unit can still do now, until it can act from [at] (step on a ship, attack). Null: no way there.
  static int? turnsToAct(GameState state, Unit unit, Position at) {
    if (at == unit.position) return unit.canAct ? 0 : 1;
    final route = routeFor(state, unit, at);
    if (route == null) return null;
    final stride = MovementRules.strideOf(state, unit);
    final costs = stepCosts(state, unit, route);
    final per = (unit.maxActions < 1 ? 1 : unit.maxActions) * 2 * stride;
    var left = unit.canMove ? unit.moveHalves * stride : per;
    // A turn that begins with the walk is one still to come when nothing is left now.
    var turns = unit.canMove ? 0 : 1;
    for (final cost in costs) {
      if (cost == swimStep) {
        if (left < 2) {
          turns++;
          left = per;
        }
        left = 0;
        continue;
      }
      if (cost > left) {
        turns++;
        left = per;
      }
      left -= cost;
    }
    // Acting takes a whole point.
    return left < 2 * stride ? turns + 1 : turns;
  }

  /// The turns until [unit] attacks (or takes) the building on [goal].
  static int? assaultTurns(GameState state, Unit unit, Position goal) {
    final building = state.getBuildingAt(goal);
    final tile = building == null ? null : assaultTile(state, unit, building);
    if (tile == null) return null;
    if (tile != goal) return turnsToAct(state, unit, tile);
    final route = routeFor(state, unit, goal);
    return route == null ? null : estimateFor(unit, route.length, stride: MovementRules.strideOf(state, unit), costs: stepCosts(state, unit, route)).turns;
  }

  /// The owners at peace whose land the way of [units] to [goal] leads over once war is declared on them: what the war question of a
  /// trip asks (see `BorderCrossing.ownersToCross`; the trip is searched as long as the orders are, [routeNodes]). Empty when no border
  /// is in the way, when the units can go round the land of the others, or when no war could open a way (a pact, the peace lock after
  /// a treaty, the sea, a wall). Units that cannot be sent are left out; units that would search the same way (the same tile and the
  /// same kind of movement, as a troop does) search it once.
  static Set<String> warOwners(GameState state, Iterable<Unit> units, Position goal) {
    final searched = <(Position, bool, bool, bool)>{};
    return {
      for (final u in units)
        if (supports(state, u) && !MovementRules.continuesCovertly(state, u) && searched.add((u.position, u.canCapture, u.isNaval, u.isAir)))
          ...BorderCrossing.ownersToCross(state, u, goal, maxNodes: routeNodes),
    };
  }

  /// [warOwners] for an order that [check] answered with [refused]: only a free destination (null) or one on closed land is a question
  /// of war; every other refusal (too far, no tile to stand on, ...) stays a refusal.
  static Set<String> warOwnersAfter(TravelRefusal? refused, GameState state, Iterable<Unit> units, Position goal) =>
      refused == null || refused == TravelRefusal.closedLand ? warOwners(state, units, goal) : const {};

  /// Whether [unit] could ever end a move on [p] (terrain and buildings; a
  /// unit standing there may move away).
  static bool canStandOn(GameState state, Unit unit, Position p) {
    final tile = state.map.getTile(p);
    if (unit.isNaval) {
      if (tile.type != TileType.water || state.hasDamAt(p)) return false;
    } else if (!tile.isWalkable && !state.hasDamAt(p)) {
      // A swimmer may be sent into the water; a tap on a ship still means boarding it.
      if (!SwimRules.swimsOnto(state, unit, p) || shipAt(state, unit, p) != null) return false;
    }
    final building = state.getBuildingAt(p);
    return building == null || building.ownerID == unit.ownerID;
  }

  /// The way [unit] takes to [goal]: the one that costs the least movement (own land counts half), see [PathFinder.cheapPath]. It never
  /// leaves the way of the fewest tiles to go through the reach of a visible enemy or through land the player does not see now.
  /// The drawn line, the turns told and the walk itself all take this one.
  static List<Position>? routeFor(GameState state, Unit unit, Position goal, {int maxNodes = routeNodes, bool? covert}) {
    Vision? vision;
    List<Unit>? enemies;
    Set<String>? rivals;
    final asked = <Position, bool>{};
    bool avoid(Position p) => asked[p] ??= () {
          final seen = state.fogOfWar ? (vision ??= Vision.of(state, unit.ownerID)) : null;
          if (seen != null && !seen.sees(p)) return true;
          final near = enemies ??= _visibleEnemies(state, unit.ownerID);
          return near.isNotEmpty &&
              AutoHarvestService.inEnemyReach(p, near,
                  state: state, viewer: unit.ownerID, visibleRivals: rivals ??= EraRules.visibleRivals(state, unit.ownerID));
        }();

    return PathFinder.cheapPath(state, unit, goal,
        maxNodes: maxNodes, covert: covert ?? MovementRules.continuesCovertly(state, unit), avoid: avoid);
  }

  static List<Unit> _visibleEnemies(GameState state, String playerId) {
    final all = AutoHarvestService.enemiesOf(state, playerId);
    if (all.isEmpty || !state.fogOfWar) return all;
    final vision = Vision.of(state, playerId);
    return [for (final e in all) if (vision.sees(e.position)) e];
  }

  static bool _enemyOnWay(GameState state, Unit unit, List<Unit> enemies, Iterable<Position> way) {
    if (enemies.isEmpty) return false;
    final rivals = EraRules.visibleRivals(state, unit.ownerID);
    return way.any((p) =>
        AutoHarvestService.inEnemyReach(p, enemies, state: state, viewer: unit.ownerID, visibleRivals: rivals));
  }

  static int _enemyMark(List<Unit> enemies) =>
      Object.hashAllUnordered([for (final e in enemies) Object.hash(e.type, e.position.x, e.position.y)]);

  /// What the land hangs on, kept per list of buildings (by what stands where, so that two views of one game agree).
  static final Expando<int> _landMarks = Expando();

  static int _landMark(GameState state) => _landMarks[state.buildings] ??=
      Object.hashAllUnordered([for (final b in state.buildings) Object.hash(b.ownerID, b.type, b.position.x, b.position.y, b.level, b.effectiveLevel)]);

  /// How long the trip of [unit] to [destination] takes, by the route the
  /// path finder finds now.
  static TravelEstimate estimate(GameState state, Unit unit, Position destination) {
    destination = landGoal(state, unit, destination);
    final route = routeFor(state, unit, destination);
    if (route == null) return const TravelEstimate(null, null);
    return estimateFor(unit, route.length, stride: MovementRules.strideOf(state, unit), costs: stepCosts(state, unit, route));
  }

  /// The cost [stepCosts] gives a step into the water: it uses up the turn, whatever is left of it.
  static const int swimStep = 0;

  /// What each step of [route] costs in half tiles (own land 1, else 2; [swimStep] into the water).
  static List<int> stepCosts(GameState state, Unit unit, List<Position> route) =>
      [for (final p in route) SwimRules.swimsOnto(state, unit, p) ? swimStep : MovementRules.routeCost(state, unit, [p])];

  /// The turns for [steps] steps of [unit] (the first turn with the movement
  /// it has left). [costs] are the half tiles each step takes; without them
  /// every step is one on other than own land.
  static TravelEstimate estimateFor(Unit unit, int steps, {int stride = 1, List<int>? costs}) {
    if (steps == 0) return const TravelEstimate(0, 0);
    final ends = turnEnds(unit, steps, stride: stride, costs: costs);
    return TravelEstimate(steps, ends.length);
  }

  /// Where in a route of [steps] steps [unit] should stand at the end of each
  /// turn (the first turn with the movement it has left).
  static List<int> turnEnds(Unit unit, int steps, {int stride = 1, List<int>? costs}) {
    final ends = <int>[];
    final per = (unit.maxActions < 1 ? 1 : unit.maxActions) * 2 * stride;
    var left = unit.canMove ? unit.moveHalves * stride : per;
    for (var i = 0; i < steps; i++) {
      final cost = costs?[i] ?? 2;
      // A step into the water needs a tile's worth of movement left.
      if (cost == swimStep ? left < 2 : cost > left) {
        // What is left of a turn is lost: the step is the next turn's.
        if (i > 0) ends.add(i - 1);
        left = per;
      }
      left = cost == swimStep ? 0 : left - cost;
    }
    if (steps > 0) ends.add(steps - 1);
    return ends;
  }

  /// The route [unit] is expected to take to [goal], or null if none is
  /// found. Kept in [routes]: the long route the unit follows, worked out
  /// again only when the unit is off it (and, if none was found, every
  /// [retryTurns] turns).
  static TravelRoute? plannedRoute(GameState state, Unit unit, Position goal, TravelRoutes routes) {
    goal = landGoal(state, unit, goal);
    if (unit.position == goal) return null;
    final ahead = _ahead(state, unit, goal, routes);
    if (ahead == null || ahead.isEmpty) return null;
    return TravelRoute(unit.id, goal, ahead,
        turnEnds(unit, ahead.length, stride: MovementRules.strideOf(state, unit), costs: stepCosts(state, unit, ahead)));
  }

  /// The tiles after [unit] on its kept route to [goal], worked out and kept
  /// when there is none or [unit] is off it. Null: no route found.
  static List<Position>? _ahead(GameState state, Unit unit, Position goal, TravelRoutes? routes) {
    final known = routes?._byUnit[unit.id];
    final covert = MovementRules.continuesCovertly(state, unit);
    final plain = routes?.plain ?? false;
    final land = plain ? 0 : _landMark(state);
    List<Unit>? enemies;
    var mark = 0;
    if (!plain) mark = _enemyMark(enemies = _visibleEnemies(state, unit.ownerID));
    if (known != null && known.goal == goal && known.covert == covert) {
      final tiles = known.tiles;
      if (tiles == null) {
        if (state.turn - known.turn < retryTurns) return null;
      } else {
        final at = tiles.indexOf(unit.position);
        // Worked out again when something got in the way, when the land changed hands since (the cheapest way may be another one),
        // or when the enemies moved and one now reaches the way of the next turns (a detour must not lead there).
        if (at >= 0 &&
            (plain ||
                known.land == land &&
                    PathFinder.isOpen(state, unit, tiles.sublist(at + 1), covert: covert) &&
                    (known.enemies == mark || !_enemyOnWay(state, unit, enemies!, tiles.skip(at + 1).take(waypointAhead))))) {
          return tiles.sublist(at + 1);
        }
      }
    }
    final route = plain
        ? PathFinder.path(state, unit, goal, maxNodes: routeNodes, covert: covert)
        : routeFor(state, unit, goal, covert: covert);
    routes?._byUnit[unit.id] = _Route(goal, route == null ? null : [unit.position, ...route], state.turn, covert, land, mark);
    return route;
  }

  /// Whether [unit] waits for one of [enemies]. A fighter is not walked into a fight: with an enemy in reach (it stands in the unit's
  /// own, or could strike it next turn) the player decides. Anyone else keeps its distance.
  static bool enemyHolds(GameState state, Unit unit, List<Unit> enemies) {
    if (!unit.isCombatUnit) {
      return enemies.any((e) => e.position.manhattanDistance(unit.position) <= AutoHarvestService.dangerRadius);
    }
    final own = MovementRules.fullReach(state, unit) - MovementRules.strideOf(state, unit);
    final range = unit.combatCapability?.attackRange ?? 1;
    final visible = enemies.isEmpty ? const <String>{} : EraRules.visibleRivals(state, unit.ownerID);
    return enemies.any((e) =>
        MarchService.canCover(state, e, unit.position, tiles: own, range: range) ||
        MarchService.canHit(e, unit.position,
            stride: MovementRules.observedStride(state, unit.ownerID, e, visibleRivals: visible), state: state));
  }

  /// The commands for [unitId] this turn on its way to the order's
  /// destination, and the state they lead to. [dropped] holds the unit when
  /// it has arrived (or is gone): its order is done. [routes] keeps long
  /// routes between turns (none: worked out each time).
  static UnitPlan planUnit(GameState state, String playerId, String unitId, AutoOrder order,
      {TravelRoutes? routes}) {
    final steps = <AutoStep>[];
    final notices = <AutoNotice>[];
    var goal = order.destination;
    final unit = GameState.unitById(state.units, unitId);
    if (goal == null) return UnitPlan(steps, notices, const {}, state);
    if (unit == null || unit.ownerID != playerId) return UnitPlan(steps, notices, {unitId}, state);
    if (!state.isHumanPlayer(playerId)) return UnitPlan(steps, notices, const {}, state);
    final name = nameOfUnits(null, state, unit.type, [unit]);
    Unit? ship;
    if (order.boat != null) {
      if (state.isEmbarked(unitId)) return UnitPlan(steps, notices, {unitId}, state);
      ship = GameState.unitById(state.units, order.boat!);
      if (ship == null || ship.ownerID != playerId) return _endBoarding(state, unitId, 'autoTravel:shipGone', name, steps, notices);
      if (!hasRoom(state, ship)) return _endBoarding(state, unitId, 'autoTravel:shipFull', name, steps, notices);
      if (unit.position.manhattanDistance(ship.position) <= 1) return _board(state, playerId, unit, ship, steps, notices);
      final beside = boardingTile(state, unit, ship);
      if (beside == null) return _endBoarding(state, unitId, 'autoTravel:shipOutOfReach', name, steps, notices);
      goal = beside;
    }
    Building? foe;
    if (order.assault) {
      final building = state.getBuildingAt(goal);
      // Taken (by this unit or another of mine): done, without a word.
      if (building != null && building.ownerID == playerId) return UnitPlan(steps, notices, {unitId}, state);
      if (building == null) return _endBoarding(state, unitId, 'autoTravel:targetGone', name, steps, notices);
      if (!DiplomacyRules.atWar(state, playerId, building.ownerID)) {
        return _endBoarding(state, unitId, 'autoTravel:peace', name, steps, notices);
      }
      foe = building;
    }
    // A changed border can invalidate construction even if passage remains
    // open. Drop the automated trip so its planner can choose another site.
    if (order.auto && order.build != null) {
      final error = BuildRules.zoneError(state, playerId, order.build!, goal);
      if (error == ActionError.foreignTerritory || error == ActionError.foreignCityArea || error == ActionError.notLinked) {
        final why = SendBuild.failureText(state, goal, error);
        notices.add(AutoNotice(unitId, AutoNoticeKind.buildFailed, tr('autoTravel:stoppedBorder', args: {'name': name, 'why': why})));
        return UnitPlan(steps, notices, {unitId}, state);
      }
    }
    if (foe == null && unit.position == goal) return _arrive(state, playerId, unit, order, steps, notices);
    if (foe == null && !canStandOn(state, unit, goal)) {
      notices.add(AutoNotice(unitId, AutoNoticeKind.removed, tr('autoTravel:unreachable', args: {'name': name, 'x': goal.x, 'y': goal.y})));
      return UnitPlan(steps, notices, {unitId}, state);
    }
    if (!unit.canMove || state.isEmbarked(unitId) || unit.isAir) return UnitPlan(steps, notices, const {}, state);

    // "Go anyway": the player takes the risk.
    final enemies = order.anyway ? const <Unit>[] : AutoHarvestService.enemiesOf(state, playerId);
    if (enemyHolds(state, unit, enemies)) {
      final key = unit.isCombatUnit ? 'autoTravel:waitsInReach' : 'autoTravel:waitsEnemyNear';
      notices.add(AutoNotice(unitId, AutoNoticeKind.enemyNear, tr(key, args: {'name': name})));
      return UnitPlan(steps, notices, const {}, state);
    }

    if (foe != null) return _assault(state, playerId, unit, order, foe, enemies, steps, notices, routes);

    // Civilians keep out of enemy reach, as the AI keeps out of danger tiles
    // (the goal itself excepted: the player chose it). Like the AI, a unit
    // goes along its route only as far as it is safe and waits there.
    final danger = unit.isCombatUnit || enemies.isEmpty
        ? null
        : (Position p) => p != goal && AutoHarvestService.inEnemyReach(p, enemies, state: state, viewer: playerId);
    // Along the route that is drawn; without one (or far away with none found) as the AI walks its own units.
    final ahead = _ahead(state, unit, goal, routes);
    final local = waypointFor(state, unit, goal, routes) ?? goal;
    final covert = MovementRules.continuesCovertly(state, unit);
    final step = stepAlong(MapScan(state, danger: danger), unit, local, ahead, covert: covert);
    if ((step == null || step == unit.position) &&
        danger != null &&
        stepAlong(MapScan(state), unit, local, ahead, covert: covert) != null) {
      notices.add(AutoNotice(unitId, AutoNoticeKind.enemyNear, tr('autoTravel:waitsOnWay', args: {'name': name})));
      return UnitPlan(steps, notices, const {}, state);
    }
    if (step == null || step == unit.position) {
      notices.add(AutoNotice(unitId, AutoNoticeKind.blocked, tr('autoTravel:wayBlockedAt', args: {'name': name, 'x': goal.x, 'y': goal.y})));
      return UnitPlan(steps, notices, const {}, state);
    }
    final r = MovementRules.moveUnit(state, playerId, unitId, step, covert: covert);
    if (!r.ok) {
      notices.add(AutoNotice(unitId, AutoNoticeKind.blocked, tr('autoTravel:wayBlockedAt', args: {'name': name, 'x': goal.x, 'y': goal.y})));
      return UnitPlan(steps, notices, const {}, state);
    }
    steps.add(AutoStep(unitId, MoveUnit(playerId, unitId, step, covert: covert)));
    if (ship != null) {
      final moved = GameState.unitById(r.state.units, unitId);
      if (moved != null && moved.position.manhattanDistance(ship.position) <= 1) {
        return _board(r.state, playerId, moved, ship, steps, notices);
      }
      return UnitPlan(steps, notices, const {}, r.state);
    }
    if (step == goal) {
      final moved = GameState.unitById(r.state.units, unitId) ?? unit;
      return _arrive(r.state, playerId, moved, order, steps, notices);
    }
    return UnitPlan(steps, notices, const {}, r.state);
  }

  /// One turn of an attack order: strike when the building is in reach (walking on to it where walking in takes it), waiting where the
  /// towers would destroy the unit.
  static UnitPlan _assault(GameState state, String playerId, Unit unit, AutoOrder order, Building foe, List<Unit> enemies,
      List<AutoStep> steps, List<AutoNotice> notices, TravelRoutes? routes) {
    final goal = foe.position;
    final name = nameOfUnits(null, state, unit.type, [unit]);
    UnitPlan risky(GameState s) {
      notices.add(AutoNotice(unit.id, AutoNoticeKind.tooRisky, tr('autoTravel:tooRisky', args: {'name': name})));
      return UnitPlan(steps, notices, const {}, s);
    }

    var s = state;
    var now = unit;
    UnitPlan? strike() {
      if (!CombatRules.canAttack(s, now, goal)) return null;
      final r = CombatRules.attack(s, playerId, now.id, goal);
      if (!r.ok) return null;
      final struck = GameState.unitById(r.state.units, now.id);
      if (!order.anyway && struck != null && tooRisky(r.state, struck, struck.position)) return risky(s);
      steps.add(AutoStep(unit.id, Attack(playerId, unit.id, goal)));
      final left = r.state.getBuildingAt(goal);
      return UnitPlan(steps, notices, left == null || left.ownerID == playerId ? {unit.id} : const {}, r.state);
    }

    if (strike() case final done?) return done;
    final tile = assaultTile(s, now, foe);
    if (tile == null) return _endBoarding(state, unit.id, 'autoTravel:unreachableTarget', name, steps, notices);
    if (tile == now.position) return UnitPlan(steps, notices, const {}, s);
    final covert = MovementRules.continuesCovertly(s, now);
    final ahead = _ahead(s, now, tile, routes);
    final step = stepAlong(MapScan(s), now, waypointFor(s, now, tile, routes) ?? tile, ahead, covert: covert);
    if (step == null || step == now.position) {
      notices.add(AutoNotice(unit.id, AutoNoticeKind.blocked, tr('autoTravel:wayBlockedAt', args: {'name': name, 'x': goal.x, 'y': goal.y})));
      return UnitPlan(steps, notices, const {}, s);
    }
    if (!order.anyway && tooRisky(s, now, step)) return risky(s);
    final r = MovementRules.moveUnit(s, playerId, unit.id, step, covert: covert);
    if (!r.ok) {
      notices.add(AutoNotice(unit.id, AutoNoticeKind.blocked, tr('autoTravel:wayBlockedAt', args: {'name': name, 'x': goal.x, 'y': goal.y})));
      return UnitPlan(steps, notices, const {}, s);
    }
    steps.add(AutoStep(unit.id, MoveUnit(playerId, unit.id, step, covert: covert)));
    s = r.state;
    final after = s.getBuildingAt(goal);
    // Walked in: it is taken.
    if (after == null || after.ownerID == playerId) return UnitPlan(steps, notices, {unit.id}, s);
    now = GameState.unitById(s.units, unit.id) ?? now;
    return strike() ?? UnitPlan(steps, notices, const {}, s);
  }

  /// [unit] stands next to [ship]: it boards, or waits for its next turn (no action left, no runway).
  static UnitPlan _board(
      GameState state, String playerId, Unit unit, Unit ship, List<AutoStep> steps, List<AutoNotice> notices) {
    final r = NavalRules.embark(state, playerId, unit.id, ship.id);
    if (!r.ok) return UnitPlan(steps, notices, const {}, state);
    steps.add(AutoStep(unit.id, Embark(playerId, unit.id, ship.id)));
    notices.add(AutoNotice(unit.id, AutoNoticeKind.arrived, tr('autoTravel:aboard', args: {'name': nameOfUnits(null, state, unit.type, [unit])})));
    return UnitPlan(steps, notices, {unit.id}, r.state);
  }

  static UnitPlan _endBoarding(
      GameState state, String unitId, String key, String name, List<AutoStep> steps, List<AutoNotice> notices) {
    notices.add(AutoNotice(unitId, AutoNoticeKind.removed, tr(key, args: {'name': name})));
    return UnitPlan(steps, notices, {unitId}, state);
  }

  /// The tile to stop on this turn: as far along [route] as the movement left goes (and as [scan] finds it safe); without a route,
  /// towards [target] as the AI goes.
  static Position? stepAlong(MapScan scan, Unit unit, Position target, List<Position>? route, {bool covert = false}) {
    if (route == null || route.isEmpty) return scan.stepToward(unit, target, covert: covert);
    final end = MovementRules.legEnd(scan.state, unit, route);
    final danger = scan.danger;
    if (end == null || danger == null) return end;
    Position? safe;
    for (final p in route) {
      if (danger(p)) break;
      safe = p;
      if (p == end) break;
    }
    return safe;
  }

  /// The enemy [unit] waits for instead of walking on by [order]: the one
  /// closest to it. Null when it walks (or has nothing to wait for).
  static Unit? waitsFor(GameState state, Unit unit, AutoOrder order, {TravelRoutes? routes}) {
    if (order.anyway || order.isMarch || !order.isTravel || unit.position == order.destination) return null;
    // An attack order waits for an enemy by the same rule, asked without planning it (no path search at a rebuild).
    if (order.assault) {
      final rested = SendBuild.rested(state, unit);
      final near = AutoHarvestService.enemiesOf(state, unit.ownerID);
      if (!enemyHolds(rested, GameState.unitById(rested.units, unit.id)!, near)) return null;
      near.sortSame((a, b) =>
          a.position.manhattanDistance(unit.position).compareTo(b.position.manhattanDistance(unit.position)));
      return near.firstOrNull;
    }
    final plan = planUnit(SendBuild.rested(state, unit), unit.ownerID, unit.id, order, routes: routes);
    if (plan.steps.isNotEmpty || !plan.notices.any((n) => n.kind == AutoNoticeKind.enemyNear)) return null;
    final enemies = AutoHarvestService.enemiesOf(state, unit.ownerID);
    enemies.sortSame((a, b) =>
        a.position.manhattanDistance(unit.position).compareTo(b.position.manhattanDistance(unit.position)));
    return enemies.firstOrNull;
  }

  /// [unit] stands on the order's destination: the order is done, unless it
  /// has a building to put up there. That is built at once if it can be; with
  /// no actions left the unit builds next turn, and without the resources it
  /// waits there until the player has them. A tile that no longer allows the
  /// building ends the order.
  static UnitPlan _arrive(
      GameState state, String playerId, Unit unit, AutoOrder order, List<AutoStep> steps, List<AutoNotice> notices) {
    final goal = order.destination!;
    final type = order.build;
    final name = nameOfUnits(null, state, unit.type, [unit]);
    final at = '(${goal.x}, ${goal.y})';
    if (type == null) {
      notices.add(AutoNotice(unit.id, AutoNoticeKind.arrived, tr('autoTravel:arrived', args: {'name': name, 'at': at})));
      return UnitPlan(steps, notices, {unit.id}, state);
    }
    final what = SendBuild.nameOf(type);
    if (state.getBuildingAt(goal) != null) {
      notices.add(AutoNotice(unit.id, AutoNoticeKind.buildFailed,
          tr('autoTravel:couldntBuildTaken', args: {'name': name, 'what': what, 'at': at})));
      return UnitPlan(steps, notices, {unit.id}, state);
    }
    final r = BuildRules.buildWithUnit(state, playerId, unit.id, type);
    if (r.ok) {
      steps.add(AutoStep(unit.id, BuildWithUnit(playerId, unit.id, type)));
      notices.add(AutoNotice(unit.id, AutoNoticeKind.built,
          tr('autoTravel:built', args: {'name': name, 'what': SendBuild.withArticle(what), 'at': at})));
      return UnitPlan(steps, notices, {unit.id}, r.state);
    }
    // Too few actions left is told as "cannot build here" by the rule: ask
    // it again with the unit rested.
    final rested = BuildRules.buildWithUnit(SendBuild.rested(state, unit), playerId, unit.id, type);
    if (rested.ok) {
      // Builds with its next actions.
      return UnitPlan(steps, notices, const {}, state);
    }
    if (rested.error == ActionError.notEnoughResources) {
      final needs = SendBuild.missingText(state, playerId, type);
      notices.add(AutoNotice(unit.id, AutoNoticeKind.waitingToBuild,
          tr('autoTravel:waitingToBuild', args: {'name': name, 'at': at, 'needs': needs, 'what': what})));
      return UnitPlan(steps, notices, const {}, state);
    }
    final why = SendBuild.failureText(state, goal, rested.error, type: type);
    notices.add(AutoNotice(unit.id, AutoNoticeKind.buildFailed, tr('autoTravel:couldntBuild', args: {'name': name, 'what': what, 'at': at, 'why': why})));
    return UnitPlan(steps, notices, {unit.id}, state);
  }

  /// The tile to head for this turn when [goal] is far: [waypointAhead] steps
  /// on along the long route from where [unit] stands. The route is searched
  /// once and kept in [routes]; again when the unit is off it (it went round
  /// something), and every [retryTurns] turns while none is found. Null: head
  /// for [goal] itself.
  static Position? waypointFor(GameState state, Unit unit, Position goal, TravelRoutes? routes) {
    if (unit.position.manhattanDistance(goal) <= nearRange) return null;
    final ahead = _ahead(state, unit, goal, routes);
    if (ahead == null || ahead.isEmpty) return null;
    return ahead[(ahead.length < waypointAhead ? ahead.length : waypointAhead) - 1];
  }

  /// How far a fighter can strike in its next turn (as the AI reckons it).
}
