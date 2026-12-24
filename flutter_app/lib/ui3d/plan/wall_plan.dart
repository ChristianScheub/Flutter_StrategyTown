import 'dart:math' as math;
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';

/// A plan is for walls or for a dam: a row of dams across water that land
/// units walk over ([WallPlan.type]).

/// What a planned tile is, as the plan shows it.
enum PlanSpot {
  /// A wall still to build.
  wall,

  /// An own wall stands there already.
  built,

  /// Water, or a mountain no one can walk on: it closes the line by itself.
  barrier,

  /// Left open on purpose (the player made it a gate).
  gate,

  /// Another building stands there: no wall can go on it.
  blocked,
}

/// One tile of a plan and what it is.
class PlanTile {
  final Position at;
  final PlanSpot spot;

  const PlanTile(this.at, this.spot);

  @override
  bool operator ==(Object other) => other is PlanTile && other.at == at && other.spot == spot;

  @override
  int get hashCode => Object.hash(at, spot);

  @override
  String toString() => 'PlanTile(${at.x},${at.y} $spot)';
}

/// A wall plan of one architect: the tiles to put walls on, in the order he
/// walks them. Gates and tiles that close by themselves are not in [tiles].
class WallPlan {
  final String unitId;
  final List<Position> tiles;

  /// What is built on the tiles: walls or dams.
  final BuildingType type;

  /// Walls of the plan that stand (built by the plan or found standing).
  final int built;

  /// Set by the player: the architect does nothing for the plan meanwhile.
  final bool paused;

  const WallPlan(
      {required this.unitId, required this.tiles, this.type = BuildingType.wall, this.built = 0, this.paused = false});

  bool get isDam => type == BuildingType.dam;

  int get total => tiles.length;

  WallPlan copyWith({List<Position>? tiles, int? built, bool? paused}) =>
      WallPlan(
          unitId: unitId, tiles: tiles ?? this.tiles, type: type, built: built ?? this.built, paused: paused ?? this.paused);
}

/// Why a plan made no (more) progress in a turn.
enum PlanHold {
  /// Stone or wood is short.
  resources,

  /// No planned tile can be reached (enemies, walls, water in the way).
  noWay,

  /// Walls are not researched yet.
  notResearched,
}

/// What the architect does for his plan this turn: the commands, in order,
/// and how the plan stands after them.
class PlanTurn {
  final List<GameCommand> commands;

  /// The plan after the turn (null when it is finished).
  final WallPlan? plan;

  /// Walls this turn builds.
  final int builtNow;

  /// Set when the plan cannot go on this turn.
  final PlanHold? hold;

  /// The tile the architect waits for (with [hold]).
  final Position? holdAt;

  const PlanTurn({required this.commands, required this.plan, this.builtNow = 0, this.hold, this.holdAt});

  bool get finished => plan == null;
}

/// Works out wall plans: which tiles a ring or a line takes, what each tile
/// is, and what the architect does in a turn. Pure: it only asks the rules
/// (on copies of the state) and never changes the game.
abstract final class WallPlanner {
  static const BuildingType wall = BuildingType.wall;

  /// What [at] is for a wall (or a dam, [type]) of [playerId].
  static PlanSpot spotOf(GameState state, String playerId, Position at, {BuildingType type = wall}) {
    if (type == BuildingType.dam) return _damSpot(state, playerId, at);
    final tile = state.map.getTile(at);
    if (tile.type == TileType.water && !state.hasDamAt(at)) return PlanSpot.barrier;
    if (tile.type == TileType.mountain && !tile.isWalkable) return PlanSpot.barrier;
    final building = state.getBuildingAt(at);
    if (building != null) {
      return building.type == wall && building.ownerID == playerId ? PlanSpot.built : PlanSpot.blocked;
    }
    // Nobody builds on another player's land (its city tiles or any claim): a gap in the plan.
    final zone = BuildRules.zoneError(state, playerId, wall, at);
    if (zone == ActionError.foreignCityArea || zone == ActionError.foreignTerritory) return PlanSpot.blocked;
    // Walls stand on any land a walker can use, forest, wheat, stone and a
    // mountain with iron included (see Tile.canBuildDefenceOn).
    return PlanSpot.wall;
  }

  /// A dam goes on water; land is walked over as it is ([PlanSpot.barrier]).
  static PlanSpot _damSpot(GameState state, String playerId, Position at) {
    final building = state.getBuildingAt(at);
    if (building != null) {
      return building.type == BuildingType.dam && building.ownerID == playerId ? PlanSpot.built : PlanSpot.blocked;
    }
    final tile = state.map.getTile(at);
    if (tile.type != TileType.water) return tile.isWalkable ? PlanSpot.barrier : PlanSpot.blocked;
    return TerrainEvents.isFlooded(state, at) ? PlanSpot.blocked : PlanSpot.wall;
  }

  /// The tiles of a ring [radius] tiles around [center], clockwise on the
  /// screen, starting at the one closest to [startNear]. The corners are left
  /// out: units move in four directions only, so two walls meeting at a
  /// corner already shut it (and the walls join across it).
  static List<Position> ring(Position center, int radius, {Position? startNear}) {
    if (radius < 1) return const [];
    final r = radius;
    final out = <Position>[];
    // Walk the square's edges; the screen shows x to the lower right and y
    // to the lower left, so this order runs clockwise there.
    for (var x = -r + 1; x <= r - 1; x++) {
      out.add(Position(x: center.x + x, y: center.y - r));
    }
    for (var y = -r + 1; y <= r - 1; y++) {
      out.add(Position(x: center.x + r, y: center.y + y));
    }
    for (var x = r - 1; x >= -r + 1; x--) {
      out.add(Position(x: center.x + x, y: center.y + r));
    }
    for (var y = r - 1; y >= -r + 1; y--) {
      out.add(Position(x: center.x - r, y: center.y + y));
    }
    if (startNear == null || out.isEmpty) return out;
    var best = 0;
    for (var i = 1; i < out.length; i++) {
      if (out[i].manhattanDistance(startNear) < out[best].manhattanDistance(startNear)) best = i;
    }
    return [...out.sublist(best), ...out.sublist(0, best)];
  }

  /// The labels of the distances of a ring around a city: right outside its
  /// city tiles, one or two tiles more room, or around its countryside too.
  static List<String> get aroundLabels => [tr('wallPlanMessages:tight'), '+2', '+3', tr('wallPlanMessages:farmland')];

  /// The tiles [distance] steps outside the city tiles of [cityId] (1: the
  /// tiles right next to them), clockwise on the screen around the city,
  /// starting at the one closest to [startNear]. Any way out of the city
  /// crosses them (each step changes the distance to the city tiles by one
  /// at most), so walls on all of them close the city; tiles touching at a
  /// corner shut it as in [ring].
  static List<Position> aroundCity(GameState state, String cityId, int distance, {Position? startNear}) {
    final area = CityArea.of(state);
    final core = area.coreOf(cityId);
    if (core.isEmpty || distance < 1) return const [];
    final inCore = {for (final p in core) _k(p)};
    // Distance to the city tiles, walked out from them.
    final dist = <int, int>{for (final p in core) _k(p): 0};
    var front = core;
    for (var d = 1; d <= distance; d++) {
      final next = <Position>[];
      for (final p in front) {
        for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
          final q = Position(x: p.x + dx, y: p.y + dy);
          if (dist.containsKey(_k(q))) continue;
          dist[_k(q)] = d;
          next.add(q);
        }
      }
      front = next;
    }
    assert(!front.any((p) => inCore.contains(_k(p))));
    final city = state.buildings.firstWhere((b) => b.id == cityId).position;
    double angle(Position p) => math.atan2((p.y - city.y).toDouble(), (p.x - city.x).toDouble());
    final out = [...front]..sort((a, b) => angle(a).compareTo(angle(b)));
    if (startNear == null || out.isEmpty) return out;
    var best = 0;
    for (var i = 1; i < out.length; i++) {
      if (out[i].manhattanDistance(startNear) < out[best].manhattanDistance(startNear)) best = i;
    }
    return [...out.sublist(best), ...out.sublist(0, best)];
  }

  static int _k(Position p) => (p.x + 16384) * 32768 + (p.y + 16384);

  /// The tiles of a line from [a] to [b], diagonal steps included: two walls
  /// touching at a corner already keep walkers out.
  static List<Position> line(Position a, Position b) {
    final out = <Position>[];
    var x = a.x, y = a.y;
    final dx = (b.x - a.x).abs(), dy = -(b.y - a.y).abs();
    final sx = a.x < b.x ? 1 : -1, sy = a.y < b.y ? 1 : -1;
    var err = dx + dy;
    while (true) {
      out.add(Position(x: x, y: y));
      if (x == b.x && y == b.y) break;
      final e2 = 2 * err;
      if (e2 >= dy) {
        err += dy;
        x += sx;
      }
      if (e2 <= dx) {
        err += dx;
        y += sy;
      }
    }
    return out;
  }

  /// [line] without diagonal steps, so it can be walked: where it would cross
  /// a corner, one of the two tiles beside it joins the line (on water first,
  /// for a dam).
  static List<Position> walkable(List<Position> line, {bool Function(Position)? prefer}) {
    if (line.length < 2) return line;
    final out = <Position>[line.first];
    for (final p in line.skip(1)) {
      final last = out.last;
      if (last.x != p.x && last.y != p.y) {
        final a = Position(x: p.x, y: last.y), b = Position(x: last.x, y: p.y);
        out.add(prefer != null && !prefer(a) && prefer(b) ? b : a);
      }
      out.add(p);
    }
    return out;
  }

  /// [tiles] of a dam in the order they can be built: each one beside land,
  /// a dam of [playerId] or a tile before it. It goes on from the last one
  /// while it can; tiles that reach none of these stay at the end.
  static List<Position> damOrder(GameState state, String playerId, List<Position> tiles) {
    const sides = [(0, -1), (0, 1), (-1, 0), (1, 0)];
    bool bank(Position p) => sides.any((d) {
          final q = Position(x: p.x + d.$1, y: p.y + d.$2);
          final tile = state.map.getTile(q);
          if (tile.type != TileType.water) return tile.isWalkable;
          final b = state.getBuildingAt(q);
          return b != null && b.type == BuildingType.dam && b.ownerID == playerId;
        });
    final rest = List.of(tiles);
    final out = <Position>[];
    final placed = <Position>{};
    bool joins(Position p) =>
        bank(p) || sides.any((d) => placed.contains(Position(x: p.x + d.$1, y: p.y + d.$2)));
    while (rest.isNotEmpty) {
      var i = out.isEmpty ? -1 : rest.indexWhere((p) => p.manhattanDistance(out.last) == 1);
      if (i < 0) i = rest.indexWhere(joins);
      if (i < 0) break;
      final next = rest.removeAt(i);
      out.add(next);
      placed.add(next);
    }
    return [...out, ...rest];
  }

  /// Joins [points] (the corners of a drawn line) into one list of tiles,
  /// each tile once.
  static List<Position> polyline(List<Position> points) {
    if (points.isEmpty) return const [];
    final out = <Position>[points.first];
    final seen = {points.first};
    for (var i = 1; i < points.length; i++) {
      for (final p in line(points[i - 1], points[i])) {
        if (seen.add(p)) out.add(p);
      }
    }
    return out;
  }

  /// Each of [tiles] with what it is; [gates] are left open. A dam plan
  /// leaves the land out: there is nothing to build on it.
  static List<PlanTile> classify(GameState state, String playerId, List<Position> tiles,
          {Set<Position> gates = const {}, BuildingType type = wall}) =>
      [
        for (final t in tiles)
          if (type != BuildingType.dam || spotOf(state, playerId, t, type: type) != PlanSpot.barrier)
          PlanTile(t, () {
            final spot = spotOf(state, playerId, t, type: type);
            return spot == PlanSpot.wall && gates.contains(t) ? PlanSpot.gate : spot;
          }())
      ];

  /// The plan for [unitId] from classified tiles: the walls still to build,
  /// in order, and the ones already standing counted as built.
  static WallPlan planOf(String unitId, List<PlanTile> tiles, {BuildingType type = wall}) {
    final walls = [
      for (final t in tiles)
        if (t.spot == PlanSpot.wall || t.spot == PlanSpot.built) t.at
    ];
    final built = tiles.where((t) => t.spot == PlanSpot.built).length;
    return WallPlan(unitId: unitId, tiles: walls, type: type, built: built);
  }

  /// About how many rounds an architect at [from] needs for [walls] (in
  /// order): a step and a wall both take one of his two actions, a step onto
  /// [own] land half of one.
  static int roundsFor(Position? from, List<Position> walls, {BuildingType type = wall, bool Function(Position)? own}) {
    // The way to a tile, in half actions, counted as on the land it ends on.
    int way(Position a, Position b) => a.manhattanDistance(b) * (own != null && own(b) ? 1 : 2);
    if (walls.isEmpty) return 0;
    // A dam is built from beside it: an action to build each, one to step
    // onto it for the next, after the walk to the first.
    if (type == BuildingType.dam) {
      final first = from == null ? 0 : way(from, walls.first) - (own != null && own(walls.first) ? 1 : 2);
      return (math.max(first, 0) + 4 * walls.length) ~/ 4;
    }
    var halves = 2 * walls.length;
    var at = from ?? walls.first;
    for (final p in walls) {
      halves += way(at, p);
      at = p;
    }
    return (halves + 3) ~/ 4;
  }

  /// What one wall costs [playerId].
  static Map<ResourceType, int> costOf(GameState state, String playerId, {BuildingType type = wall}) =>
      ResearchRules.buildCost(state, playerId, type);

  /// How many more walls [playerId] can pay for now.
  static int affordable(GameState state, String playerId, {BuildingType type = wall}) {
    final cost = costOf(state, playerId, type: type);
    final have = state.getPlayerResources(playerId);
    var n = 1 << 30;
    cost.forEach((type, amount) {
      if (amount > 0) n = n < have.getAmount(type) ~/ amount ? n : have.getAmount(type) ~/ amount;
    });
    return n == 1 << 30 ? 0 : n;
  }

  /// The walls of [plan] that are still to build in [state], in order.
  static List<Position> remaining(GameState state, String playerId, WallPlan plan) => [
        for (final t in plan.tiles)
          if (spotOf(state, playerId, t, type: plan.type) == PlanSpot.wall) t
      ];

  /// What the architect of [plan] does this turn: walk to the next wall of the
  /// plan he can reach, build it, and go on while his actions last. Every
  /// step is tried on a copy of the state with the game's own rules, so the
  /// commands are exactly ones the game takes.
  static PlanTurn planTurn(GameState start, String playerId, WallPlan plan) {
    var state = start;
    final commands = <GameCommand>[];
    var builtNow = 0;
    PlanHold? hold;
    Position? holdAt;
    if (!ResearchRules.canBuild(state, playerId, plan.type)) {
      return PlanTurn(commands: const [], plan: plan, hold: PlanHold.notResearched);
    }
    if (plan.isDam) return _damTurn(state, playerId, plan);
    // Enough for a whole round of the plan; every pass either builds, walks
    // or stops.
    for (var guard = 0; guard < 16; guard++) {
      final unit = GameState.unitById(state.units, plan.unitId);
      if (unit == null || unit.ownerID != playerId) return PlanTurn(commands: commands, plan: null, builtNow: builtNow);
      final todo = remaining(state, playerId, plan);
      if (todo.isEmpty) break;
      if (unit.actionsLeft <= 0) break;
      // Standing on a planned tile: build it.
      if (todo.contains(unit.position)) {
        final r = BuildRules.buildWithUnit(state, playerId, unit.id, wall);
        if (r.ok) {
          state = r.state;
          commands.add(BuildWithUnit(playerId, unit.id, wall));
          builtNow++;
          continue;
        }
        if (r.error == ActionError.notEnoughResources) {
          hold = PlanHold.resources;
          holdAt = unit.position;
          break;
        }
        // Not now (no actions left for it, ...): try again next turn.
        break;
      }
      // Walk towards the first planned tile there is a way to.
      Position? target;
      List<Position>? route;
      for (final t in todo) {
        final r = PathFinder.path(state, unit, t);
        if (r != null && r.isNotEmpty) {
          target = t;
          route = r;
          break;
        }
      }
      if (target == null || route == null) {
        hold = PlanHold.noWay;
        holdAt = todo.first;
        break;
      }
      // Short of stone, the architect still walks to the next wall, so he
      // builds as soon as there is enough; he does not stand on it waiting
      // forever without saying so.
      final to = MovementRules.legEnd(state, unit, route)!;
      final r = MovementRules.moveUnit(state, playerId, unit.id, to);
      if (!r.ok) {
        hold = PlanHold.noWay;
        holdAt = target;
        break;
      }
      state = r.state;
      commands.add(MoveUnit(playerId, unit.id, to));
    }
    final left = remaining(state, playerId, plan);
    if (left.isEmpty) return PlanTurn(commands: commands, plan: null, builtNow: builtNow);
    // Short of stone and not standing on a wall yet: say so too.
    if (hold == null && affordable(state, playerId) == 0) {
      hold = PlanHold.resources;
      holdAt = left.first;
    }
    final next = plan.copyWith(built: plan.total - left.length);
    return PlanTurn(commands: commands, plan: next, builtNow: builtNow, hold: hold, holdAt: holdAt);
  }

  /// A dam plan's turn: the architect builds the next dam from the bank or
  /// from the dam before, else walks to where he can; one of each a round.
  static PlanTurn _damTurn(GameState start, String playerId, WallPlan plan) {
    var state = start;
    final commands = <GameCommand>[];
    var builtNow = 0;
    PlanHold? hold;
    Position? holdAt;
    for (var guard = 0; guard < 8; guard++) {
      final unit = GameState.unitById(state.units, plan.unitId);
      if (unit == null || unit.ownerID != playerId) return PlanTurn(commands: commands, plan: null, builtNow: builtNow);
      final todo = remaining(state, playerId, plan);
      if (todo.isEmpty || unit.actionsLeft <= 0) break;
      final beside = todo.where((t) => t.manhattanDistance(unit.position) == 1).firstOrNull;
      if (beside != null) {
        final r = EngineeringRules.buildOnWater(state, playerId, unit.id, BuildingType.dam, beside);
        if (r.ok) {
          state = r.state;
          commands.add(BuildOnWater(playerId, unit.id, BuildingType.dam, beside));
          builtNow++;
          continue;
        }
        // No action left: he builds next round. Anything else holds him.
        if (r.error == ActionError.notEnoughResources) {
          hold = PlanHold.resources;
          holdAt = beside;
        } else if (r.error != ActionError.cannotAct) {
          hold = PlanHold.noWay;
          holdAt = beside;
        }
        break;
      }
      // To the closest tile he can build one of them from.
      List<Position>? route;
      for (final t in todo) {
        for (final (dx, dy) in const [(0, -1), (0, 1), (-1, 0), (1, 0)]) {
          final stand = Position(x: t.x + dx, y: t.y + dy);
          final r = PathFinder.path(state, unit, stand);
          if (r != null && r.isNotEmpty && (route == null || r.length < route.length)) route = r;
        }
        if (route != null) break;
      }
      if (route == null) {
        hold = PlanHold.noWay;
        holdAt = todo.first;
        break;
      }
      final to = MovementRules.legEnd(state, unit, route)!;
      final r = MovementRules.moveUnit(state, playerId, unit.id, to);
      if (!r.ok) {
        hold = PlanHold.noWay;
        holdAt = todo.first;
        break;
      }
      state = r.state;
      commands.add(MoveUnit(playerId, unit.id, to));
    }
    final left = remaining(state, playerId, plan);
    if (left.isEmpty) return PlanTurn(commands: commands, plan: null, builtNow: builtNow);
    if (hold == null && affordable(state, playerId, type: plan.type) == 0) {
      hold = PlanHold.resources;
      holdAt = left.first;
    }
    final next = plan.copyWith(built: plan.total - left.length);
    return PlanTurn(commands: commands, plan: next, builtNow: builtNow, hold: hold, holdAt: holdAt);
  }
}
