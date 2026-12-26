part of 'path_finder.dart';

/// The searches of a unit that swims ([SwimRules.canSwim]), kept apart from
/// those of everyone else: plain Dijkstra / A* over the same [_Context].
/// Land is walked as ever; a step into water uses up the turn.
class _SwimSearch {
  final GameState state;
  final _Context ctx;
  _SwimSearch(this.state, Unit unit) : ctx = _Context.of(state, unit);

  bool _water(int x, int y, int k) {
    if (ctx._closed.closedAt(x, y) || ctx.hostileUnits.contains(k)) return false;
    final marks = ctx.buildingTiles.at(k, x, y);
    if (marks & (_BuildingTiles.foreign | _BuildingTiles.hostile | _BuildingTiles.dam) != 0) return false;
    return state.map.getTileAt(x, y).type == TileType.water;
  }

  static Position _position(int key) =>
      Position(x: (key >> PathFinder._bits) - PathFinder._shift, y: (key & PathFinder._mask) - PathFinder._shift);

  /// The tiles within [budget] with their costs ([steps]: every step costs 1,
  /// else half tiles); a tile swum to costs the whole budget. [from] is filled
  /// with the tile each one was reached from.
  Map<Position, int> reach(Position start, int budget, {bool steps = false, Map<int, int>? from}) {
    final startKey = PathFinder._key(start.x, start.y);
    final best = <int, int>{startKey: 0};
    final ends = <int>{};
    final open = _KeyHeap()..add(0, startKey);
    final out = <Position, int>{};
    while (open.isNotEmpty) {
      final key = open.removeFirst();
      final at = _position(key);
      if (out.containsKey(at)) continue;
      final here = best[key]!;
      out[at] = here;
      if (ends.contains(key)) continue;
      for (final (dx, dy) in PathFinder._dirs) {
        final x = at.x + dx, y = at.y + dy, next = PathFinder._key(x, y);
        final enter = ctx.enterAt(x, y);
        final step = steps ? 1 : ctx.stepCost(x, y);
        if (here + step > budget) continue;
        final swim = enter == _Enter.no;
        if (swim && !_water(x, y, next)) continue;
        final g = swim ? budget : here + step;
        final known = best[next];
        if (known != null && known <= g) continue;
        best[next] = g;
        from?[next] = key;
        if (swim || enter == _Enter.goalOnly) ends.add(next);
        open.add(g, next);
      }
    }
    return out;
  }

  /// The route to [target], a tile of [reach] with the same [budget].
  List<Position> route(Position start, int budget, Position target) {
    final from = <int, int>{};
    reach(start, budget, from: from);
    final route = <Position>[];
    final startKey = PathFinder._key(start.x, start.y);
    for (var at = PathFinder._key(target.x, target.y); at != startKey; at = from[at]!) {
      route.add(_position(at));
    }
    return route.reversed.toList();
  }

  /// The quickest way of several turns: a water tile weighs a whole turn
  /// ([turn] half tiles). A hostile city centre is reached from next to it.
  List<Position>? path(Position start, Position target, {required int turn, required bool city, required int maxNodes}) {
    if (start == target) return const [];
    final startKey = PathFinder._key(start.x, start.y), targetKey = PathFinder._key(target.x, target.y);
    final enterable = ctx.enterAt(target.x, target.y) != _Enter.no || _water(target.x, target.y, targetKey);
    if (!enterable && !city) return null;
    final best = <int, int>{startKey: 0};
    final from = <int, int>{};
    final done = <int>{};
    final open = _KeyHeap()..add(start.manhattanDistance(target), startKey);
    while (open.isNotEmpty && done.length < maxNodes) {
      final key = open.removeFirst();
      if (!done.add(key)) continue;
      final at = _position(key);
      // (the city is attacked from the shore, not from the water)
      if (key == targetKey || !enterable && at.manhattanDistance(target) == 1 && ctx.enterAt(at.x, at.y) != _Enter.no) {
        final route = <Position>[];
        for (var k = key; k != startKey; k = from[k]!) {
          route.add(_position(k));
        }
        return [...route.reversed, if (key != targetKey) target];
      }
      for (final (dx, dy) in PathFinder._dirs) {
        final x = at.x + dx, y = at.y + dy, next = PathFinder._key(x, y);
        final enter = ctx.enterAt(x, y);
        final swim = enter == _Enter.no;
        if (swim && !_water(x, y, next)) continue;
        if (enter == _Enter.goalOnly && next != targetKey) continue;
        final g = best[key]! + (swim ? turn : ctx.stepCost(x, y));
        final known = best[next];
        if (known != null && known <= g) continue;
        best[next] = g;
        from[next] = key;
        open.add(g + Position(x: x, y: y).manhattanDistance(target), next);
      }
    }
    return null;
  }
}
