import 'dart:collection';

import '../models/buildings/building.dart';
import '../models/buildings/wall.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/map/tile.dart';
import '../models/units/unit.dart';

/// Where a unit can walk. A unit moves one tile at a time (up, down, left or
/// right) and every step costs one action point.
///
/// A tile can be entered if it is walkable terrain and holds no hostile unit
/// and no hostile wall. A hostile non-wall building can only be entered as the
/// last step by a fighter (that takes the building over), so it is never
/// walked through. Own units and buildings do not block. Because walls and
/// water block, a closed wall line really keeps enemy walkers out.
class PathFinder {
  PathFinder._();

  static const _dirs = [(1, 0), (-1, 0), (0, 1), (0, -1)];

  /// Action-point cost to reach every tile within [budget] steps of [unit].
  static Map<Position, int> reachable(GameState state, Unit unit, int budget) {
    final ctx = _Context(state, unit);
    final cost = <Position, int>{unit.position: 0};
    final queue = Queue<Position>()..add(unit.position);
    while (queue.isNotEmpty) {
      final p = queue.removeFirst();
      final c = cost[p]!;
      if (c >= budget) continue;
      for (final d in _dirs) {
        final n = Position(x: p.x + d.$1, y: p.y + d.$2);
        if (cost.containsKey(n)) continue;
        final enter = ctx.enter(n);
        if (enter == _Enter.no) continue;
        cost[n] = c + 1;
        if (enter == _Enter.yes) queue.add(n); // goal-only tiles are not walked through
      }
    }
    return cost;
  }

  /// The cost of the cheapest route to [target], or null if there is none
  /// within [maxNodes] explored tiles.
  static List<Position>? path(GameState state, Unit unit, Position target,
      {int maxNodes = 4000}) {
    if (unit.position == target) return const [];
    final ctx = _Context(state, unit);
    if (ctx.enter(target) == _Enter.no) return null;

    int h(Position p) => p.manhattanDistance(target);
    final open = PriorityQueue<(int, Position)>((a, b) => a.$1.compareTo(b.$1));
    final g = <Position, int>{unit.position: 0};
    final from = <Position, Position>{};
    open.add((h(unit.position), unit.position));
    var explored = 0;
    while (open.isNotEmpty && explored < maxNodes) {
      final p = open.removeFirst().$2;
      if (p == target) {
        final route = <Position>[];
        var cur = target;
        while (cur != unit.position) {
          route.add(cur);
          cur = from[cur]!;
        }
        return route.reversed.toList();
      }
      explored++;
      for (final d in _dirs) {
        final n = Position(x: p.x + d.$1, y: p.y + d.$2);
        final enter = ctx.enter(n);
        if (enter == _Enter.no) continue;
        if (enter == _Enter.goalOnly && n != target) continue;
        final cost = g[p]! + 1;
        if (cost < (g[n] ?? 1 << 30)) {
          g[n] = cost;
          from[n] = p;
          open.add((cost + h(n), n));
        }
      }
    }
    return null;
  }
}

enum _Enter { yes, goalOnly, no }

class _Context {
  final GameState state;
  final Unit unit;
  final Set<Position> hostileUnits = {};
  final Map<Position, Building> hostileBuildings = {};
  final Set<Position> dams = {};

  _Context(this.state, this.unit) {
    for (final u in state.units) {
      // Aircraft only block aircraft, everything else blocks its own layer.
      if (u.ownerID != unit.ownerID && !state.isEmbarked(u.id) && u.isAir == unit.isAir) {
        hostileUnits.add(u.position);
      }
    }
    for (final b in state.buildings) {
      if (b.ownerID != unit.ownerID) hostileBuildings[b.position] = b;
      if (b.type == BuildingType.dam) dams.add(b.position);
    }
  }

  _Enter enter(Position p) {
    // Aircraft fly over terrain, walls and buildings.
    if (unit.isAir) return hostileUnits.contains(p) ? _Enter.no : _Enter.yes;
    final tile = state.map.getTile(p);
    // Boats sail on water only, everything else walks on land.
    if (unit.isNaval) {
      if (tile.type != TileType.water || dams.contains(p)) return _Enter.no;
    } else if (!(tile.isWalkable || (tile.type == TileType.water && dams.contains(p)))) {
      return _Enter.no;
    }
    if (hostileUnits.contains(p)) return _Enter.no;
    final b = hostileBuildings[p];
    if (b == null) return _Enter.yes;
    if (b is Wall || !unit.canCapture) return _Enter.no;
    return _Enter.goalOnly;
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
