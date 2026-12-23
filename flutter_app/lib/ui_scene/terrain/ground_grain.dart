import 'dart:math' as math;
import 'dart:typed_data';

/// Pixels per side of the grain texture of the ground (about 1.4 MB of graphics memory with its mip chain, once).
const int groundGrainSide = 512;

/// A grey grain that tiles without a seam, mean one half: fine soil noise with short blades of grass over it. The ground
/// material multiplies the baked colour with it. RGBA8, the same for every map.
Uint8List groundGrain([int side = groundGrainSide]) {
  final random = math.Random(7);
  final values = Float64List(side * side);
  // Value noise in three octaves; the lattice wraps, so the texture tiles.
  for (final (cells, weight) in const [(64, 0.3), (128, 0.3), (256, 0.25)]) {
    final lattice = Float64List.fromList([for (var i = 0; i < cells * cells; i++) random.nextDouble() - 0.5]);
    for (var y = 0; y < side; y++) {
      final fy = y * cells / side;
      final iy = fy.floor(), ty = fy - iy;
      for (var x = 0; x < side; x++) {
        final fx = x * cells / side;
        final ix = fx.floor(), tx = fx - ix;
        double at(int dx, int dy) => lattice[((iy + dy) % cells) * cells + (ix + dx) % cells];
        final top = at(0, 0) + (at(1, 0) - at(0, 0)) * tx;
        final bottom = at(0, 1) + (at(1, 1) - at(0, 1)) * tx;
        values[y * side + x] += (top + (bottom - top) * ty) * weight;
      }
    }
  }
  // Blades: short strokes, light or dark, leaning a little in all directions.
  for (var i = 0; i < side * side ~/ 70; i++) {
    final x = random.nextDouble() * side, y = random.nextDouble() * side;
    final angle = -math.pi / 2 + (random.nextDouble() - 0.5) * 1.4;
    final length = 4 + random.nextInt(7);
    final shade = random.nextDouble() < 0.55 ? 0.22 : -0.22;
    for (var k = 0; k < length; k++) {
      final px = (x + math.cos(angle) * k).floor() % side, py = (y + math.sin(angle) * k).floor() % side;
      values[py * side + px] += shade * (1 - k / length);
    }
  }
  final mean = values.fold(0.0, (a, b) => a + b) / values.length;
  final out = Uint8List(side * side * 4);
  for (var i = 0; i < values.length; i++) {
    final v = ((values[i] - mean + 0.5) * 255).round().clamp(0, 255);
    out[i * 4] = out[i * 4 + 1] = out[i * 4 + 2] = v;
    out[i * 4 + 3] = 255;
  }
  return out;
}
