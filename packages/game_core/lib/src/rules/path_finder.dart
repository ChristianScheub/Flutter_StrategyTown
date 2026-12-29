import '../models/same_entry.dart';
import 'dart:typed_data';
import 'terrain_events.dart';
import '../models/list_changes.dart';
import '../models/map/tile_map.dart';
import 'dart:collection';

import '../models/buildings/building.dart';
import '../models/buildings/wall.dart';
import '../models/game/diplomacy.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/map/tile.dart';
import '../models/units/unit.dart';
import 'air/air_bases.dart';
import 'combat_rules.dart';
import 'diplomacy_rules.dart';
import 'fog_of_war.dart';
import 'movement_rules.dart';
import 'stealth_rules.dart';
import 'swim_rules.dart';
import 'territory.dart';
import 'territory_rules.dart';
import 'territory_source.dart';
import 'tile_area.dart';
import '../models/same_sort.dart';

part 'path_finder_swim.dart';

/// Where a unit can walk. A unit moves one tile at a time (up, down, left or
/// right), with the action cost determined by the unit's stride. A step onto
/// land of the unit's owner costs half of any other step: costs are counted in
/// half tiles (own land 1, everything else 2).
///
/// A tile can be entered if it is walkable terrain and holds no hostile unit
/// and no hostile wall. A hostile non-wall building can only be entered as the
/// last step by a fighter (that takes the building over), so it is never
/// walked through; hostile towers, fortresses and flak towers block like
/// walls (they are attacked, never entered). Own units and buildings do not block. Because walls and
/// water block, a closed wall line really keeps enemy walkers out.
///
/// The land of a player the unit is at peace or in a pact with is closed to it, for every kind of unit (see
/// [TerritoryRules.closedOwners]): such a tile cannot be entered, whatever it is. War, an alliance and unclaimed land are open.
class PathFinder {
  PathFinder._();

  static const _dirs = [(1, 0), (-1, 0), (0, 1), (0, -1)];

  /// The tiles around the start of a search kept in arrays (see [_path]):
  /// [_window] tiles wide, a stamp per search instead of clearing them.
  static const _window = 256, _half = 128;
  static const maxReachSteps = _half;
  static final Int32List _gValue = Int32List(_window * _window);
  static final Int32List _gStamp = Int32List(_window * _window);
  static final Uint8List _step = Uint8List(_window * _window);
  static int _gen = 0;

  /// Calls and time of the searches (a tool switches [measure] on). The counters are the work counters of the
  /// performance gate (arsenal concept N-02): they count only the searches that were computed (a hit of a memo
  /// counts nothing), and only while [measure] is on, so the normal path pays one boolean test.
  /// [pathNodes]: the tiles that [path] expanded; [reachNodes]: the tiles that [reachable] reached, **the start
  /// tile included** (a walk of `r` steps on an open field gives `2r(r + 1) + 1`).
  static bool measure = false;
  static int pathCalls = 0, pathMicros = 0, reachCalls = 0, reachMicros = 0, pathNodes = 0, reachNodes = 0;

  /// Whether a hostile unit on [target] stops [unit] from entering it: the
  /// same as [CombatRules.blockingUnitAt] being non-null, read from the
  /// blocked tiles the searches work out anyway.
  static bool blocked(GameState state, Unit unit, Position target) =>
      _Context.of(state, unit).hostileUnits.contains(_key(target.x, target.y));

  /// The tiles [unit] reaches within [budget] whole actions (and the half one it may hold) with the whole actions each costs: what
  /// `actionsLeft` goes down by, so 0 for a tile that the half point pays. [covert] asks for the covert variant of the closed land
  /// (6.2.3 rule 1): it has an effect only for a unit with a stealth (the effective flag, [_covertOf]), and a caller sets it only when it will
  /// issue a covert move.
  static Map<Position, int> reachable(GameState state, Unit unit, int budget, {bool covert = false}) {
    final stride = MovementRules.strideOf(state, unit);
    return _reach(state, unit, (budget * 2 + (unit.halfPoint ? 1 : 0)) * stride, stride, covert, _Cost.points);
  }

  /// A search bounded by tile distance, returning costs in steps (own land counts like any other).
  static Map<Position, int> reachableSteps(GameState state, Unit unit, int steps, {bool covert = false}) =>
      _reach(state, unit, steps, 1, covert, _Cost.steps);

  /// The tiles [unit] can move to now, with their costs in half tiles (own land 1 a step, other land 2).
  static Map<Position, int> moveCosts(GameState state, Unit unit, {bool covert = false}) {
    final stride = MovementRules.strideOf(state, unit);
    return _reach(state, unit, unit.moveHalves * stride, stride, covert, _Cost.halfTiles);
  }

  /// The cheapest route to [target], a tile of [costs] (the answer of [moveCosts] for the same unit).
  static List<Position> cheapestRoute(GameState state, Unit unit, Map<Position, int> costs, Position target, {bool covert = false}) {
    if (SwimRules.canSwim(state, unit)) {
      return _SwimSearch(state, unit).route(unit.position, costs[target]!, target);
    }
    final ctx = _Context.of(state, unit, covert: _covertOf(unit, covert));
    final route = <Position>[];
    var at = target;
    while (at != unit.position) {
      route.add(at);
      final before = costs[at]! - ctx.stepCost(at.x, at.y);
      for (final (dx, dy) in _dirs) {
        final p = Position(x: at.x + dx, y: at.y + dy);
        if (costs[p] == before && (p == unit.position || ctx.enterAt(p.x, p.y) == _Enter.yes)) {
          at = p;
          break;
        }
      }
    }
    return route.reversed.toList();
  }

  static Map<Position, int> _reach(GameState state, Unit unit, int budget, int stride, bool covert, _Cost cost) {
    // A boat on the seabed of a drought goes nowhere, and an aircraft with a base only flies air orders from it.
    if ((unit.isNaval && TerrainEvents.stranded(state, unit)) || AirBases.isBased(unit)) return <Position, int>{};
    final cov = _covertOf(unit, covert);
    // The whole actions are worked out from the half tiles, so a walk is made once for both.
    if (cost == _Cost.points && SwimRules.canSwim(state, unit)) {
      final held = unit.halfPoint ? 1 : 0;
      return _SwimSearch(state, unit)
          .reach(unit.position, budget)
          .map((p, c) => MapEntry(p, ((c + stride - 1) ~/ stride - held + 1) ~/ 2));
    }
    if (cost == _Cost.points) {
      final halves = _reach(state, unit, budget, stride, covert, _Cost.halfTiles);
      if (halves is! _ReachMap) return halves;
      return halves.points(stride, unit.halfPoint ? 1 : 0);
    }
    if (SwimRules.canSwim(state, unit)) {
      return _SwimSearch(state, unit).reach(unit.position, budget, steps: cost == _Cost.steps);
    }
    if (memoize) {
      // Exact: the answer only depends on what the context holds (it is
      // carried to a new context only when that holds the same), on the
      // start, the budget, the kind of unit and the covert flag.
      final ctx = _Context.of(state, unit, covert: cov);
      final key = _ReachKey(_key(unit.position.x, unit.position.y), budget, stride,
          (unit.canCapture ? 1 : 0) + (unit.isNaval ? 2 : 0) + (cov ? 4 : 0) + cost.index * 8);
      return ctx.reach[key] ??= _reachableMeasured(state, unit, budget, stride, cov, cost);
    }
    return _reachableMeasured(state, unit, budget, stride, cov, cost);
  }

  /// The covert flag that counts: only a unit with a stealth can go covert (the flag is ignored for every other unit).
  static bool _covertOf(Unit unit, bool covert) => covert && unit.spec.stealth != null;

  static Map<Position, int> _reachableMeasured(GameState state, Unit unit, int budget, int stride, bool covert, _Cost cost) {
    if (measure) {
      final w = Stopwatch()..start();
      final r = _reachable(state, unit, budget, stride, covert, cost);
      reachCalls++;
      reachNodes += r.length; // the start tile and the tiles reached
      reachMicros += w.elapsedMicroseconds;
      return r;
    }
    return _reachable(state, unit, budget, stride, covert, cost);
  }

  static Map<Position, int> _reachable(GameState state, Unit unit, int budget, int stride, bool covert, _Cost cost) {
    // The queue's buffers are used again from walk to walk; a walk started
    // while another runs gets its own.
    if (_queueBusy) {
      return _reachableWith(state, unit, budget, stride, covert, cost, Int32List(256), Int32List(256), Int32List(256), Int32List(256),
          Int32List(256), Int32List(256), _Fifo());
    }
    _queueBusy = true;
    try {
      return _reachableWith(state, unit, budget, stride, covert, cost, _qx, _qy, _qc, _rx, _ry, _rc, _ownQueue);
    } finally {
      _queueBusy = false;
    }
  }

  static Int32List _qx = Int32List(1024), _qy = Int32List(1024), _qc = Int32List(1024);

  /// The tiles reached (not the start) with their costs, as the walk finds
  /// them: made into the answer's lists once their number is known.
  static Int32List _rx = Int32List(1024), _ry = Int32List(1024), _rc = Int32List(1024);
  static bool _queueBusy = false;

  /// The tiles of own land reached, which are cheaper to walk on from.
  static final _Fifo _ownQueue = _Fifo();

  static Map<Position, int> _reachableWith(GameState state, Unit unit, int budget, int stride, bool covert, _Cost cost, Int32List xs,
      Int32List ys, Int32List cs, Int32List rx, Int32List ry, Int32List rc, _Fifo own) {
    final ctx = _Context.of(state, unit, covert: covert);
    final start = unit.position;
    // The tiles reached in order with their costs (the answer); tiles outside
    // the array are remembered by key.
    var found = 0;
    Set<int>? outside;
    // The tiles in the map are marked in an array around the start (asking
    // the map for every neighbour was most of the work); the walk, and so the
    // order of the map, is the same.
    if (++_reachGen >= 0x3fffffff) {
      _reachStamp.fillRange(0, _reachStamp.length, 0);
      _reachGen = 1;
    }
    final gen = _reachGen;
    final ox = start.x - _half, oy = start.y - _half;
    _reachStamp[_half * _window + _half] = gen;
    // The queue: tiles in the order they were reached, with their cost (the
    // first [n] entries of the buffers).
    xs[0] = start.x;
    ys[0] = start.y;
    cs[0] = 0;
    var n = 1;
    // Tiles are walked on from in the order of their cost, so the first way
    // found to a tile is the cheapest: a step costs what the tile entered
    // costs. A step of 2 goes to the queue above, a step of 1 (own land) to
    // [own]; both fill in rising order, and the cheaper head is taken. With no
    // own land at hand the second stays empty.
    own.clear();
    final halved = cost != _Cost.steps;
    final unitCost = halved ? 2 : 1;
    var q = 0;
    while (q < n || own.isNotEmpty) {
      final int px, py, c;
      if (own.isNotEmpty && (q >= n || own.cost < cs[q])) {
        px = own.x;
        py = own.y;
        c = own.cost;
        own.pop();
      } else {
        px = xs[q];
        py = ys[q];
        c = cs[q];
        q++;
      }
      if (c >= budget) continue;
      for (var di = 0; di < 4; di++) {
        final nx = di == 0 ? px + 1 : (di == 1 ? px - 1 : px);
        final ny = di == 2 ? py + 1 : (di == 3 ? py - 1 : py);
        final ix = nx - ox, iy = ny - oy;
        final inside = ix >= 0 && ix < _window && iy >= 0 && iy < _window;
        if (inside) {
          if (_reachStamp[ix * _window + iy] == gen) continue;
        } else if (nx == start.x && ny == start.y || (outside != null && outside.contains(_key(nx, ny)))) {
          continue;
        }
        final enter = ctx.enterAt(nx, ny);
        if (enter == _Enter.no) continue;
        final step = halved ? ctx.stepCost(nx, ny) : 1;
        final nc = c + step;
        if (nc > budget) continue;
        if (inside) {
          _reachStamp[ix * _window + iy] = gen;
        } else {
          (outside ??= {}).add(_key(nx, ny));
        }
        if (found == rx.length) {
          final bx = Int32List(found * 2)..setRange(0, found, rx);
          final by = Int32List(found * 2)..setRange(0, found, ry);
          final bc = Int32List(found * 2)..setRange(0, found, rc);
          if (identical(rx, _rx)) {
            _rx = bx;
            _ry = by;
            _rc = bc;
          }
          rx = bx;
          ry = by;
          rc = bc;
        }
        rx[found] = nx;
        ry[found] = ny;
        rc[found++] = nc;
        if (enter == _Enter.yes && step != unitCost) {
          own.add(nx, ny, nc);
        } else if (enter == _Enter.yes) {
          // goal-only tiles are not walked through
          if (n == xs.length) {
            final bx = Int32List(n * 2)..setRange(0, n, xs);
            final by = Int32List(n * 2)..setRange(0, n, ys);
            final bc = Int32List(n * 2)..setRange(0, n, cs);
            if (identical(xs, _qx)) {
              _qx = bx;
              _qy = by;
              _qc = bc;
            }
            xs = bx;
            ys = by;
            cs = bc;
          }
          xs[n] = nx;
          ys[n] = ny;
          cs[n++] = nc;
        }
      }
    }
    return _ReachMap(start, found, rx, ry, rc).._index();
  }

  static final Int32List _reachStamp = Int32List(_window * _window);
  static int _reachGen = 0;

  /// The cost of the cheapest route to [target], or null if there is none
  /// within [maxNodes] explored tiles.
  /// While on, routes are remembered by (kind of unit, start, target, budget).
  /// An AI turns this on for its own turn: its soldiers stand in heaps and ask
  /// the same question again and again. Hostile units and buildings do not move
  /// while it plays, so the answers stay good for the turn (a wall that falls
  /// during the turn is only noticed in the next one).
  static bool memoize = false;
  static final Map<_RouteKey, List<Position>> _memo = {};

  /// Stands in [_memo] for a search that found no route.
  static final List<Position> _noRoute = List.unmodifiable(const <Position>[]);

  /// Targets (and kinds of unit) a search failed to reach during this turn:
  /// later searches for them look at the target's enclosure first.
  static final Set<(int, int)> _failedTargets = {};

  static void clearMemo() {
    _memo.clear();
    _failedTargets.clear();
    for (final c in _Context._cache.values.expand((l) => l).whereType<_Context>()) {
      c.reach = {};
      c.enclosures = {};
      c.enterCache = List.filled(4, null);
    }
  }

  /// Whether every pair of players is at war under [a] exactly when it is
  /// under [b] (what a search asks of the diplomacy about hostility; whose land is closed is asked in
  /// [TerritoryRules.sameBorders]).
  static bool sameWars(Diplomacy a, Diplomacy b) => _Context._sameWars(a, b);

  /// Runs [search] as a question about a world that is not the game's (a copy with another diplomacy, for what the war prompt
  /// asks): the routes it finds are not remembered, and the contexts and the route memo of the real game stay as they were.
  static T whatIf<T>(T Function() search) {
    final wasMemoizing = memoize, wasTransient = _transient;
    memoize = false;
    _transient = true;
    try {
      return search();
    } finally {
      memoize = wasMemoizing;
      _transient = wasTransient;
    }
  }

  static bool _transient = false;

  /// The way for a long trip: [path] takes the fewest tiles, this one the fewest half tiles (own land counts half), so it may go round over
  /// own land. It leaves the way of [path] only when that is strictly cheaper, and no tile [avoid] names is taken that [path] does not take
  /// itself. Null where [path] is null; the way of [path] when the search for a cheaper one runs into [maxNodes].
  static List<Position>? cheapPath(GameState state, Unit unit, Position target,
      {int maxNodes = 4000, bool covert = false, bool Function(Position)? avoid}) {
    final plain = path(state, unit, target, maxNodes: maxNodes, covert: covert);
    // A swimmer's way already counts what own land and water take.
    if (plain == null || plain.isEmpty || SwimRules.canSwim(state, unit)) return plain;
    final ctx = _Context.of(state, unit, covert: _covertOf(unit, covert));
    if (ctx._land == null) return plain;
    var bound = 0;
    for (final p in plain) {
      bound += ctx.stepCost(p.x, p.y);
    }
    // No way costs less than one half tile a step.
    final line = unit.position.manhattanDistance(target);
    if (bound <= line) return plain;
    final keep = avoid == null ? const <int>{} : {for (final p in plain) _key(p.x, p.y)};
    // A way is ordered by its cost and then by its tiles (both in one number), so the search is A* with the straight line as the rest.
    const unitCost = 1 << 14;
    final startKey = _key(unit.position.x, unit.position.y), targetKey = _key(target.x, target.y);
    final limit = bound * unitCost;
    final best = <int, int>{startKey: 0};
    final from = <int, int>{};
    final open = _KeyHeap()..add(line * unitCost + line, startKey);
    var explored = 0;
    while (open.isNotEmpty && explored < maxNodes) {
      final key = open.removeFirst();
      if (key == targetKey) {
        final route = <Position>[];
        for (var at = targetKey; at != startKey; at = from[at]!) {
          route.add(Position(x: (at >> _bits) - _shift, y: (at & _mask) - _shift));
        }
        return route.reversed.toList();
      }
      explored++;
      final x = (key >> _bits) - _shift, y = (key & _mask) - _shift;
      final here = best[key]!;
      for (final (dx, dy) in _dirs) {
        final nx = x + dx, ny = y + dy, next = _key(nx, ny);
        final enter = ctx.enterAt(nx, ny);
        if (enter == _Enter.no || (enter != _Enter.yes && next != targetKey)) continue;
        final g = here + ctx.stepCost(nx, ny) * unitCost + 1;
        final known = best[next];
        if (known != null && known <= g) continue;
        final rest = (nx - target.x).abs() + (ny - target.y).abs();
        final f = g + rest * unitCost + rest;
        // Only a way that costs less than the plain one is of use.
        if (f >= limit) continue;
        if (avoid != null && !keep.contains(next) && avoid(Position(x: nx, y: ny))) continue;
        best[next] = g;
        from[next] = key;
        open.add(f, next);
      }
    }
    return plain;
  }

  /// Whether every tile of [route] can still be walked by [unit] (a kept route: a unit, a wall or a border may be in the way since).
  static bool isOpen(GameState state, Unit unit, List<Position> route, {bool covert = false}) {
    final ctx = _Context.of(state, unit, covert: _covertOf(unit, covert));
    for (var i = 0; i < route.length; i++) {
      final enter = ctx.enterAt(route[i].x, route[i].y);
      if (enter == _Enter.no &&
          SwimRules.canSwim(state, unit) &&
          _SwimSearch(state, unit)._water(route[i].x, route[i].y, _key(route[i].x, route[i].y))) {
        continue;
      }
      if (enter == _Enter.no || (enter != _Enter.yes && i != route.length - 1)) return false;
    }
    return true;
  }

  static List<Position>? path(GameState state, Unit unit, Position target,
      {int maxNodes = 4000, bool covert = false}) {
    if ((unit.isNaval && TerrainEvents.stranded(state, unit)) || AirBases.isBased(unit)) return null;
    final cov = _covertOf(unit, covert);
    if (SwimRules.canSwim(state, unit)) {
      final city = CombatRules.hostileBuildingAt(state, unit.ownerID, target)?.type == BuildingType.cityCenter;
      return _SwimSearch(state, unit).path(unit.position, target,
          turn: 2 * unit.maxActions * MovementRules.strideOf(state, unit), city: city, maxNodes: maxNodes);
    }
    if (memoize) {
      final key = _RouteKey(
        (unit.canCapture ? 1 : 0) + (unit.isNaval ? 2 : 0) + (unit.isAir ? 4 : 0) + (cov ? 8 : 0),
        unit.ownerID,
        _key(unit.position.x, unit.position.y),
        _key(target.x, target.y),
        maxNodes,
        identityHashCode(state.buildings), // what-if worlds (other buildings) get their own answers
      );
      final known = _memo[key];
      if (known != null) return identical(known, _noRoute) ? null : known;
      final route = _pathMeasured(state, unit, target, maxNodes, cov);
      _memo[key] = route ?? _noRoute;
      return route;
    }
    return _pathMeasured(state, unit, target, maxNodes, cov);
  }

  static List<Position>? _pathMeasured(GameState state, Unit unit, Position target, int maxNodes, bool covert) {
    if (measure) {
      final w = Stopwatch()..start();
      final r = _path(state, unit, target, maxNodes, covert);
      pathCalls++;
      pathMicros += w.elapsedMicroseconds;
      return r;
    }
    return _path(state, unit, target, maxNodes, covert);
  }

  // Tiles are keyed by one integer in the searches: hashing a Position (an
  // Equatable) allocates, and a search touches thousands of tiles. Plain
  // arithmetic keeps this exact on the web, where bit operations are 32 bit.
  static const _span = 32768, _shift = 16384, _bits = 15, _mask = 32767;
  static int _key(int x, int y) => (x + _shift) * _span + (y + _shift);

  static List<Position>? _path(GameState state, Unit unit, Position target, int maxNodes, bool covert) {
    // One heap is used again from search to search (its lists keep their
    // size); a search started while another runs gets its own.
    if (_heapBusy) return _pathWith(state, unit, target, maxNodes, covert, _KeyHeap());
    _heapBusy = true;
    try {
      return _pathWith(state, unit, target, maxNodes, covert, _heap.._n = 0);
    } finally {
      _heapBusy = false;
    }
  }

  static final _KeyHeap _heap = _KeyHeap();
  static bool _heapBusy = false;

  /// Set by a search for a hostile city centre before it looks for a way to a
  /// tile next to it: only a way shorter than this is of use to it, so that
  /// search stops once no such way can be left (see [_pathInWindow]).
  static int _routeBound = _noBound;
  static const _noBound = 1 << 30;

  /// A tile next to a hostile city that the next search for a way to that city
  /// should look at first (the caller knows a way that ended there in a world
  /// like this one): which tile is looked at first changes how long the search
  /// takes, not what it finds.
  static Position? sideHint;

  static List<Position>? _pathWith(
      GameState state, Unit unit, Position target, int maxNodes, bool covert, _KeyHeap open) {
    final bound = _routeBound;
    _routeBound = _noBound;
    final hint = sideHint;
    sideHint = null;
    if (unit.position == target) return const [];
    final ctx = _Context.of(state, unit, covert: covert);
    if (ctx.enterAt(target.x, target.y) == _Enter.no) {
      // A hostile city centre is attacked, never entered: the way to it
      // (as the computer players ask for it) ends next to it.
      final b = unit.isAir ? null : CombatRules.hostileBuildingAt(state, unit.ownerID, target);
      if (b == null || b.type != BuildingType.cityCenter) return null;
      // The shortest of the ways to the four tiles next to the city (the first
      // of them in the order east, west, south, north when several are equally
      // short). They are looked for nearest first: a way found sets a bound for
      // the others, which stop when no way within it can be left (the search
      // for a tile that cannot be reached would else use up its nodes).
      const sides = [(1, 0), (-1, 0), (0, 1), (0, -1)];
      final here = unit.position;
      final near = [
        for (var i = 0; i < 4; i++)
          (
            hint != null && hint.x == target.x + sides[i].$1 && hint.y == target.y + sides[i].$2 ? 0 : 1,
            here.manhattanDistance(Position(x: target.x + sides[i].$1, y: target.y + sides[i].$2)),
            i
          ),
      ]..sortSame((a, b) {
          if (a.$1 != b.$1) return a.$1.compareTo(b.$1);
          return a.$2 != b.$2 ? a.$2.compareTo(b.$2) : a.$3.compareTo(b.$3);
        });
      List<Position>? best;
      var bestSide = 4;
      for (final (_, straight, i) in near) {
        // A way to the tile is at least as long as the straight line to it. One
        // from a side after the best's has to be shorter than the best, one
        // from a side before it only not longer.
        final room = best == null ? _noBound : (i < bestSide ? best.length + 1 : best.length);
        if (straight >= room) continue;
        final n = Position(x: target.x + sides[i].$1, y: target.y + sides[i].$2);
        _routeBound = room;
        final r = _path(state, unit, n, maxNodes, covert);
        if (r != null && (best == null || r.length < room)) {
          best = r;
          bestSide = i;
        }
      }
      return best == null ? null : [...best, target];
    }

    final tx = target.x, ty = target.y;
    final targetKey = _key(tx, ty);
    final sx = unit.position.x, sy = unit.position.y;
    final startKey = _key(sx, sy);
    final shutKey = (targetKey, (unit.canCapture ? 1 : 0) + (unit.isNaval ? 2 : 0));
    // A walled-in target this turn already proved shut off from here.
    if (memoize) {
      final shut = ctx.enclosures[shutKey]?.$2;
      if (shut != null && !shut.touches(sx, sy)) return null;
    }
    // A search that stays in the array around its start (nearly all of them)
    // keeps its queue as one number per entry; one that leaves it is made again
    // below, with the same result.
    final line = (sx - tx).abs() + (sy - ty).abs();
    if (2 * maxNodes + line < _packedLimit && (tx - sx).abs() < _half - 1 && (ty - sy).abs() < _half - 1) {
      final found = _pathInWindow(ctx, sx, sy, tx, ty, shutKey, maxNodes, bound);
      if (!_leftWindow) return found;
    }
    // The costs and the way back are kept in arrays for the tiles around the
    // start (the way back as the step taken), in maps for tiles farther off:
    // the same values as with maps alone, without hashing every tile.
    if (++_gen >= 0x3fffffff) {
      _gStamp.fillRange(0, _gStamp.length, 0);
      _gen = 1;
    }
    final gen = _gen;
    final gStamp = _gStamp, gValue = _gValue, stepAt = _step;
    final ox = sx - _half, oy = sy - _half;
    Map<int, int>? gFar, fromFar;

    final startSlot = _half * _window + _half;
    gStamp[startSlot] = gen;
    gValue[startSlot] = 0;
    open.add((sx - tx).abs() + (sy - ty).abs(), startKey);
    var explored = 0;
    List<Position>? found;
    // The context's array of answers for this kind of unit (none for a
    // what-if copy, which asks its base first).
    final naval = ctx._naval, captures = ctx._captures;
    final cache = ctx._base == null ? ctx._enterCacheAt(tx, ty) : null;
    // A what-if copy asks its base for every tile but the one it changed
    // ([_Context.enterAt]): its answers are those of the base's array.
    final baseCtx = ctx._base;
    final hypoCache = baseCtx == null ? null : (baseCtx.enterCache[(naval ? 2 : 0) + (captures ? 1 : 0)] ??= _EnterCache(tx, ty));
    final changedKey = ctx._changedKey;
    final seen = cache ?? hypoCache;
    final near = seen?.near;
    final cox = seen?.ox ?? 0, coy = seen?.oy ?? 0;

    // Most routes are short and found within the first few tiles: those need
    // no look at the target's surroundings. What-if copies of the game (one
    // wall more) are asked how long the way gets, which it mostly still is:
    // they search straight away. The search runs until [limit] tiles are
    // explored; stopping at the first limit and going on later explores
    // exactly what one run would.
    var quick = memoize && maxNodes > _quickNodes && ctx._base == null;
    var limit = quick ? _quickNodes : maxNodes;
    while (true) {
      while (explored < limit && open.isNotEmpty) {
        final pk = open.removeFirst();
        if (pk == targetKey) {
          final route = <Position>[];
          var cur = targetKey;
          while (cur != startKey) {
            final cx = (cur >> _bits) - _shift, cy = (cur & _mask) - _shift;
            route.add(Position(x: cx, y: cy));
            final ix = cx - ox, iy = cy - oy;
            if (ix < 0 || ix >= _window || iy < 0 || iy >= _window) {
              cur = fromFar![cur]!;
            } else {
              final d = _dirs[stepAt[ix * _window + iy]];
              cur = _key(cx - d.$1, cy - d.$2);
            }
          }
          found = route.reversed.toList();
          break;
        }
        explored++;
        if (measure) pathNodes++;
        final px = (pk >> _bits) - _shift, py = (pk & _mask) - _shift;
        final ipx = px - ox, ipy = py - oy;
        final int gHere;
        if (ipx >= 0 && ipx < _window && ipy >= 0 && ipy < _window) {
          final at = ipx * _window + ipy;
          gHere = gStamp[at] == gen ? gValue[at] : 1 << 30;
        } else {
          gHere = gFar?[pk] ?? 1 << 30;
        }
        final base = gHere + 1;
        // The tile this one was reached from is one step cheaper: nothing to
        // improve there, so it is left out (the step taken and the way back are
        // opposite: 0 and 1, 2 and 3 in the order of [_dirs]).
        var back = -1;
        if (pk != startKey) {
          if (ipx >= 0 && ipx < _window && ipy >= 0 && ipy < _window) {
            back = stepAt[ipx * _window + ipy] ^ 1;
          } else {
            final from = fromFar![pk]!;
            final fx = (from >> _bits) - _shift, fy = (from & _mask) - _shift;
            back = fx > px ? 0 : (fx < px ? 1 : (fy > py ? 2 : 3));
          }
        }
        // The four neighbours in the order of [_dirs], worked out in place
        // (a record per step made each sum a call).
        for (var di = 0; di < 4; di++) {
          if (di == back) continue;
          final nx = di == 0 ? px + 1 : (di == 1 ? px - 1 : px);
          final ny = di == 2 ? py + 1 : (di == 3 ? py - 1 : py);
          // [_Context.enterAt], with the array of answers read in place.
          final int enter;
          final nk = _key(nx, ny);
          if (hypoCache != null && nk == changedKey) {
            enter = ctx.enterAt(nx, ny).index;
          } else {
            final cix = nx - cox, ciy = ny - coy;
            if (near != null && cix >= 0 && cix < _EnterCache._size && ciy >= 0 && ciy < _EnterCache._size) {
              final at = cix * _EnterCache._size + ciy;
              var known = near[at];
              if (known == 0) {
                known = (baseCtx ?? ctx)._enterAt(nx, ny, nk, naval, captures).index + 1;
                near[at] = known;
              }
              enter = known - 1;
            } else {
              // Farther off: the chunk of the last answer ([_Context._enterFor], written out).
              final chunk = seen!.chunkOf(nx, ny);
              final place = ((nx & 31) << 5) | (ny & 31);
              var known = chunk[place];
              if (known == 0) {
                known = (baseCtx ?? ctx)._enterAt(nx, ny, nk, naval, captures).index + 1;
                chunk[place] = known;
              }
              enter = known - 1;
            }
          }
          if (enter == _noIndex) continue;
          if (enter == _goalOnlyIndex && !(nx == tx && ny == ty)) continue;
          final ix = nx - ox, iy = ny - oy;
          if (ix < 0 || ix >= _window || iy < 0 || iy >= _window) {
            final far = gFar ??= <int, int>{};
            if (base < (far[nk] ?? 1 << 30)) {
              far[nk] = base;
              (fromFar ??= <int, int>{})[nk] = pk;
              open.add(base + (nx - tx).abs() + (ny - ty).abs(), nk);
            }
          } else {
            final at = ix * _window + iy;
            if (gStamp[at] != gen || base < gValue[at]) {
              gStamp[at] = gen;
              gValue[at] = base;
              stepAt[at] = di;
              open.add(base + (nx - tx).abs() + (ny - ty).abs(), nk);
            }
          }
        }
      }
      // The run ended: the target was found, or nothing is left to explore,
      // or the limit is reached.
      if (quick) {
        if (found != null || !open.isNotEmpty) {
          if (found == null) _failedTargets.add(shutKey);
          return found;
        }
        // A walled-in target can only be reached from next to its enclosure.
        // Searches for one mostly run into their node limit, so its enclosure is
        // looked at now: a small one always, a larger one for long searches
        // (questions like "is my city sealed off?") and for targets a search of
        // this turn already failed to reach.
        final enclosureLimit = (maxNodes >= 6000 || _failedTargets.contains(shutKey))
            ? _enclosureLimit
            : _smallEnclosureLimit;
        var known = ctx.enclosures[shutKey];
        if (known == null || (known.$2 == null && known.$1 < enclosureLimit)) {
          known = ctx.enclosures[shutKey] = (enclosureLimit, _enclosure(ctx, tx, ty, enclosureLimit));
        }
        final shut = known.$2;
        if (shut != null && !shut.touches(sx, sy)) return null;
        quick = false;
        limit = maxNodes;
        continue;
      }
      break;
    }
    if (found != null) return found;
    if (memoize) _failedTargets.add(shutKey);
    return null;
  }

  /// The tiles of [_pathInWindow]'s array, one number each: the search it
  /// belongs to (14 bits, counted up from 1), the step that reached the tile
  /// (2 bits) and the cost so far (15 bits: it stays below [_packedLimit]).
  static final Int32List _cell = Int32List(_window * _window);
  static int _cellGen = 0;
  static const _cellValueMask = 0x7fff, _cellStepShift = 15, _cellGenShift = 17, _cellGenLast = 0x3fff;

  /// Orders of the queue must stay below this for [_pathInWindow] (a tile's
  /// place in the array takes 16 bits of an entry, the order the rest). An
  /// order is a cost plus the distance left, at most twice the tiles explored
  /// plus the distance from the start to the target.
  static const _packedLimit = 32000;

  /// Whether a tile's cell [was] says this search has not reached it yet, or
  /// not as cheaply as [base]: only such a tile is asked about whether it can
  /// be entered (for any other the answer changes nothing).
  @pragma('vm:prefer-inline')
  static bool _newer(int was, int gen, int base) => was >> _cellGenShift != gen || base < (was & _cellValueMask);

  /// Whether the last [_pathInWindow] had to give up: the search wanted a tile
  /// outside the array around its start.
  static bool _leftWindow = false;

  static final _PackedHeap _packed = _PackedHeap();
  static bool _packedBusy = false;

  /// [_pathWith]'s search for a target inside the array around the start, with
  /// the tiles named by their place in it (no keys to unpack, one number per
  /// queue entry): the same tiles in the same order, so the same route. When it
  /// needs a tile outside the array it stops and sets [_leftWindow]; the search
  /// is then made again the general way.
  static List<Position>? _pathInWindow(
      _Context ctx, int sx, int sy, int tx, int ty, (int, int) shutKey, int maxNodes, int bound) {
    _leftWindow = false;
    if (++_cellGen > _cellGenLast) {
      _cell.fillRange(0, _cell.length, 0);
      _cellGen = 1;
    }
    final gen = _cellGen;
    final cell = _cell;
    final ox = sx - _half, oy = sy - _half;
    const startSlot = _half * _window + _half;
    final targetSlot = (tx - ox) * _window + (ty - oy);
    cell[startSlot] = gen << _cellGenShift;
    final owns = !_packedBusy;
    final open = owns ? (_packed.._n = 0) : _PackedHeap();
    if (owns) _packedBusy = true;
    try {
      open.add((sx - tx).abs() + (sy - ty).abs(), startSlot);
      var explored = 0;
      List<Position>? found;
      final naval = ctx._naval, captures = ctx._captures;
      final cache = ctx._base == null ? ctx._enterCacheAt(tx, ty) : null;
      final baseCtx = ctx._base;
      final hypoCache = baseCtx == null ? null : (baseCtx.enterCache[(naval ? 2 : 0) + (captures ? 1 : 0)] ??= _EnterCache(tx, ty));
      final changedKey = ctx._changedKey;
      final seen = cache ?? hypoCache;
      final near = seen?.near;
      final cox = seen?.ox ?? 0, coy = seen?.oy ?? 0;
      var quick = memoize && maxNodes > _quickNodes && ctx._base == null;
      var limit = quick ? _quickNodes : maxNodes;
      final bounded = bound < _noBound;
      while (true) {
        while (explored < limit && open.isNotEmpty) {
          // The orders taken from the queue only grow (the distance left never
          // drops by more than a step): once the nearest is as far as a way
          // that is no use, none that is of use can be found.
          if (bounded && open.minOrder >= bound) return null;
          final slot = open.removeFirst();
          if (slot == targetSlot) {
            // The route from the target back to the start, written into a list
            // of its length from the end: no growing, no reversed copy.
            var length = 0;
            var cur = targetSlot;
            while (cur != startSlot) {
              length++;
              final d = (cell[cur] >> _cellStepShift) & 3;
              cur = d == 0 ? cur - _window : (d == 1 ? cur + _window : (d == 2 ? cur - 1 : cur + 1));
            }
            final route = List<Position>.filled(length, Position(x: ox + (targetSlot >> 8), y: oy + (targetSlot & 255)), growable: true);
            cur = targetSlot;
            for (var at = length - 1; at > 0; at--) {
              final d = (cell[cur] >> _cellStepShift) & 3;
              cur = d == 0 ? cur - _window : (d == 1 ? cur + _window : (d == 2 ? cur - 1 : cur + 1));
              route[at - 1] = Position(x: ox + (cur >> 8), y: oy + (cur & 255));
            }
            found = route;
            break;
          }
          explored++;
          if (measure) pathNodes++;
          final ipx = slot >> 8, ipy = slot & 255;
          final px = ox + ipx, py = oy + ipy;
          final here = cell[slot];
          final base = (here & _cellValueMask) + 1;
          // The tile this one was reached from is left out (see [_pathWith]).
          final back = slot != startSlot ? ((here >> _cellStepShift) & 3) ^ 1 : -1;
          // The four neighbours in the order east, west, south, north, written
          // out one after the other (a loop over them keeps a dozen values on the
          // stack, and each knows which way it goes).
          if (back != 0 && (ipx >= _window - 1 || _newer(cell[slot + 256], gen, base))) {
            final nx = px + 1, ny = py;
            final int enter;
            if (hypoCache != null && _key(nx, ny) == changedKey) {
              enter = ctx.enterAt(nx, ny).index;
            } else {
              final cix = nx - cox, ciy = ny - coy;
              if (near != null && cix >= 0 && cix < _EnterCache._size && ciy >= 0 && ciy < _EnterCache._size) {
                final nat = cix * _EnterCache._size + ciy;
                var known = near[nat];
                if (known == 0) {
                  known = (baseCtx ?? ctx)._enterAt(nx, ny, _key(nx, ny), naval, captures).index + 1;
                  near[nat] = known;
                }
                enter = known - 1;
              } else {
                final chunk = seen!.chunkOf(nx, ny);
                final place = ((nx & 31) << 5) | (ny & 31);
                var known = chunk[place];
                if (known == 0) {
                  known = (baseCtx ?? ctx)._enterAt(nx, ny, _key(nx, ny), naval, captures).index + 1;
                  chunk[place] = known;
                }
                enter = known - 1;
              }
            }
            if (enter != _noIndex && (enter != _goalOnlyIndex || nx == tx && ny == ty)) {
              if (ipx >= _window - 1) {
                _leftWindow = true;
                return null;
              }
              final at = slot + 256;
              cell[at] = (gen << _cellGenShift) | (0 << _cellStepShift) | base;
              open.add(base + (nx - tx).abs() + (ny - ty).abs(), at);
            }
          }
          if (back != 1 && (ipx <= 0 || _newer(cell[slot - 256], gen, base))) {
            final nx = px - 1, ny = py;
            final int enter;
            if (hypoCache != null && _key(nx, ny) == changedKey) {
              enter = ctx.enterAt(nx, ny).index;
            } else {
              final cix = nx - cox, ciy = ny - coy;
              if (near != null && cix >= 0 && cix < _EnterCache._size && ciy >= 0 && ciy < _EnterCache._size) {
                final nat = cix * _EnterCache._size + ciy;
                var known = near[nat];
                if (known == 0) {
                  known = (baseCtx ?? ctx)._enterAt(nx, ny, _key(nx, ny), naval, captures).index + 1;
                  near[nat] = known;
                }
                enter = known - 1;
              } else {
                final chunk = seen!.chunkOf(nx, ny);
                final place = ((nx & 31) << 5) | (ny & 31);
                var known = chunk[place];
                if (known == 0) {
                  known = (baseCtx ?? ctx)._enterAt(nx, ny, _key(nx, ny), naval, captures).index + 1;
                  chunk[place] = known;
                }
                enter = known - 1;
              }
            }
            if (enter != _noIndex && (enter != _goalOnlyIndex || nx == tx && ny == ty)) {
              if (ipx <= 0) {
                _leftWindow = true;
                return null;
              }
              final at = slot - 256;
              cell[at] = (gen << _cellGenShift) | (1 << _cellStepShift) | base;
              open.add(base + (nx - tx).abs() + (ny - ty).abs(), at);
            }
          }
          if (back != 2 && (ipy >= _window - 1 || _newer(cell[slot + 1], gen, base))) {
            final nx = px, ny = py + 1;
            final int enter;
            if (hypoCache != null && _key(nx, ny) == changedKey) {
              enter = ctx.enterAt(nx, ny).index;
            } else {
              final cix = nx - cox, ciy = ny - coy;
              if (near != null && cix >= 0 && cix < _EnterCache._size && ciy >= 0 && ciy < _EnterCache._size) {
                final nat = cix * _EnterCache._size + ciy;
                var known = near[nat];
                if (known == 0) {
                  known = (baseCtx ?? ctx)._enterAt(nx, ny, _key(nx, ny), naval, captures).index + 1;
                  near[nat] = known;
                }
                enter = known - 1;
              } else {
                final chunk = seen!.chunkOf(nx, ny);
                final place = ((nx & 31) << 5) | (ny & 31);
                var known = chunk[place];
                if (known == 0) {
                  known = (baseCtx ?? ctx)._enterAt(nx, ny, _key(nx, ny), naval, captures).index + 1;
                  chunk[place] = known;
                }
                enter = known - 1;
              }
            }
            if (enter != _noIndex && (enter != _goalOnlyIndex || nx == tx && ny == ty)) {
              if (ipy >= _window - 1) {
                _leftWindow = true;
                return null;
              }
              final at = slot + 1;
              cell[at] = (gen << _cellGenShift) | (2 << _cellStepShift) | base;
              open.add(base + (nx - tx).abs() + (ny - ty).abs(), at);
            }
          }
          if (back != 3 && (ipy <= 0 || _newer(cell[slot - 1], gen, base))) {
            final nx = px, ny = py - 1;
            final int enter;
            if (hypoCache != null && _key(nx, ny) == changedKey) {
              enter = ctx.enterAt(nx, ny).index;
            } else {
              final cix = nx - cox, ciy = ny - coy;
              if (near != null && cix >= 0 && cix < _EnterCache._size && ciy >= 0 && ciy < _EnterCache._size) {
                final nat = cix * _EnterCache._size + ciy;
                var known = near[nat];
                if (known == 0) {
                  known = (baseCtx ?? ctx)._enterAt(nx, ny, _key(nx, ny), naval, captures).index + 1;
                  near[nat] = known;
                }
                enter = known - 1;
              } else {
                final chunk = seen!.chunkOf(nx, ny);
                final place = ((nx & 31) << 5) | (ny & 31);
                var known = chunk[place];
                if (known == 0) {
                  known = (baseCtx ?? ctx)._enterAt(nx, ny, _key(nx, ny), naval, captures).index + 1;
                  chunk[place] = known;
                }
                enter = known - 1;
              }
            }
            if (enter != _noIndex && (enter != _goalOnlyIndex || nx == tx && ny == ty)) {
              if (ipy <= 0) {
                _leftWindow = true;
                return null;
              }
              final at = slot - 1;
              cell[at] = (gen << _cellGenShift) | (3 << _cellStepShift) | base;
              open.add(base + (nx - tx).abs() + (ny - ty).abs(), at);
            }
          }
        }
        if (quick) {
          if (found != null || !open.isNotEmpty) {
            if (found == null) _failedTargets.add(shutKey);
            return found;
          }
          final enclosureLimit = (maxNodes >= 6000 || _failedTargets.contains(shutKey))
              ? _enclosureLimit
              : _smallEnclosureLimit;
          var known = ctx.enclosures[shutKey];
          if (known == null || (known.$2 == null && known.$1 < enclosureLimit)) {
            known = ctx.enclosures[shutKey] = (enclosureLimit, _enclosure(ctx, tx, ty, enclosureLimit));
          }
          final shut = known.$2;
          if (shut != null && !shut.touches(sx, sy)) return null;
          quick = false;
          limit = maxNodes;
          continue;
        }
        break;
      }
      if (found != null) return found;
      if (memoize) _failedTargets.add(shutKey);
      return null;
    } finally {
      if (owns) _packedBusy = false;
    }
  }

  /// Largest enclosures looked at; a bigger one counts as open land.
  static const _enclosureLimit = 3000, _smallEnclosureLimit = 128;

  /// Tiles a search explores before it looks at the target's enclosure.
  static const _quickNodes = 128;

  /// The target and every freely enterable tile from which it can be walked
  /// to over freely enterable tiles, or null if that area is larger than
  /// [limit]. A route ends at the target and only passes freely
  /// enterable tiles, so a route exists exactly when the start lies next to
  /// one of these tiles: with a start that does not, every search fails.
  static TileArea? _enclosure(_Context ctx, int tx, int ty, int limit) =>
      TileArea.flood(tx, ty, ctx.isFree, limit);
}

enum _Enter { yes, goalOnly, no }

/// What a reach answer counts: whole actions, plain steps, or half tiles.
enum _Cost { points, steps, halfTiles }

/// A first-in, first-out queue of tiles with their costs.
final class _Fifo {
  final List<int> _x = [], _y = [], _c = [];
  int _head = 0;
  bool get isNotEmpty => _head < _c.length;
  int get x => _x[_head];
  int get y => _y[_head];
  int get cost => _c[_head];
  void pop() => _head++;
  void add(int x, int y, int cost) {
    _x.add(x);
    _y.add(y);
    _c.add(cost);
  }

  void clear() {
    _x.clear();
    _y.clear();
    _c.clear();
    _head = 0;
  }
}

/// The indices of [_Enter.goalOnly] and [_Enter.no] (in the order above).
const _goalOnlyIndex = 1, _noIndex = 2;

/// What a kind of unit finds on each tile, for the tiles around the first one
/// asked in an array (0: not asked yet, else the answer's index + 1), for
/// tiles farther off in chunks of 32 x 32 tiles (same numbers). A search moves
/// from tile to tile, so the chunk of the last answer is kept: most questions
/// need no map look-up at all.
class _EnterCache {
  static const _size = 128;
  final int ox, oy;
  final Uint8List near = Uint8List(_size * _size);
  final Map<int, Uint8List> _chunks = {};
  // The chunks of the 64 x 64 around the origin (tiles -1024 to 1023) by place
  // in an array, the rest in [_chunks].
  final List<Uint8List?> _dense = List.filled(64 * 64, null);
  int _lastChunkKey = -1;
  Uint8List? _lastChunk;

  /// The chunk with the tile ([x], [y]); its place for that tile is
  /// `((x & 31) << 5) | (y & 31)`.
  Uint8List chunkOf(int x, int y) {
    final cx = Position.floorShift(x, 5), cy = Position.floorShift(y, 5);
    final key = (cx + 1048576) * 2097152 + (cy + 1048576);
    if (key == _lastChunkKey) return _lastChunk!;
    final dx = cx + 32, dy = cy + 32;
    final Uint8List chunk;
    if (dx >= 0 && dx < 64 && dy >= 0 && dy < 64) {
      chunk = _dense[dx * 64 + dy] ??= Uint8List(1024);
    } else {
      chunk = _chunks[key] ??= Uint8List(1024);
    }
    _lastChunkKey = key;
    _lastChunk = chunk;
    return chunk;
  }

  _EnterCache(int x, int y)
      : ox = x - _size ~/ 2,
        oy = y - _size ~/ 2;

  int slot(int x, int y) {
    final ix = x - ox, iy = y - oy;
    return ix >= 0 && ix < _size && iy >= 0 && iy < _size ? ix * _size + iy : -1;
  }
}

class _Context {
  final GameState state;
  Unit _unit;
  Unit get unit => _unit;
  set unit(Unit u) {
    _unit = u;
    _air = u.isAir;
    _naval = u.isNaval;
    _captures = u.canCapture;
  }

  // What the searches ask of the unit on every tile, worked out once per unit.
  bool _air = false, _naval = false, _captures = false;

  /// The land that is closed to the owner of the unit (the land of players it is at peace or in a pact with).
  ClosedLand _closed = ClosedLand.none;
  Set<int> hostileUnits = {};

  /// Whose land is whose, when the owner of the unit holds any (else null).
  Territory? _land;

  /// What a step onto ([x], [y]) costs in half tiles.
  int stepCost(int x, int y) => _land?.ownerIdAt(x, y) == _unit.ownerID ? 1 : 2;

  /// What stands on each tile with a building (see [_BuildingTiles]).
  _BuildingTiles buildingTiles = _BuildingTiles.none;

  // What the sets hold depends on the lists of units and buildings, the
  // diplomacy and the map (the same objects as long as nothing changed), and on
  // who asks and on which layer (air or not). Soldiers of one player ask again
  // and again between two commands, so the sets are kept while those match.
  // Two per player and layer: the game itself and the game as the player
  // sees it (fog of war) are asked in turns, and each new state is followed
  // from the one it was made from.
  static final Map<String, List<_Context?>> _cache = {};

  static bool _sameWorld(GameState a, GameState b) =>
      identical(a.units, b.units) &&
      identical(a.buildings, b.buildings) &&
      identical(a.diplomacy, b.diplomacy) &&
      identical(a.map, b.map) &&
      _sameStealth(a, b);

  /// While a stealth unit stands on the map, which units block depends on the detection too, and that changes with the round (an
  /// exposure ends), with the research of the sides (a detection bonus) and with the sides themselves (6.2.2 rule 10): the contexts are
  /// then also keyed on the round, and the identity of the research map. Without a stealth unit (the lists are the same
  /// in both states, so is the answer) nothing more is compared, exactly as before.
  static bool _sameStealth(GameState a, GameState b) =>
      !StealthRules.anyStealth(a.units) ||
      (a.turn == b.turn && identical(a.research, b.research));

  /// How close [was] is to [now] as the state it was made from.
  static int _kinship(GameState was, GameState now) =>
      (ListChanges.between(was.units, now.units) != null ? 4 : 0) +
      (identical(was.buildings, now.buildings) ? 2 : 0) +
      (was.units.length == now.units.length ? 1 : 0);

  /// The context for [unit] in [state]; [covert] is the effective covert flag (`PathFinder._covertOf`): the closed land of a covert move is
  /// another set of tiles, so a covert context is never handed to a query without the flag and the other way round. Eight slots per
  /// owner (6.2.3 rule 1): the layer is 0, 2, 4 or 6, `(isAir ? 2 : 0) + (covert ? 4 : 0)`, and each layer owns the slots `layer` and
  /// `layer + 1`, the pair of contexts it has always had.
  static _Context of(GameState state, Unit unit, {bool covert = false}) {
    // A what-if world does not push the contexts of the real game out of their slots.
    if (PathFinder._transient) return _Context(state, unit, null, covert);
    final slots = _cache[unit.ownerID] ??= List.filled(8, null);
    final layer = (unit.isAir ? 2 : 0) + (covert ? 4 : 0);
    final last = slots[layer], other = slots[layer + 1];
    if (last != null && _sameWorld(last.state, state)) {
      last.unit = unit;
      return last;
    }
    if (other != null && _sameWorld(other.state, state)) {
      slots[layer] = other;
      slots[layer + 1] = last;
      other.unit = unit;
      return other;
    }
    // The context followed: the one asked last, or the other one when that
    // is closer to this state (then the one asked last is kept instead). The
    // one asked last is kept as well when this state was not made from it.
    var hit = last;
    if (last != null) {
      final kin = _kinship(last.state, state);
      if (other != null && _kinship(other.state, state) > kin) {
        hit = other;
        slots[layer + 1] = last;
      } else if (kin < 4) {
        slots[layer + 1] = last;
      }
    }
    final ctx = _Context(state, unit, hit, covert);
    final base = ctx._base = _Context._baseFor(state, hit) ?? _Context._baseFor(state, hit?._base);
    if (base != null) {
      final added = state.buildings.last.position;
      ctx._changedKey = PathFinder._key(added.x, added.y);
    }
    // My own moves change the list of units but not what blocks me: the
    // remembered reach searches stay right as long as everything is the same.
    if (hit != null &&
        (identical(hit.state.buildings, state.buildings) ||
            ctx._buildingsKept && hit._base == null && base == null) &&
        identical(hit.state.diplomacy, state.diplomacy) &&
        identical(hit.state.map, state.map) &&
        identical(hit._closed.territory, ctx._closed.territory) &&
        identical(hit._land, ctx._land) &&
        (identical(hit.hostileUnits, ctx.hostileUnits) ||
            hit.hostileUnits.length == ctx.hostileUnits.length &&
                hit.hostileUnits.containsAll(ctx.hostileUnits))) {
      ctx.reach = hit.reach;
      ctx.enclosures = hit.enclosures;
      ctx.enterCache = hit.enterCache;
    }
    return slots[layer] = ctx;
  }

  /// Reach searches made with this context (only while [PathFinder.memoize]).
  Map<_ReachKey, Map<Position, int>> reach = {};

  /// Enclosures of targets by target and kind of unit, with the size limit
  /// they were looked at with (only while [PathFinder.memoize]); see
  /// [PathFinder._enclosure].
  Map<(int, int), (int, TileArea?)> enclosures = {};

  /// Whether this context answers covert moves (the closed land is the covert variant).
  final bool covert;

  _Context(this.state, Unit unit, [_Context? previous, this.covert = false]) : _unit = unit {
    this.unit = unit;
    _closed = TerritoryRules.closedLand(state, unit.ownerID, covert: covert);
    final land = Territory.of(state);
    _land = land.owners.contains(unit.ownerID) ? land : null;
    // One war check per owner, not per unit and building.
    final war = <String, bool>{};
    // The units of one owner stand together in the list: the last answer first.
    String? lastOwner;
    var lastWar = false;
    bool atWar(String other) {
      if (identical(other, lastOwner)) return lastWar;
      lastOwner = other;
      return lastWar = war[other] ??= DiplomacyRules.atWar(state, unit.ownerID, other);
    }
    // Every passenger once, instead of a look through all cargo per unit.
    Set<String>? aboard;
    // A stealth unit of a player at war with the mover and of its layer that no detector of the mover's side found does not block (6.2.2
    // rule 10): the searches route through its tile as through a free one, `blocked` answers free for it, and `MovementRules.moveUnit` stops
    // the mover before it (the bump) instead of refusing the move, so no refusal reveals the unit. The set is worked out only when such a unit
    // stands on the map; a game without stealth units builds the contexts it builds today.
    var concealed = const <String>{};
    if (StealthRules.anyStealth(state.units)) {
      final air = unit.isAir;
      for (final u in StealthRules.stealthUnits(state.units)) {
        if (u.isAir == air && atWar(u.ownerID)) {
          concealed = StealthRules.concealedFrom(state, Vision.sideOf(state, unit.ownerID));
          break;
        }
      }
    }
    _concealed = concealed;
    final hides = concealed.isNotEmpty;
    // Aircraft only block aircraft, everything else blocks its own layer.
    bool blocks(Unit u) =>
        !u.spec.expendable &&
        atWar(u.ownerID) &&
        !(aboard ??= {for (final ids in state.cargo.values) ...ids}).contains(u.id) &&
        u.isAir == unit.isAir &&
        !(hides && concealed.contains(u.id));
    final kept = _sameBlockers(previous, blocks);
    if (kept != null) {
      hostileUnits = kept;
    } else {
      // As [blocks], written out; units of a heap stand one after another,
      // so their tile is added once.
      final air = unit.isAir;
      final units = state.units;
      var lastKey = -1;
      for (var i = 0; i < units.length; i++) {
        final u = units[i];
        // Whose it is first: most players are at peace, and that answer is kept.
        if (!atWar(u.ownerID) || u.spec.expendable || u.isAir != air) continue;
        if (hides && concealed.contains(u.id)) continue;
        if ((aboard ??= {for (final ids in state.cargo.values) ...ids}).contains(u.id)) continue;
        final p = u.position;
        final k = PathFinder._key(p.x, p.y);
        if (k == lastKey) continue;
        lastKey = k;
        hostileUnits.add(k);
      }
    }
    // The building sets depend on the buildings, the diplomacy and the owner
    // only: a move changes none of them, so they are taken over unchanged.
    if (previous != null &&
        previous.unit.ownerID == unit.ownerID &&
        _sameWars(previous.state.diplomacy, state.diplomacy) &&
        _sameBuildingPlaces(previous.state.buildings, state.buildings)) {
      _buildingsKept = true;
      buildingTiles = previous.buildingTiles;
      return;
    }
    // Where the buildings stand is indexed once ([_BuildingIndex]); only whose
    // they are to this owner is worked out here.
    final index = _BuildingIndex.of(state.buildings);
    final keys = index.keys;
    final marks = Uint8List(keys.length);
    buildingTiles = _BuildingTiles(keys, marks);
    final slot = index.slot, ownerOf = index.ownerOf, flags = index.flags;
    // Per owner: 0 not asked yet, 1 the unit's own, 2 at war, 3 not at war.
    final kinds = Uint8List(index.owners.length);
    for (var i = 0, n = state.buildings.length; i < n; i++) {
      final o = ownerOf[i];
      var kind = kinds[o];
      if (kind == 0) {
        final other = index.owners[o];
        kind = kinds[o] = other == unit.ownerID ? 1 : (atWar(other) ? 2 : 3);
      }
      final at = slot[i], flag = flags[i];
      if (kind == 2) {
        // The last hostile building on a tile is the one asked about.
        marks[at] = (marks[at] & _BuildingTiles.notHostileWall) | _BuildingTiles.hostile | (flag & _BuildingTiles.wall);
      } else if (kind == 3) {
        // At peace, in a pact or allied: its walls and buildings still keep me out.
        marks[at] |= _BuildingTiles.foreign;
      }
      marks[at] |= flag & _BuildingTiles.dam;
    }
  }

  /// Whether the building sets of [previous] hold here as well: the sets only
  /// ask where a building stands, whose it is, whether it is a dam and whether
  /// it is a wall. A building that only changed otherwise (it trained a unit)
  /// keeps them.
  bool _buildingsKept = false;

  static bool _sameBuildingPlaces(List<Building> before, List<Building> now) {
    if (identical(before, now)) return true;
    if (before.length != now.length) return false;
    final hint = ListChanges.between(before, now);
    for (var k = 0, count = hint?.length ?? now.length; k < count; k++) {
      final i = hint == null ? k : hint[k];
      final a = before[i], b = now[i];
      if (sameEntry(a, b)) continue;
      if (a.position.x != b.position.x ||
          a.position.y != b.position.y ||
          a.ownerID != b.ownerID ||
          a.type != b.type ||
          (a is Wall) != (b is Wall)) {
        return false;
      }
    }
    return true;
  }

  /// The units that are concealed from the side of the unit (empty without
  /// stealth units).
  Set<String> _concealed = const {};

  /// The blocking units of [previous] when they are the same here: a command
  /// replaces a few units in the list (the one that moved), and where each
  /// replaced unit blocks neither before nor after, or blocks the same tile,
  /// the set is the same. Null when that does not settle it.
  Set<int>? _sameBlockers(_Context? previous, bool Function(Unit) blocks) {
    // With stealth units on the map the blockers also depend on who is concealed (6.2.2 rule 10): the set holds only while that is
    // the same as for the context before.
    if (previous == null ||
        !(identical(previous._concealed, _concealed) ||
            previous._concealed.length == _concealed.length && previous._concealed.containsAll(_concealed)) ||
        previous.unit.ownerID != unit.ownerID ||
        previous.unit.isAir != unit.isAir ||
        !identical(previous.state.cargo, state.cargo) ||
        !_sameWars(previous.state.diplomacy, state.diplomacy)) {
      return null;
    }
    final before = previous.state.units, now = state.units;
    if (before.length != now.length) return _oneMoreOrLess(previous.hostileUnits, before, now, blocks);
    final hint = ListChanges.between(before, now);
    for (var k = 0, count = hint?.length ?? now.length; k < count; k++) {
      final i = hint == null ? k : hint[k];
      final a = before[i], b = now[i];
      if (sameEntry(a, b)) continue;
      final was = blocks(a), is_ = blocks(b);
      if (was != is_) return null;
      if (was && a.position != b.position) return null;
    }
    return previous.hostileUnits;
  }

  /// Whether every pair of players is at war under [a] exactly when it is
  /// under [b] (all a context asks of the diplomacy).
  static bool _sameWars(Diplomacy a, Diplomacy b) {
    if (identical(a, b)) return true;
    const war = DiplomaticStatus.war;
    final aWar = a.defaultStatus == war;
    if (aWar != (b.defaultStatus == war)) return false;
    final ra = a.relations, rb = b.relations;
    if (identical(ra, rb)) return true;
    for (final e in ra.entries) {
      if ((e.value.status == war) != ((rb[e.key]?.status ?? b.defaultStatus) == war)) return false;
    }
    for (final e in rb.entries) {
      if (!ra.containsKey(e.key) && (e.value.status == war) != aWar) return false;
    }
    return true;
  }

  /// The tiles of the blocking units of [now] when it is [before] with one
  /// unit added at the end or one taken out (every other entry the same
  /// object), worked out from [blockers], the tiles of [before]; null when
  /// [now] differs otherwise.
  static Set<int>? _oneMoreOrLess(
      Set<int> blockers, List<Unit> before, List<Unit> now, bool Function(Unit) blocks) {
    if (now.length == before.length + 1) {
      for (var i = 0; i < before.length; i++) {
        if (!sameEntry(before[i], now[i])) return null;
      }
      final added = now[before.length];
      if (!blocks(added)) return blockers;
      final k = PathFinder._key(added.position.x, added.position.y);
      return blockers.contains(k) ? blockers : ({...blockers}..add(k));
    }
    if (now.length + 1 != before.length) return null;
    var at = 0;
    while (at < now.length && sameEntry(before[at], now[at])) {
      at++;
    }
    for (var i = at; i < now.length; i++) {
      if (!sameEntry(before[i + 1], now[i])) return null;
    }
    final gone = before[at];
    if (!blocks(gone)) return blockers;
    // Another blocker on its tile keeps the tile blocked.
    final x = gone.position.x, y = gone.position.y;
    for (var i = 0; i < now.length; i++) {
      final p = now[i].position;
      if (p.x == x && p.y == y && blocks(now[i])) return blockers;
    }
    return {...blockers}..remove(PathFinder._key(x, y));
  }

  _Enter enter(Position p) => enterAt(p.x, p.y);

  /// A context of the same unit layer on the same units, cargo and diplomacy
  /// whose state differs from this one by one building more, standing on the
  /// one tile the map changed ([_changedKey]): a what-if copy of the game with
  /// one wall more. Everywhere else a unit enters exactly as there, so its
  /// answers are used (and the search does not start from nothing).
  _Context? _base;
  int _changedKey = 0;

  /// [candidate] when [state] is its state with one building added on the one
  /// tile the map changed; null otherwise.
  static _Context? _baseFor(GameState state, _Context? candidate) {
    if (candidate == null) return null;
    final was = candidate.state;
    if (!identical(was.units, state.units) ||
        !identical(was.cargo, state.cargo) ||
        !identical(was.diplomacy, state.diplomacy)) {
      return null;
    }
    final made = TileMap.madeFrom(state.map);
    if (made == null || !identical(made.$1, was.map)) return null;
    final before = was.buildings, now = state.buildings;
    if (now.length != before.length + 1) return null;
    for (var i = 0; i < before.length; i++) {
      if (!sameEntry(before[i], now[i])) return null;
    }
    final added = now.last.position;
    if (added.x != made.$2 || added.y != made.$3) return null;
    // A building that claims land beyond its own tile moves borders: what the candidate knows of closed land is no more.
    if (TerritorySource.of(now.last).radius > 0) return null;
    return candidate;
  }

  /// What [enterAt] answered, per kind of unit (boat or not, captures or not;
  /// the layer is part of the context). Kept as long as the context's sets are.
  List<_EnterCache?> enterCache = List.filled(4, null);

  _Enter enterAt(int x, int y) {
    final k = PathFinder._key(x, y);
    final base = _base;
    if (base != null && k != _changedKey) return base._enterFor(x, y, k, _naval, _captures);
    return _enterFor(x, y, k, _naval, _captures);
  }

  /// Whether `enterAt(x, y) == _Enter.yes`, answered from the array and chunks
  /// of answers without the calls in between (the walks over a target's
  /// surroundings ask it for thousands of tiles).
  bool isFree(int x, int y) {
    final k = PathFinder._key(x, y);
    final base = _base;
    final owner = base != null && k != _changedKey ? base : this;
    final naval = _naval, captures = _captures;
    final cache = owner.enterCache[(naval ? 2 : 0) + (captures ? 1 : 0)] ??= _EnterCache(x, y);
    final at = cache.slot(x, y);
    int known;
    if (at < 0) {
      final chunk = cache.chunkOf(x, y);
      final place = ((x & 31) << 5) | (y & 31);
      known = chunk[place];
      if (known == 0) {
        known = owner._enterAt(x, y, k, naval, captures).index + 1;
        chunk[place] = known;
      }
    } else {
      known = cache.near[at];
      if (known == 0) {
        known = owner._enterAt(x, y, k, naval, captures).index + 1;
        cache.near[at] = known;
      }
    }
    return known == 1; // _Enter.yes
  }

  /// The array of answers for the current kind of unit (made around ([x],
  /// [y]) when there is none yet).
  _EnterCache _enterCacheAt(int x, int y) =>
      enterCache[(_naval ? 2 : 0) + (_captures ? 1 : 0)] ??= _EnterCache(x, y);

  _Enter _enterFor(int x, int y, int k, bool naval, bool captures) {
    final cache = enterCache[(naval ? 2 : 0) + (captures ? 1 : 0)] ??= _EnterCache(x, y);
    final at = cache.slot(x, y);
    if (at < 0) {
      final chunk = cache.chunkOf(x, y);
      final place = ((x & 31) << 5) | (y & 31);
      final seen = chunk[place];
      if (seen != 0) return _Enter.values[seen - 1];
      final enter = _enterAt(x, y, k, naval, captures);
      chunk[place] = enter.index + 1;
      return enter;
    }
    final known = cache.near[at];
    if (known != 0) return _Enter.values[known - 1];
    final enter = _enterAt(x, y, k, naval, captures);
    cache.near[at] = enter.index + 1;
    return enter;
  }

  _Enter _enterAt(int x, int y, int k, bool naval, bool captures) {
    // The land of a player at peace or in a pact is closed to every kind of unit, aircraft and boats too.
    if (_closed.closedAt(x, y)) return _Enter.no;
    // Aircraft fly over terrain, walls and buildings.
    if (_air) return hostileUnits.contains(k) ? _Enter.no : _Enter.yes;
    final marks = buildingTiles.at(k, x, y);
    if (marks & _BuildingTiles.foreign != 0) return _Enter.no;
    final map = state.map;
    final dam = marks & _BuildingTiles.dam != 0;
    // Boats sail on water only, everything else walks on land (a dam lets it
    // cross water); the tile itself is only looked at when the answer needs it.
    if (naval) {
      if (dam || map.getTileAt(x, y).type != TileType.water) return _Enter.no;
    } else if (!map.isWalkableAt(x, y) && !(dam && map.getTileAt(x, y).type == TileType.water)) {
      return _Enter.no;
    }
    if (hostileUnits.contains(k)) return _Enter.no;
    if (marks & _BuildingTiles.hostile == 0) return _Enter.yes;
    if (marks & _BuildingTiles.wall != 0 || !captures) return _Enter.no;
    return _Enter.goalOnly;
  }
}

/// The key of a remembered route (see [PathFinder.path]): the kind of unit,
/// its owner, start and target, the node limit and the buildings' list. A
/// class with its hash worked out once (a record was hashed field by field
/// on every lookup).
final class _RouteKey {
  final int kind, from, to, maxNodes, world;
  final String owner;
  @override
  final int hashCode;

  _RouteKey(this.kind, this.owner, this.from, this.to, this.maxNodes, this.world)
      : hashCode = Object.hash(kind, owner, from, to, maxNodes, world);

  @override
  bool operator ==(Object other) =>
      other is _RouteKey &&
      other.from == from &&
      other.to == to &&
      other.kind == kind &&
      other.maxNodes == maxNodes &&
      other.world == world &&
      other.owner == owner;
}

/// The key of a remembered reach search: start, budget and kind of unit.
final class _ReachKey {
  final int from, budget, stride, kind;
  @override
  final int hashCode;

  _ReachKey(this.from, this.budget, this.stride, this.kind) : hashCode = Object.hash(from, budget, stride, kind);

  @override
  bool operator ==(Object other) =>
      other is _ReachKey && other.from == from && other.budget == budget && other.stride == stride && other.kind == kind;
}

/// The answer of [PathFinder.reachable]: the tiles in the order they were
/// reached, with their costs, and an open-addressing table over them for
/// lookups. Read only.
final class _ReachMap extends MapBase<Position, int> {
  final List<Position> _tiles;
  final Int32List _costs;
  Int32List _slots = _noSlots;

  static final _noSlots = Int32List(0);

  _ReachMap._(this._tiles, this._costs, this._slots);

  /// This answer in half tiles as whole actions of a unit with [stride] that holds [held] half points: a held one pays first.
  _ReachMap points(int stride, int held) {
    final costs = Int32List(_costs.length);
    for (var i = 1; i < costs.length; i++) {
      costs[i] = ((_costs[i] + stride - 1) ~/ stride - held + 1) ~/ 2;
    }
    return _ReachMap._(_tiles, costs, _slots);
  }

  /// The start (cost 0), then the [count] tiles ([xs], [ys], with [cs]) in the
  /// order they were reached; the lists are made at their size once.
  _ReachMap(Position start, int count, Int32List xs, Int32List ys, Int32List cs)
      : _tiles = List<Position>.filled(count + 1, start, growable: true),
        _costs = Int32List(count + 1) {
    for (var i = 0; i < count; i++) {
      _tiles[i + 1] = Position(x: xs[i], y: ys[i]);
    }
    _costs.setRange(1, count + 1, cs);
  }

  // [cap] is a power of two: the mask is the remainder (also for a negative sum).
  static int _slot(int x, int y, int cap) =>
      ((x + PathFinder._shift) * 92821 + (y + PathFinder._shift)) & (cap - 1);

  /// Builds the lookup table (once all tiles are in): each slot holds the
  /// place of a tile plus one, 0 when empty.
  void _index() {
    var cap = 16;
    while (cap < 2 * _tiles.length) {
      cap *= 2;
    }
    final slots = Int32List(cap);
    for (var i = 0; i < _tiles.length; i++) {
      final p = _tiles[i];
      var at = _slot(p.x, p.y, cap);
      while (slots[at] != 0) {
        at = at + 1 == cap ? 0 : at + 1;
      }
      slots[at] = i + 1;
    }
    _slots = slots;
  }

  int _find(Object? key) {
    if (key is! Position) return -1;
    final slots = _slots, cap = slots.length, x = key.x, y = key.y;
    var at = _slot(x, y, cap);
    while (true) {
      final i = slots[at] - 1;
      if (i < 0) return -1;
      final p = _tiles[i];
      if (p.x == x && p.y == y) return i;
      at = at + 1 == cap ? 0 : at + 1;
    }
  }

  @override
  int? operator [](Object? key) {
    final i = _find(key);
    return i < 0 ? null : _costs[i];
  }

  @override
  bool containsKey(Object? key) => _find(key) >= 0;

  @override
  int get length => _tiles.length;

  @override
  bool get isEmpty => false;

  @override
  bool get isNotEmpty => true;

  @override
  Iterable<Position> get keys => _tiles;

  @override
  void forEach(void Function(Position key, int value) action) {
    final tiles = _tiles, costs = _costs;
    for (var i = 0; i < tiles.length; i++) {
      action(tiles[i], costs[i]);
    }
  }

  @override
  void operator []=(Position key, int value) => throw UnsupportedError('read only');

  @override
  int? remove(Object? key) => throw UnsupportedError('read only');

  @override
  void clear() => throw UnsupportedError('read only');
}

/// The tiles with buildings as a unit's searches see them: per tile key a few
/// marks (a building of someone I am not at war with, a dam, a hostile
/// building and whether that is a wall). The table of the keys is the one of
/// [_BuildingIndex], the marks are the context's own; a key of the table
/// without marks counts as a tile without a building.
final class _BuildingTiles {
  static const foreign = 1, dam = 2, hostile = 4, wall = 8;
  static const notHostileWall = 0xff - hostile - wall;

  final List<int> _keys;
  final Uint8List _marks;

  _BuildingTiles(this._keys, this._marks);

  static final none = _BuildingTiles(List<int>.filled(16, -1), Uint8List(16));

  static int _slot(int x, int y, int cap) =>
      ((x + PathFinder._shift) * 92821 + (y + PathFinder._shift)) % cap;

  /// The marks of tile [k] (of ([x], [y])); 0 without a building.
  int at(int k, int x, int y) {
    final keys = _keys, cap = keys.length;
    var i = _slot(x, y, cap);
    while (true) {
      final kk = keys[i];
      if (kk == k) return _marks[i];
      if (kk == -1) return 0;
      i = i + 1 == cap ? 0 : i + 1;
    }
  }
}

/// What the marks of a list of buildings need of each building, whoever asks:
/// its place in the table of tile keys, its owner and whether it is a wall (or
/// falls like one) or a dam. A pure function of the list, kept for the lists
/// asked last: a new list rewrites only the entries whose building stands
/// elsewhere, changed its owner or its type. Keys are only added to the table
/// (so the marks made before stay right); a full table is made anew.
final class _BuildingIndex {
  List<int> keys;
  int _used = 0;
  Int32List slot = Int32List(0), ownerOf = Int32List(0);
  Uint8List flags = Uint8List(0);
  final List<String> owners = [];
  final Map<String, int> _ownerIds = {};

  /// The list the entries describe.
  List<Building> _list = const [];

  _BuildingIndex(int buildings) : keys = List<int>.filled(_capacity(buildings), -1);

  static int _capacity(int tiles) {
    var cap = 16;
    while (cap < 2 * tiles + 2) {
      cap *= 2;
    }
    return cap;
  }

  /// The indexes of the lists asked last, the latest first: with fog of war the
  /// game's list and the list a player sees are asked in turns.
  static final List<_BuildingIndex> _kept = [];
  static const _keptCount = 3;

  static _BuildingIndex of(List<Building> buildings) {
    var found = -1;
    for (var i = 0; i < _kept.length; i++) {
      if (identical(_kept[i]._list, buildings)) {
        found = i;
        break;
      }
    }
    var follow = false;
    if (found < 0) {
      follow = true;
      // The one of the closest length is followed; a list of quite another
      // length (another view of the game) gets an index of its own.
      var closest = 1 << 30;
      for (var i = 0; i < _kept.length; i++) {
        final apart = (_kept[i]._list.length - buildings.length).abs();
        if (apart < closest) {
          closest = apart;
          found = i;
        }
      }
      if (closest > buildings.length >> 4 && _kept.length < _keptCount) found = -1;
    }
    var index = found < 0 ? null : _kept[found];
    if (index == null || follow && !index._follow(buildings)) {
      index = _BuildingIndex(buildings.length).._follow(buildings);
    }
    if (found >= 0) {
      _kept.removeAt(found);
    } else if (_kept.length == _keptCount) {
      _kept.removeLast();
    }
    _kept.insert(0, index);
    return index;
  }

  /// Makes the entries those of [now]; false when the table has no room left
  /// (the index is then of no further use).
  bool _follow(List<Building> now) {
    final before = _list;
    final length = now.length;
    if (length > slot.length) {
      final room = length + (length >> 3) + 16;
      slot = Int32List(room)..setRange(0, slot.length, slot);
      ownerOf = Int32List(room)..setRange(0, ownerOf.length, ownerOf);
      flags = Uint8List(room)..setRange(0, flags.length, flags);
    }
    final kept = before.length;
    // A list noted as a copy of the one described differs only where the note
    // says.
    final changed = kept == length ? ListChanges.between(before, now) : null;
    for (var c = 0, count = changed?.length ?? length; c < count; c++) {
      final i = changed == null ? c : changed[c];
      final b = now[i];
      if (i < kept) {
        final a = before[i];
        if (sameEntry(a, b) ||
            a.position.x == b.position.x &&
                a.position.y == b.position.y &&
                a.ownerID == b.ownerID &&
                a.type == b.type &&
                (a is Wall) == (b is Wall)) {
          continue;
        }
      }
      final x = b.position.x, y = b.position.y;
      final k = PathFinder._key(x, y);
      final cap = keys.length;
      var at = _BuildingTiles._slot(x, y, cap);
      while (keys[at] != k) {
        if (keys[at] == -1) {
          // At most half full, so that a look-up ends after a few steps.
          if (2 * (_used + 1) + 2 > cap) return false;
          keys[at] = k;
          _used++;
          break;
        }
        at = at + 1 == cap ? 0 : at + 1;
      }
      slot[i] = at;
      var owner = _ownerIds[b.ownerID];
      if (owner == null) {
        owner = _ownerIds[b.ownerID] = owners.length;
        owners.add(b.ownerID);
      }
      ownerOf[i] = owner;
      flags[i] = (b is Wall || CombatRules.fallsByDamage(b) ? _BuildingTiles.wall : 0) |
          (b.type == BuildingType.dam ? _BuildingTiles.dam : 0);
    }
    _list = now;
    return true;
  }
}

/// The binary heap of [PriorityQueue] for searches ordered by an int: the
/// same comparisons and swaps (so the same order, ties included), without a
/// record and a comparator call per entry.
class _KeyHeap {
  // The entries are the first [_n] of the lists; the lists only grow (no
  // shrinking on every removal). An entry moving up or down is held aside
  // and written once where it stops: the same places as swapping it along.
  // Int32 (not Int64: the web has no 64-bit lists): the orders are small and
  // the tile keys stay below 2^31 for every tile within 49,000 of the origin.
  Int32List _f = Int32List(1024), _k = Int32List(1024);
  int _n = 0;

  bool get isNotEmpty => _n > 0;

  void add(int f, int k) {
    var i = _n++;
    if (i == _f.length) {
      final nf = Int32List(i * 2)..setRange(0, i, _f);
      final nk = Int32List(i * 2)..setRange(0, i, _k);
      _f = nf;
      _k = nk;
    }
    final fs = _f, ks = _k;
    while (i > 0) {
      final parent = (i - 1) >> 1;
      final pf = fs[parent];
      if (f >= pf) break;
      fs[i] = pf;
      ks[i] = ks[parent];
      i = parent;
    }
    fs[i] = f;
    ks[i] = k;
  }

  /// Removes the entry with the smallest order and returns its key.
  int removeFirst() {
    final fs = _f, ks = _k;
    final top = ks[0];
    final n = --_n;
    if (n > 0) {
      final f = fs[n], k = ks[n];
      var i = 0;
      while (true) {
        final l = 2 * i + 1, r = l + 1;
        var m = i;
        var mf = f;
        if (l < n && fs[l] < mf) {
          m = l;
          mf = fs[l];
        }
        if (r < n && fs[r] < mf) m = r;
        if (m == i) break;
        fs[i] = fs[m];
        ks[i] = ks[m];
        i = m;
      }
      fs[i] = f;
      ks[i] = k;
    }
    return top;
  }
}

/// The binary heap of [_KeyHeap] with one number per entry for searches inside
/// the array around the start: the order in the upper bits (below 2^15) and the
/// tile's place in the array in the lower 16. Compared by the order alone, with
/// the same comparisons and swaps, so ties come out in the same order.
class _PackedHeap {
  static const _orderMask = ~0xffff;

  Int32List _h = Int32List(1024);
  int _n = 0;

  bool get isNotEmpty => _n > 0;

  /// The order of the entry [removeFirst] takes next (not for an empty queue).
  int get minOrder => _h[0] >> 16;

  @pragma('vm:prefer-inline')
  void add(int f, int place) {
    var i = _n++;
    if (i == _h.length) _grow(i);
    final h = _h;
    // An entry stays below a parent whose order is not above its own: the
    // parent (order in the upper bits) is at most the entry's order, with any
    // place, exactly when it is not above [top].
    final top = (f << 16) | 0xffff;
    while (i > 0) {
      final parent = (i - 1) >> 1;
      final p = h[parent];
      if (p <= top) break;
      h[i] = p;
      i = parent;
    }
    h[i] = (f << 16) | place;
  }

  @pragma('vm:never-inline')
  void _grow(int i) {
    final next = Int32List(i * 2)..setRange(0, i, _h);
    _h = next;
  }

  /// Removes the entry with the smallest order and returns its place.
  @pragma('vm:never-inline')
  int removeFirst() {
    final h = _h;
    final top = h[0] & 0xffff;
    final n = --_n;
    if (n > 0) {
      final last = h[n];
      // The order of the entry in the upper bits (a child's order is below it
      // exactly when the child, as a whole, is below this).
      final key = last & _orderMask;
      var i = 0;
      while (true) {
        var c = 2 * i + 1;
        if (c >= n) break;
        var cv = h[c];
        var ck = cv & _orderMask;
        final r = c + 1;
        if (r < n) {
          final rv = h[r];
          final rk = rv & _orderMask;
          // The right one only when it is smaller than the left (not equal).
          if (rk < ck) {
            c = r;
            cv = rv;
            ck = rk;
          }
        }
        // The smaller child moves up only when it is smaller than the entry.
        if (ck >= key) break;
        h[i] = cv;
        i = c;
      }
      h[i] = last;
    }
    return top;
  }
}

/// The binary heap of [PriorityQueue] for entries (cost, x, y) ordered by the
/// cost: the same comparisons and the same places (so the same order, ties
/// included), without a record, a comparator call and a type check per entry.
/// The costs must not be NaN, and no cost is -0.0 where another is 0.0.
class CostHeap {
  // The entries are the first [_n] of the lists, which only grow.
  Float64List _c = Float64List(256);
  Int32List _x = Int32List(256), _y = Int32List(256);
  int _n = 0;

  bool get isNotEmpty => _n > 0;

  void add(double cost, int x, int y) {
    var i = _n++;
    if (i == _c.length) {
      final nc = Float64List(i * 2)..setRange(0, i, _c);
      final nx = Int32List(i * 2)..setRange(0, i, _x);
      final ny = Int32List(i * 2)..setRange(0, i, _y);
      _c = nc;
      _x = nx;
      _y = ny;
    }
    final cs = _c, xs = _x, ys = _y;
    while (i > 0) {
      final parent = (i - 1) >> 1;
      final pc = cs[parent];
      if (!(cost < pc)) break;
      cs[i] = pc;
      xs[i] = xs[parent];
      ys[i] = ys[parent];
      i = parent;
    }
    cs[i] = cost;
    xs[i] = x;
    ys[i] = y;
  }

  /// The cost of the entry [removeFirst] returned last, and its place.
  double lastCost = 0;
  int lastX = 0, lastY = 0;

  /// Removes the entry with the smallest cost; it is in [lastCost], [lastX] and [lastY].
  void removeFirst() {
    final cs = _c, xs = _x, ys = _y;
    lastCost = cs[0];
    lastX = xs[0];
    lastY = ys[0];
    final n = --_n;
    if (n > 0) {
      final c = cs[n], x = xs[n], y = ys[n];
      var i = 0;
      while (true) {
        final l = 2 * i + 1, r = l + 1;
        var m = i;
        var mc = c;
        if (l < n && cs[l] < mc) {
          m = l;
          mc = cs[l];
        }
        if (r < n && cs[r] < mc) m = r;
        if (m == i) break;
        cs[i] = cs[m];
        xs[i] = xs[m];
        ys[i] = ys[m];
        i = m;
      }
      cs[i] = c;
      xs[i] = x;
      ys[i] = y;
    }
  }
}

/// Minimal binary-heap priority queue (dart:collection has none).
class PriorityQueue<E> {
  final int Function(E a, E b) _cmp;
  final List<E> _h = [];
  PriorityQueue(this._cmp);

  bool get isNotEmpty => _h.isNotEmpty;

  void add(E e) {
    _h.add(e);
    var i = _h.length - 1;
    while (i > 0) {
      final parent = (i - 1) ~/ 2;
      if (_cmp(_h[i], _h[parent]) >= 0) break;
      final t = _h[i];
      _h[i] = _h[parent];
      _h[parent] = t;
      i = parent;
    }
  }

  E removeFirst() {
    final top = _h.first;
    final last = _h.removeLast();
    if (_h.isNotEmpty) {
      _h[0] = last;
      var i = 0;
      while (true) {
        final l = 2 * i + 1, r = 2 * i + 2;
        var m = i;
        if (l < _h.length && _cmp(_h[l], _h[m]) < 0) m = l;
        if (r < _h.length && _cmp(_h[r], _h[m]) < 0) m = r;
        if (m == i) break;
        final t = _h[i];
        _h[i] = _h[m];
        _h[m] = t;
        i = m;
      }
    }
    return top;
  }
}
