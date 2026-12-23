import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:game_core/game_core.dart';

import '../../widgets/explored_area.dart' show ExploredArea;
import '../terrain/chunk_key.dart';
import 'ground_shapes.dart';
import 'overlay_style.dart';

/// What a tile of the fog layer is: clear, out of sight (dimmed) or not explored
/// (dark).
abstract final class FogCode {
  static const int clear = 0;
  static const int dim = 1;
  static const int dark = 2;
}

/// The two questions the fog answers: whether the player has explored a tile (null:
/// everything counts as explored) and, with fog of war, whether it sees the tile now
/// (null: no fog of war).
class FogQuestions {
  final bool Function(Position p)? explored;
  final bool Function(Position p)? inSight;
  const FogQuestions({this.explored, this.inSight});

  bool get isOff => explored == null && inSight == null;

  /// The code of tile [p]: unexplored tiles are dark; with fog of war, explored
  /// tiles out of sight are dimmed.
  int codeAt(Position p) {
    final e = explored;
    if (e != null && !e(p)) return FogCode.dark;
    final s = inSight;
    if (s != null && !s(p)) return FogCode.dim;
    return FogCode.clear;
  }
}

/// The fog of one chunk of 16 x 16 tiles: one code per tile, row by row.
class FogChunk {
  final ChunkKey key;
  final Uint8List codes;
  FogChunk(this.key, this.codes);

  static const int side = chunkTiles;

  /// Computes the codes of the chunk (256 questions to [rules]).
  factory FogChunk.compute(ChunkKey key, FogQuestions rules) {
    final codes = Uint8List(side * side);
    for (var j = 0; j < side; j++) {
      for (var i = 0; i < side; i++) {
        codes[j * side + i] = rules.codeAt(Position(x: key.cx * side + i, y: key.cz * side + j));
      }
    }
    return FogChunk(key, codes);
  }

  bool get isClear => !codes.any((c) => c != FogCode.clear);

  int codeOf(int tileX, int tileY) => codes[(tileY - key.cz * side) * side + (tileX - key.cx * side)];

  /// How many tiles carry [code].
  int count(int code) => codes.where((c) => c == code).length;

  @override
  bool operator ==(Object other) => other is FogChunk && other.key == key && listEquals(other.codes, codes);

  @override
  int get hashCode => Object.hash(key, Object.hashAll(codes));

  /// Draws the fog tiles of the chunk (a generator, one step per row).
  Iterable<void> build(ShapeBuffer out, HeightFn h) sync* {
    final dark = OverlayStyle.c(OverlayStyle.fogTint, OverlayStyle.fogUnexplored);
    final dim = OverlayStyle.c(OverlayStyle.fogTint, OverlayStyle.fogOutOfSight);
    for (var j = 0; j < side; j++) {
      for (var i = 0; i < side; i++) {
        final code = codes[j * side + i];
        if (code == FogCode.clear) continue;
        GroundShapes.tile(out, h, key.cx * side + i, key.cz * side + j, code == FogCode.dark ? dark : dim, lift: 0.06);
      }
      yield null;
    }
  }
}

/// What decides whether the fog needs recomputing: the explored area (its size and
/// bounds; it only grows or is cleared) and the sight function (equal while the
/// game state is the same).
class FogSignature {
  final int count, minX, maxX, minY, maxY;
  final bool hasExplored;
  final Object? inSight;

  const FogSignature({
    this.hasExplored = false,
    this.count = 0,
    this.minX = 0,
    this.maxX = 0,
    this.minY = 0,
    this.maxY = 0,
    this.inSight,
  });

  factory FogSignature.of(ExploredArea? explored, bool Function(Position p)? inSight) => explored == null
      ? FogSignature(inSight: inSight)
      : FogSignature(
          hasExplored: true,
          count: explored.count,
          minX: explored.minX,
          maxX: explored.maxX,
          minY: explored.minY,
          maxY: explored.maxY,
          inSight: inSight,
        );

  @override
  bool operator ==(Object other) =>
      other is FogSignature &&
      other.hasExplored == hasExplored &&
      other.count == count &&
      other.minX == minX &&
      other.maxX == maxX &&
      other.minY == minY &&
      other.maxY == maxY &&
      other.inSight == inSight;

  @override
  int get hashCode => Object.hash(hasExplored, count, minX, maxX, minY, maxY, inSight);
}
