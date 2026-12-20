import 'package:game_core/game_core.dart';

import 'terrain_noise.dart';

/// The height of the ground, shared by every layer so plants and buildings stand
/// on the terrain that is drawn. World units: one tile is one unit; tile (x, y)
/// has its centre at world x = x, z = y; y is up. Water level is 0.
///
/// The relief is a pure function of the map seed and the position (same answer
/// every time): tile heights (water below 0, grass and forest just above, mountains
/// high with a random bonus per tile), smoothed by a 3x3 kernel twice, blended
/// between tile centres with a smoothstep, plus fractal noise and ridges on
/// mountains. Smoothed tile heights are cached per tile (bounded).
class TerrainHeight {
  TerrainHeight._();

  static const double waterLevel = 0.0;

  static const double _waterH = -0.6;
  static const double _mountainH = 2.3;
  static const double _forestH = 0.42;
  static const double _grassH = 0.36;
  static const int _maxCache = 60000;
  static const int _span = 1 << 21;
  static const int _origin = 1 << 20;

  // Caches belong to one map identity (seed and scenario); another map clears them.
  static int? _cacheSeed;
  static String? _cacheScenario;
  static final Map<int, double> _raw = {};
  static final Map<int, double> _smooth = {};

  /// Empties the caches (tests, or after tiles of the map changed).
  static void clearCache() {
    _raw.clear();
    _smooth.clear();
    _cacheSeed = null;
    _cacheScenario = null;
  }

  static int _key(int x, int y) => (x + _origin) * _span + (y + _origin);

  static void _bind(TileMap map) {
    if (_cacheSeed != map.seed || _cacheScenario != map.scenario) {
      _raw.clear();
      _smooth.clear();
      _cacheSeed = map.seed;
      _cacheScenario = map.scenario;
    }
    if (_raw.length > _maxCache) _raw.clear();
    if (_smooth.length > _maxCache) _smooth.clear();
  }

  static double _rawAt(TileMap map, int x, int y) {
    final k = _key(x, y);
    final cached = _raw[k];
    if (cached != null) return cached;
    final t = map.getTileAt(x, y).type;
    double h;
    switch (t) {
      case TileType.water:
        h = _waterH;
      case TileType.mountain:
        h = _mountainH + TerrainNoise.hash(x, y, TerrainNoise.foldSeed(map.seed) + 3) * 1.7;
      case TileType.forest:
        h = _forestH;
      case TileType.grass:
        h = _grassH;
    }
    _raw[k] = h;
    return h;
  }

  // 3x3 kernel with weights 4 (centre), 2 (edges), 1 (corners), divided by 16.
  static double _blurRaw(TileMap map, int x, int y) {
    var o = 0.0;
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        final w = (dx == 0 && dy == 0) ? 4 : ((dx == 0 || dy == 0) ? 2 : 1);
        o += w * _rawAt(map, x + dx, y + dy);
      }
    }
    return o / 16;
  }

  static double _smoothAt(TileMap map, int x, int y) {
    final k = _key(x, y);
    final cached = _smooth[k];
    if (cached != null) return cached;
    // blur3(blur3(raw) * 0.5 + raw * 0.5)
    var o = 0.0;
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        final w = (dx == 0 && dy == 0) ? 4 : ((dx == 0 || dy == 0) ? 2 : 1);
        final tx = x + dx;
        final ty = y + dy;
        o += w * (_blurRaw(map, tx, ty) * 0.5 + _rawAt(map, tx, ty) * 0.5);
      }
    }
    final h = o / 16;
    _smooth[k] = h;
    return h;
  }

  /// Height of the ground at a point, in world units. [x] and [z] are world
  /// coordinates (a tile centre is a whole number).
  static double at(TileMap map, double x, double z) {
    _bind(map);
    final x0 = x.floor();
    final z0 = z.floor();
    final u = TerrainNoise.smoothstep(x - x0);
    final v = TerrainNoise.smoothstep(z - z0);
    final a = _smoothAt(map, x0, z0);
    final b = _smoothAt(map, x0 + 1, z0);
    final c = _smoothAt(map, x0, z0 + 1);
    final d = _smoothAt(map, x0 + 1, z0 + 1);
    var h = a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v;

    final s = TerrainNoise.foldSeed(map.seed);
    final mount = (h - 0.5 > 0 ? h - 0.5 : 0.0) / 3.0;
    h += (TerrainNoise.fbm(x, z, s + 1, 0.9) - 0.5) * 2 * (0.06 + mount * 1.1);
    h += (TerrainNoise.fbm(x, z, s + 9, 0.22, 3) - 0.5) * 0.5;
    if (mount > 0.2) {
      h += (1 - (TerrainNoise.fbm(x, z, s + 5, 0.5) * 2 - 1).abs()) * mount * 1.1;
    }
    return h;
  }

  /// Whether the ground at a point is under water.
  static bool isWater(TileMap map, double x, double z) => at(map, x, z) < waterLevel;
}
