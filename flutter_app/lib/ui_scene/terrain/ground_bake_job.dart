import 'dart:typed_data';

import 'package:game_core/game_core.dart';

import 'chunk_key.dart';

/// One ground texture being baked in small pieces, so no frame waits for it.
///
/// Call [step] every frame until [isDone]; then read [rgba] and [normalRgba].
abstract interface class GroundBakeJob {
  /// Pixels per side of the square texture.
  int get size;

  /// Whether every row is baked.
  bool get isDone;

  /// Bakes about [rowBudget] rows, then returns.
  void step(int rowBudget);

  /// Colour texture, RGBA8, `size * size * 4` bytes. Valid when [isDone].
  Uint8List get rgba;

  /// Pixels per side of the normal map. The normal map follows the smooth relief, so it needs fewer pixels than the colour
  /// texture ([size] for small textures, a quarter of it for the sharp ones).
  int get normalSize;

  /// Tangent-space normal map, RGBA8, `normalSize * normalSize * 4` bytes. Valid when [isDone].
  Uint8List get normalRgba;
}

/// Starts ground bake jobs for chunks of a map.
abstract interface class GroundBaker {
  /// A job that bakes the ground of chunk [key] of [map] at [size] pixels per side.
  GroundBakeJob start(TileMap map, ChunkKey key, {int size});
}
