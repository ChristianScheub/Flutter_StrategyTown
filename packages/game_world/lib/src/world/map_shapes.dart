import 'dart:math' as math;

import 'drawn_map.dart';

/// The shapes a map can be made from.
enum MapShape { island, lakes, twoValleys, plains }

/// What a shaped map was made from, so that it can be made again with something changed. The sliders run from 0 to 100.
final class MapRecipe {
  const MapRecipe({
    required this.shape,
    required this.seed,
    this.size = 48,
    this.water = 40,
    this.forest = 40,
    this.mountains = 30,
  });

  final MapShape shape;
  final int size, water, forest, mountains, seed;

  MapRecipe copyWith({MapShape? shape, int? seed, int? size, int? water, int? forest, int? mountains}) => MapRecipe(
        shape: shape ?? this.shape,
        seed: seed ?? this.seed,
        size: size ?? this.size,
        water: water ?? this.water,
        forest: forest ?? this.forest,
        mountains: mountains ?? this.mountains,
      );

  Map<String, Object?> toJson() =>
      {'shape': shape.name, 'seed': seed, 'size': size, 'water': water, 'forest': forest, 'mountains': mountains};

  /// The recipe [toJson] wrote, or null for anything else (a map without one is still a map).
  static MapRecipe? fromJson(Object? json) {
    if (json is! Map) return null;
    final shape = MapShape.values.where((s) => s.name == json['shape']).firstOrNull;
    final seed = json['seed'], size = json['size'], water = json['water'], forest = json['forest'], mountains = json['mountains'];
    if (shape == null || seed is! int || size is! int || water is! int || forest is! int || mountains is! int) return null;
    if (size < DrawnMap.minSide || size > DrawnMap.maxSide) return null;
    return MapRecipe(shape: shape, seed: seed, size: size, water: water.clamp(0, 100), forest: forest.clamp(0, 100), mountains: mountains.clamp(0, 100));
  }
}

/// Makes maps of a [MapRecipe] with start places a game can be played on: every start on free grass with free grass round
/// it, at least [minStartDistance] tiles apart (counted along the grid), all joined by land, and wood, stone and wheat
/// within [resourceReach] tiles of each and iron within [ironReach].
abstract final class MapShapes {
  static const int minStartDistance = 10, resourceReach = 10, ironReach = 15;

  /// The map of [recipe] with [places] start places (2 to [DrawnMap.maxStarts]). A map too small for them has fewer (never
  /// for the sizes of 48 and more).
  static DrawnMap generate(MapRecipe recipe, {int places = 2, String name = 'My map'}) {
    final g = _terrain(recipe);
    final starts = _ringStarts(g, recipe, places.clamp(2, DrawnMap.maxStarts));
    _join(g, starts);
    for (final s in starts) {
      _resources(g, s, starts);
    }
    return g.toMap(name, starts);
  }

  /// [map] with one more start place, on the free grass of the first start's land farthest from the others; null when the
  /// map has [DrawnMap.maxStarts] or no place is left [minStartDistance] tiles from them.
  static DrawnMap? addStart(DrawnMap map) {
    if (map.starts.length >= DrawnMap.maxStarts) return null;
    final g = _Grid.of(map);
    final starts = [for (final (x, y) in map.starts) (x - map.frame.originX, y - map.frame.originY)];
    final land = starts.isEmpty ? g.largestLand() : g.landFrom(starts.first);
    (int, int)? best;
    var far = minStartDistance - 1;
    for (final at in land) {
      final (x, y) = at;
      if (g.at(x, y) != '.' || x < 2 || y < 2 || x >= g.w - 2 || y >= g.h - 2) continue;
      final d = starts.fold<int>(1 << 20, (m, s) => math.min(m, (s.$1 - x).abs() + (s.$2 - y).abs()));
      if (d > far) {
        far = d;
        best = at;
      }
    }
    if (best == null) return null;
    final next = [...starts, best];
    g.clearRound(best);
    _resources(g, best, next);
    return g.toMap(map.name, next);
  }

  // ---- the ground --------------------------------------------------------------------------------

  static _Grid _terrain(MapRecipe r) {
    final n = r.size;
    final g = _Grid(n, n);
    final rnd = _Lcg(r.seed);
    final salt = rnd.next(1 << 20);

    // Water: the lowest share of a height field.
    final (leastWater, mostWater, border) = switch (r.shape) {
      MapShape.island => (25, 55, 2),
      MapShape.lakes => (8, 34, 2),
      MapShape.twoValleys => (4, 20, 2),
      MapShape.plains => (0, 15, 0),
    };
    final share = leastWater + (mostWater - leastWater) * r.water / 100;
    final height = <double>[
      for (var y = 0; y < n; y++)
        for (var x = 0; x < n; x++)
          _noise(x / 9, y / 9, salt) +
              0.4 * _noise(x / 4, y / 4, salt + 1) -
              (r.shape == MapShape.island ? 1.6 * _fromMiddle(x, y, n) * _fromMiddle(x, y, n) : 0),
    ];
    final level = _quantile(height, share / 100);
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        if (height[y * n + x] < level || x < border || y < border || x >= n - border || y >= n - border) g.put(x, y, '~');
      }
    }

    // Mountains and forests: the highest shares of fields of their own, on land.
    _cover(g, '^', r.mountains * 16 / 10000, (x, y) => _noise(x / 6, y / 6, salt + 2));
    _cover(g, 'f', (5 + r.forest * 30 / 100) / 100, (x, y) => _noise(x / 5, y / 5, salt + 3));

    // The two valleys: a range across the middle with two ways through.
    if (r.shape == MapShape.twoValleys) {
      final shift = rnd.next(n ~/ 10 + 1);
      for (var x = 2; x < n - 2; x++) {
        final y = n ~/ 2 + (_noise(x / 8, 0.5, salt + 4) * 5).round();
        final pass = (x - n ~/ 4 - shift).abs() < 3 || (x - 3 * n ~/ 4 + shift).abs() < 3;
        for (var d = -1; d <= 1; d++) {
          g.put(x, y + d, pass ? '.' : '^');
        }
      }
    }

    // Scattered finds: iron in the mountains and here and there, stone and wheat on the grass, fish in open water.
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        final c = g.at(x, y), roll = rnd.next(1000);
        if (c == '^' && roll < 90) g.put(x, y, 'I');
        if (c == '.' && roll < 3) g.put(x, y, 'I');
        if (c == '.' && roll >= 3 && roll < 15) g.put(x, y, 's');
        if (c == '.' && roll >= 15 && roll < 32) g.put(x, y, 'w');
        if (c == '~' && roll < 50 && g.openWater(x, y)) g.put(x, y, 'h');
      }
    }
    return g;
  }

  /// 0 in the middle of a square of side [n], 1 at the middle of an edge.
  static double _fromMiddle(int x, int y, int n) {
    final dx = (x - (n - 1) / 2) / (n / 2), dy = (y - (n - 1) / 2) / (n / 2);
    return math.sqrt(dx * dx + dy * dy);
  }

  static double _quantile(List<double> values, double share) {
    if (share <= 0) return -double.maxFinite;
    final sorted = [...values]..sort();
    return sorted[(share * (sorted.length - 1)).floor()];
  }

  static void _cover(_Grid g, String tile, double share, double Function(int x, int y) field) {
    if (share <= 0) return;
    final land = <(double, int, int)>[
      for (var y = 0; y < g.h; y++)
        for (var x = 0; x < g.w; x++)
          if (g.at(x, y) == '.') (field(x, y), x, y)
    ]..sort((a, b) => a.$1 != b.$1 ? b.$1.compareTo(a.$1) : (a.$3 * g.w + a.$2).compareTo(b.$3 * g.w + b.$2));
    for (final (_, x, y) in land.take((land.length * share).round())) {
      g.put(x, y, tile);
    }
  }

  // ---- the starts --------------------------------------------------------------------------------

  /// Places on a ring round the middle, evenly, as far as they keep their distance; their ground is cleared.
  static List<(int, int)> _ringStarts(_Grid g, MapRecipe r, int places) {
    final n = g.w, middle = (n - 1) / 2, radius = 0.36 * n;
    final turn = _Lcg(r.seed + 7919).next(3600) / 3600 * 2 * math.pi;
    final starts = <(int, int)>[];
    for (var i = 0; i < places; i++) {
      final angle = turn + 2 * math.pi * i / places;
      final x = (middle + radius * math.cos(angle)).round().clamp(2, n - 3);
      final y = (middle + radius * math.sin(angle)).round().clamp(2, n - 3);
      if (starts.every((s) => (s.$1 - x).abs() + (s.$2 - y).abs() >= minStartDistance)) starts.add((x, y));
    }
    for (final s in starts) {
      g.clearRound(s);
    }
    return starts;
  }

  /// Carves a way of grass to the first start for every start the land does not join to it.
  static void _join(_Grid g, List<(int, int)> starts) {
    for (final s in starts.skip(1)) {
      if (g.landFrom(starts.first).contains(s)) continue;
      var (x, y) = s;
      final (tx, ty) = starts.first;
      while (x != tx || y != ty) {
        // Along the longer side first, so that the way runs roughly straight.
        if ((tx - x).abs() >= (ty - y).abs()) {
          x += (tx - x).sign;
        } else {
          y += (ty - y).sign;
        }
        if (!g.walkable(x, y)) g.put(x, y, '.');
      }
    }
  }

  /// Makes sure wood, stone, wheat and iron lie within reach of [start]; never on or beside a start.
  static void _resources(_Grid g, (int, int) start, List<(int, int)> starts) {
    for (final (tile, reach) in const [('f', resourceReach), ('s', resourceReach), ('w', resourceReach), ('I', ironReach)]) {
      if (g.has(tile, start, reach)) continue;
      var left = 2;
      for (var d = 3; d <= reach && left > 0; d++) {
        for (var dx = -d; dx <= d && left > 0; dx++) {
          for (final dy in {d - dx.abs(), dx.abs() - d}) {
            if (left == 0) break;
            final x = start.$1 + dx, y = start.$2 + dy;
            if (x < 1 || y < 1 || x >= g.w - 1 || y >= g.h - 1 || g.at(x, y) != '.') continue;
            if (starts.any((s) => (s.$1 - x).abs() <= 1 && (s.$2 - y).abs() <= 1)) continue;
            g.put(x, y, tile);
            left--;
          }
        }
      }
      // A start hemmed in by water and mountains: the first ground that is no start takes it.
      if (left == 2) {
        for (var d = 2; d <= reach && left > 0; d++) {
          final x = start.$1 + (start.$1 < g.w ~/ 2 ? d : -d), y = start.$2;
          if (starts.any((s) => (s.$1 - x).abs() <= 1 && (s.$2 - y).abs() <= 1)) continue;
          g.put(x, y, tile);
          left = 0;
        }
      }
    }
  }

  // ---- noise -------------------------------------------------------------------------------------

  static double _lattice(int x, int y, int salt) {
    var h = (x * 374761 + y * 668265 + salt * 2147 + 1013) % 2147483629;
    h = (h * 48271 + 11) % 2147483629;
    h = h ^ (h >> 15);
    h = (h * 16807 + 7) % 2147483629;
    return (h % 100000) / 100000;
  }

  /// Smooth noise from -0.5 to 0.5, one cell per unit.
  static double _noise(double x, double y, int salt) {
    final x0 = x.floor(), y0 = y.floor();
    double fade(double t) => t * t * (3 - 2 * t);
    final u = fade(x - x0), v = fade(y - y0);
    final a = _lattice(x0, y0, salt), b = _lattice(x0 + 1, y0, salt);
    final c = _lattice(x0, y0 + 1, salt), d = _lattice(x0 + 1, y0 + 1, salt);
    final top = a + (b - a) * u, bottom = c + (d - c) * u;
    return top + (bottom - top) * v - 0.5;
  }
}

/// A small random stream with exact arithmetic on the web too.
final class _Lcg {
  _Lcg(int seed) : _state = seed % 2147483646 + 1;

  int _state;

  /// The next number from 0 up to, not including, [below].
  int next(int below) {
    _state = _state * 48271 % 2147483647;
    return _state % below;
  }
}

/// The tiles of a map while it is made, by column and row from the top left.
final class _Grid {
  _Grid(this.w, this.h) : _tiles = List.filled(w * h, '.');

  _Grid.of(DrawnMap map)
      : w = map.width,
        h = map.height,
        _tiles = [for (final row in map.rows) ...row.split('')];

  final int w, h;
  final List<String> _tiles;

  String at(int x, int y) => _tiles[y * w + x];

  void put(int x, int y, String tile) {
    if (x >= 0 && y >= 0 && x < w && y < h) _tiles[y * w + x] = tile;
  }

  /// Land units walk on: not water, and a mountain only with iron.
  bool walkable(int x, int y) {
    final c = at(x, y);
    return c != '~' && c != 'h' && c != '^';
  }

  bool openWater(int x, int y) {
    var water = 0;
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        final nx = x + dx, ny = y + dy;
        if ((dx != 0 || dy != 0) && (nx < 0 || ny < 0 || nx >= w || ny >= h || at(nx, ny) == '~' || at(nx, ny) == 'h')) water++;
      }
    }
    return water >= 5;
  }

  void clearRound((int, int) s) {
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        put(s.$1 + dx, s.$2 + dy, '.');
      }
    }
  }

  bool has(String tile, (int, int) from, int reach) {
    for (var y = math.max(0, from.$2 - reach); y <= math.min(h - 1, from.$2 + reach); y++) {
      for (var x = math.max(0, from.$1 - reach); x <= math.min(w - 1, from.$1 + reach); x++) {
        if ((x - from.$1).abs() + (y - from.$2).abs() <= reach && at(x, y) == tile) return true;
      }
    }
    return false;
  }

  /// The tiles reached on foot from [from] (four directions).
  Set<(int, int)> landFrom((int, int) from) {
    final seen = <(int, int)>{from}, todo = [from];
    while (todo.isNotEmpty) {
      final (x, y) = todo.removeLast();
      for (final (nx, ny) in [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]) {
        if (nx >= 0 && ny >= 0 && nx < w && ny < h && walkable(nx, ny) && seen.add((nx, ny))) todo.add((nx, ny));
      }
    }
    return seen;
  }

  Set<(int, int)> largestLand() {
    var best = <(int, int)>{};
    final seen = <(int, int)>{};
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (!walkable(x, y) || seen.contains((x, y))) continue;
        final land = landFrom((x, y));
        seen.addAll(land);
        if (land.length > best.length) best = land;
      }
    }
    return best;
  }

  DrawnMap toMap(String name, List<(int, int)> starts) => DrawnMap(
        name: name,
        rows: [for (var y = 0; y < h; y++) _tiles.sublist(y * w, (y + 1) * w).join()],
        starts: [for (final (x, y) in starts) (x - w ~/ 2, y - h ~/ 2)],
      );
}
