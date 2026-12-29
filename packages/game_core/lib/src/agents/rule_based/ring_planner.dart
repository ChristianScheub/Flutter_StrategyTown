import 'dart:typed_data';

import '../../models/buildings/building.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/map/tile.dart';
import '../../models/resource/resource.dart';
import '../../rules/build_rules.dart';
import '../../rules/city_area.dart';
import '../../rules/map_scan.dart';
import '../../models/same_sort.dart';

/// The wall that a turtle still has to build to close a group of cities in.
class RingPlan {
  /// The tiles that still need a wall (what already stands is left out).
  final List<Position> tiles;

  /// What they cost in building effort (the tiles weighed by what lies on
  /// them, see [RingPlanner.grassCost]); lower is nearer and easier.
  final int cost;

  /// The radius kept inside the ring for each city (by id) when it was
  /// planned, to tell later that a city has outgrown the ring.
  final Map<String, int> interiors;

  const RingPlan(this.tiles, this.cost, this.interiors);
}

/// Plans a closed wall around cities on the real terrain, whatever shape that
/// takes: a minimum cut between the land of the cities and the open land
/// beyond. Water and bare mountains are already a barrier; own walls and
/// towers count as they stand; every other building (farms, houses, mines) is
/// walked up to by an enemy and taken, so it is no barrier and the ring runs
/// around it. A wall goes on any land that holds no building, forest, wheat
/// and ore too ([Tile.canBuildDefenceOn]), but open grass is cheaper, so the
/// ring keeps to it where it can and leaves the resources alone.
///
/// Units move one tile at a time (up, down, left, right), so a ring of tiles
/// that touch only diagonally is closed for walkers.
class RingPlanner {
  RingPlanner._();

  /// What a wall costs in the plan by the tile it stands on: the lower the
  /// better. Open grass, forest, wheat, stone and ore (a wall there covers a
  /// mine or a farm site).
  static const int grassCost = 2, forestCost = 3, wheatCost = 5, oreCost = 8;

  /// Extra for a tile of another own city's land (a wall there takes a site
  /// of that city).
  static const int otherCityCost = 4;

  /// Tiles kept free around the core of a city inside the ring (room for
  /// towers and for the city to grow a little).
  static const int margin = 2;

  /// How far beyond the interior of a city the ring may lie.
  static const int reachBeyond = 14;

  /// The most tiles one ring may take before it is not worth it.
  static const int maxTiles = 70;

  static const int _inf = 1 << 28;

  /// The radius of the land of [city] (its core).
  static int coreRadius(GameState state, Building city) {
    var r = 2;
    for (final p in CityArea.of(state).coreOf(city.id)) {
      final d = p.manhattanDistance(city.position);
      if (d > r) r = d;
    }
    return r;
  }

  /// The radius of the land the ring keeps inside for [city].
  static int interiorRadius(GameState state, Building city) => coreRadius(state, city) + margin;

  /// How far from the cities the plan looks: beyond that is "outside".
  static int window(GameState state, Iterable<Building> cities) {
    var r = 0;
    for (final c in cities) {
      final i = interiorRadius(state, c);
      if (i > r) r = i;
    }
    return r + reachBeyond;
  }

  // ---- the grid ---------------------------------------------------------------------

  static int _dist(List<Position> centres, int x, int y) {
    var best = 1 << 30;
    for (final c in centres) {
      final d = (c.x - x).abs() + (c.y - y).abs();
      if (d < best) best = d;
    }
    return best;
  }

  /// The tile of [state] at a grid cell, or null outside the map.
  static Tile? _tile(GameState state, int x, int y) {
    final p = Position(x: x, y: y);
    return state.map.isValidPosition(p) ? state.map.getTile(p) : null;
  }

  /// My walls and towers by tile, as numbers.
  static Set<int> _barriers(GameState state, String me) {
    final out = <int>{};
    for (final b in state.buildings) {
      if (b.ownerID == me && Tile.isDefence(b.type)) out.add(_key(b.position.x, b.position.y));
    }
    return out;
  }

  static int _key(int x, int y) => (x + 16384) * 32768 + (y + 16384);

  /// Where walkers from [cities] get to without crossing one of my walls or
  /// towers (or water): the tiles, the walls and towers they stand next to,
  /// and whether they got out (farther than the window from every city).
  static _Flood _flood(GameState state, String me, List<Building> cities) {
    final centres = [for (final c in cities) c.position];
    final limit = window(state, cities);
    final barriers = _barriers(state, me);
    final inside = <int, Position>{};
    final edge = <int, Position>{};
    final stack = <Position>[];
    for (final c in centres) {
      if (inside.putIfAbsent(_key(c.x, c.y), () => c) == c) stack.add(c);
    }
    while (stack.isNotEmpty) {
      final p = stack.removeLast();
      for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final nx = p.x + d.$1, ny = p.y + d.$2;
        final k = _key(nx, ny);
        if (inside.containsKey(k)) continue;
        final q = Position(x: nx, y: ny);
        if (barriers.contains(k)) {
          edge[k] = q;
          continue;
        }
        final t = _tile(state, nx, ny);
        if (t == null || !t.isWalkable) continue;
        if (_dist(centres, nx, ny) > limit) return _Flood(false, inside, const []);
        inside[k] = q;
        stack.add(q);
      }
    }
    return _Flood(true, inside, edge.values.toList());
  }

  /// Whether walkers cannot get out from the cities in [cities]: no way over
  /// land leads farther than the window away without crossing one of my
  /// walls or towers, or water. Farms, houses and the like do not close it.
  static bool isClosed(GameState state, String me, List<Building> cities) =>
      cities.isNotEmpty && _flood(state, me, cities).closed;

  /// Whether a city of [cities] has grown past the interior that [plan] kept free.
  static bool outgrown(GameState state, List<Building> cities, Map<String, int> interiors) {
    for (final c in cities) {
      if (interiorRadius(state, c) > (interiors[c.id] ?? 0)) return true;
    }
    return false;
  }

  // ---- the plan -------------------------------------------------------------------------

  /// What a wall on [t] costs in the plan, or 0 if none may stand there.
  static int _wallCost(Tile t) {
    if (!t.canBuildDefenceOn) return 0;
    if (t.type == TileType.mountain) return oreCost;
    if (t.type == TileType.forest) return forestCost;
    switch (t.resourceType) {
      case null:
        return grassCost;
      case ResourceType.wood:
        return forestCost;
      case ResourceType.food:
        return wheatCost;
      case ResourceType.stone:
      case ResourceType.iron:
        return oreCost;
    }
  }

  /// The cheapest closed wall around [cities] of [me], or null if there is
  /// none (a stretch of land that cannot be built on leads out, or another
  /// player's land is in the way) or it takes more than [limit] tiles.
  /// [avoid] are tiles the ring must not use (a place that never worked).
  static RingPlan? plan(GameState state, String me, List<Building> cities,
      {Set<Position> avoid = const {}, int limit = maxTiles}) {
    if (cities.isEmpty) return null;
    final centres = [for (final c in cities) c.position];
    final reach = window(state, cities);
    final area = CityArea.of(state);
    final barriers = _barriers(state, me);
    final avoidKeys = {for (final p in avoid) _key(p.x, p.y)};
    final builtKeys = <int>{for (final b in state.buildings) _key(b.position.x, b.position.y)};

    // The box around the cities and a number for each tile that counts.
    var minX = 1 << 30, maxX = -(1 << 30), minY = 1 << 30, maxY = -(1 << 30);
    for (final c in centres) {
      if (c.x - reach < minX) minX = c.x - reach;
      if (c.x + reach > maxX) maxX = c.x + reach;
      if (c.y - reach < minY) minY = c.y - reach;
      if (c.y + reach > maxY) maxY = c.y + reach;
    }
    final w = maxX - minX + 1, h = maxY - minY + 1;
    final id = Int32List(w * h)..fillRange(0, w * h, -1);
    final xs = <int>[], ys = <int>[];
    for (var x = minX; x <= maxX; x++) {
      for (var y = minY; y <= maxY; y++) {
        if (_dist(centres, x, y) > reach) continue;
        if (_tile(state, x, y) == null) continue;
        id[(x - minX) * h + (y - minY)] = xs.length;
        xs.add(x);
        ys.add(y);
      }
    }
    final n = xs.length;
    // The interior: the land of each city and the margin round it.
    final interiorOf = <int>[for (final c in cities) interiorRadius(state, c)];
    bool inside(int x, int y) {
      for (var i = 0; i < centres.length; i++) {
        if ((centres[i].x - x).abs() + (centres[i].y - y).abs() <= interiorOf[i]) return true;
      }
      return false;
    }

    // A tile of another own city that has no room to spare must stay free.
    final roomKept = <String, bool>{};
    bool crowded(String cityId) =>
        roomKept[cityId] ??= area.freeSitesOf(state, cityId).length <= MapScan.cityRoomKept;
    final own = {for (final c in cities) c.id};

    // A barrier (water, bare mountain, my wall or tower) is no node at all.
    final barrier = Uint8List(n);
    for (var i = 0; i < n; i++) {
      final t = state.map.getTile(Position(x: xs[i], y: ys[i]));
      if (!t.isWalkable || barriers.contains(_key(xs[i], ys[i]))) barrier[i] = 1;
    }
    final net = _Net(2 * n + 2, 12 * n + 16);
    final source = 2 * n, sink = 2 * n + 1;
    for (var i = 0; i < n; i++) {
      if (barrier[i] == 1) continue;
      final x = xs[i], y = ys[i];
      final t = state.map.getTile(Position(x: x, y: y));
      final k = _key(x, y);
      final inner = inside(x, y);
      var cap = _inf; // an enemy walks over it and nothing can be built on it
      if (!inner && !builtKeys.contains(k) && !t.hasBuilding && !avoidKeys.contains(k) &&
          BuildRules.zoneError(state, me, BuildingType.wall, Position(x: x, y: y)) == null) {
        var cost = _wallCost(t);
        if (cost > 0) {
          final owner = area.cityAt(Position(x: x, y: y));
          if (owner != null && owner.ownerID == me && !own.contains(owner.id)) {
            cost = crowded(owner.id) ? 0 : cost + otherCityCost;
          }
          if (cost > 0) cap = cost;
        }
      }
      net.add(2 * i, 2 * i + 1, inner ? _inf : cap);
      if (inner) net.add(source, 2 * i, _inf);
      if (_dist(centres, x, y) >= reach) net.add(2 * i + 1, sink, _inf);
      for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final nx = x + d.$1, ny = y + d.$2;
        if (nx < minX || nx > maxX || ny < minY || ny > maxY) continue;
        final j = id[(nx - minX) * h + (ny - minY)];
        if (j >= 0 && barrier[j] == 0) net.add(2 * i + 1, 2 * j, _inf);
      }
    }
    final budget = limit * oreCost;
    final flow = net.maxFlow(source, sink, budget + 1);
    if (flow > budget) return null;
    final side = net.reachable(source);
    final tiles = <Position>[];
    for (var i = 0; i < n; i++) {
      if (side[2 * i] && !side[2 * i + 1]) tiles.add(Position(x: xs[i], y: ys[i]));
    }
    if (tiles.length > limit) return null;
    return RingPlan(tiles, flow, {for (var i = 0; i < cities.length; i++) cities[i].id: interiorOf[i]});
  }

  // ---- towers behind the ring ---------------------------------------------------------

  /// How near a tower must stand to a wall tile to cover it (a tower reaches 5).
  static const int cover = 4;

  /// Towers a ring gets at most.
  static const int maxTowers = 10;

  /// Where towers should go so that every wall of the closed ring round
  /// [cities] lies within [cover] of one (the towers that stand count): tiles
  /// inside the ring, next to the wall, on open land, the ones that cover most
  /// first. Empty if the ring is covered or not closed.
  static List<Position> towerSites(GameState state, String me, List<Building> cities) {
    if (cities.isEmpty) return const [];
    final flood = _flood(state, me, cities);
    if (!flood.closed || flood.boundary.isEmpty) return const [];
    final ring = flood.boundary;
    final towers = [
      for (final b in state.buildings)
        if (b.ownerID == me && b.type == BuildingType.defensiveTower) b.position,
    ];
    var open = [for (final p in ring) if (towers.every((t) => t.manhattanDistance(p) > cover)) p];
    if (open.isEmpty) return const [];
    final candidates = <Position>[];
    for (final p in flood.inside.values) {
      if (ring.every((r) => r.manhattanDistance(p) > 2)) continue;
      final t = state.map.getTile(p);
      if (!t.canBuildDefenceOn || t.resourceType != null) continue; // open land: the resources stay free
      if (BuildRules.zoneError(state, me, BuildingType.defensiveTower, p) != null) continue;
      candidates.add(p);
    }
    candidates.sortSame((a, b) {
      final c = a.x.compareTo(b.x);
      return c != 0 ? c : a.y.compareTo(b.y);
    });
    final sites = <Position>[];
    while (open.isNotEmpty && sites.length < maxTowers) {
      Position? best;
      var bestGain = 0;
      for (final c in candidates) {
        var gain = 0;
        for (final p in open) {
          if (c.manhattanDistance(p) <= cover) gain++;
        }
        if (gain > bestGain) {
          bestGain = gain;
          best = c;
        }
      }
      if (best == null) break;
      final chosen = best;
      sites.add(chosen);
      open = [for (final p in open) if (chosen.manhattanDistance(p) > cover) p];
    }
    return sites;
  }
}

/// What walkers from the cities reach (see [RingPlanner._flood]).
class _Flood {
  final bool closed;
  final Map<int, Position> inside;
  final List<Position> boundary;
  _Flood(this.closed, this.inside, this.boundary);
}

/// A flow network on arrays (Dinic): the planner asks it for the cheapest cut.
class _Net {
  final Int32List _head, _next, _to, _cap;
  int _count = 0;
  Int32List? _level;

  _Net(int nodes, int edges)
      : _head = Int32List(nodes)..fillRange(0, nodes, -1),
        _next = Int32List(edges * 2),
        _to = Int32List(edges * 2),
        _cap = Int32List(edges * 2);

  void add(int a, int b, int cap) {
    if (_count + 2 > _to.length) throw StateError('network too small');
    _to[_count] = b;
    _cap[_count] = cap;
    _next[_count] = _head[a];
    _head[a] = _count++;
    _to[_count] = a;
    _cap[_count] = 0;
    _next[_count] = _head[b];
    _head[b] = _count++;
  }

  bool _levels(int s, int t) {
    final level = _level = Int32List(_head.length)..fillRange(0, _head.length, -1);
    final queue = Int32List(_head.length);
    var from = 0, to = 0;
    queue[to++] = s;
    level[s] = 0;
    while (from < to) {
      final u = queue[from++];
      for (var e = _head[u]; e != -1; e = _next[e]) {
        final v = _to[e];
        if (_cap[e] > 0 && level[v] < 0) {
          level[v] = level[u] + 1;
          queue[to++] = v;
        }
      }
    }
    return level[t] >= 0;
  }

  /// The flow from [s] to [t], given up once it passes [stopAt].
  int maxFlow(int s, int t, int stopAt) {
    var total = 0;
    while (total <= stopAt && _levels(s, t)) {
      final level = _level!;
      final arc = Int32List.fromList(_head);
      final path = <int>[];
      var u = s;
      while (total <= stopAt) {
        if (u == t) {
          var f = 1 << 30;
          for (final e in path) {
            if (_cap[e] < f) f = _cap[e];
          }
          for (final e in path) {
            _cap[e] -= f;
            _cap[e ^ 1] += f;
          }
          total += f;
          path.clear();
          u = s;
          continue;
        }
        var advanced = false;
        for (var e = arc[u]; e != -1; e = _next[e]) {
          arc[u] = e;
          final v = _to[e];
          if (_cap[e] > 0 && level[v] == level[u] + 1) {
            path.add(e);
            u = v;
            advanced = true;
            break;
          }
        }
        if (advanced) continue;
        arc[u] = -1;
        if (path.isEmpty) break;
        final e = path.removeLast();
        u = _to[e ^ 1];
        arc[u] = _next[arc[u]];
      }
    }
    return total;
  }

  /// The nodes still reached from [s] over edges with capacity left.
  List<bool> reachable(int s) {
    final seen = List<bool>.filled(_head.length, false);
    final stack = <int>[s];
    seen[s] = true;
    while (stack.isNotEmpty) {
      final u = stack.removeLast();
      for (var e = _head[u]; e != -1; e = _next[e]) {
        final v = _to[e];
        if (_cap[e] > 0 && !seen[v]) {
          seen[v] = true;
          stack.add(v);
        }
      }
    }
    return seen;
  }
}
