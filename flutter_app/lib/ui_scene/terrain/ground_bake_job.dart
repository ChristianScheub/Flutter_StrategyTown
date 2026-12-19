// TEMPORARY STUB of the interface of the ground baker (package A2 writes the real
// file with the same public shape; take theirs when merging).
import 'dart:typed_data';

import 'package:game_core/game_core.dart';

import 'chunk_key.dart';

/// A resumable bake of the ground texture of one chunk. The result is a pure function of the map seed and the chunk.
abstract interface class GroundBakeJob {
  int get size; // pixels per side of the texture (square)
  bool get isDone;

  /// Does about [rowBudget] rows of work, returns when done or the budget is used.
  void step(int rowBudget);
  Uint8List get rgba; // size*size*4, sRGB colour, valid when isDone
  Uint8List get normalRgba; // size*size*4, tangent-space normal map, valid when isDone
}

abstract interface class GroundBaker {
  GroundBakeJob start(TileMap map, ChunkKey key, {int size});
}
