import 'dart:math' as math;

/// Seeded value noise on an integer lattice. Pure: the same seed and position
/// always give the same value. Integer maths stays below 2^53 so it also gives
/// the same result in a web build.
class TerrainNoise {
  TerrainNoise._();

  static int _mul(int a, int b) => (((a & 0xffff) * b) + ((((a >> 16) * b) & 0xffff) << 16)) & 0xffffffff;

  /// A hash of the lattice point ([ix], [iz]) and [seed], in [0, 1).
  static double hash(int ix, int iz, int seed) {
    var h = ((ix * 374761393) ^ (iz * 668265263) ^ (seed * 1274126177)) & 0xffffffff;
    h = _mul(h ^ (h >> 15), 0x2c1b3c6d);
    h = _mul(h ^ (h >> 12), 0x297a2d39);
    h = (h ^ (h >> 15)) & 0xffffffff;
    return h / 4294967296.0;
  }

  /// Smooth value noise in [0, 1); [scale] is lattice cells per world unit.
  static double value(double x, double z, int seed, double scale) {
    final sx = x * scale;
    final sz = z * scale;
    final xi = sx.floor();
    final zi = sz.floor();
    final xf = sx - xi;
    final zf = sz - zi;
    final u = xf * xf * (3 - 2 * xf);
    final v = zf * zf * (3 - 2 * zf);
    final a = hash(xi, zi, seed);
    final b = hash(xi + 1, zi, seed);
    final c = hash(xi, zi + 1, seed);
    final d = hash(xi + 1, zi + 1, seed);
    return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v;
  }

  /// Fractal sum of [value] octaves, in [0, 1).
  static double fbm(double x, double z, int seed, double scale, [int octaves = 4]) {
    var total = 0.0;
    var amp = 0.5;
    var s = scale;
    for (var i = 0; i < octaves; i++) {
      total += amp * value(x, z, seed + i * 13, s);
      s *= 2.03;
      amp *= 0.5;
    }
    return total;
  }

  /// Folds any int seed into a small positive one for the noise hashes.
  static int foldSeed(int seed) => seed.abs() % 100003;

  static double smoothstep(double t) => t * t * (3 - 2 * t);

  static double clamp01(double v) => math.max(0.0, math.min(1.0, v));
}
