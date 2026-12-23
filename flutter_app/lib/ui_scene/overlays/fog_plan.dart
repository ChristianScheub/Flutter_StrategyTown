import 'dart:math' as math;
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
/// everything counts as explored; a game without fog of war shows the whole world,
/// see [ExploredArea.shows]) and, with fog of war, whether it sees the tile now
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

/// The fog of one chunk of 16 x 16 tiles: one code per tile, row by row, for the
/// chunk and a rim of [margin] tiles round it (the soft edges reach that far).
class FogChunk {
  final ChunkKey key;

  /// [span] x [span] codes; the first is [margin] tiles up and left of the chunk.
  final Uint8List codes;
  FogChunk(this.key, this.codes);

  static const int side = chunkTiles;
  static const int margin = 3;
  static const int span = side + 2 * margin;

  /// Computes the codes of the chunk and its rim ([span] squared questions).
  factory FogChunk.compute(ChunkKey key, FogQuestions rules) {
    final codes = Uint8List(span * span);
    final x0 = key.cx * side - margin, y0 = key.cz * side - margin;
    for (var j = 0; j < span; j++) {
      for (var i = 0; i < span; i++) {
        codes[j * span + i] = rules.codeAt(Position(x: x0 + i, y: y0 + j));
      }
    }
    return FogChunk(key, codes);
  }

  /// Nothing to draw: the chunk and its rim are clear.
  bool get isClear => !codes.any((c) => c != FogCode.clear);

  int codeOf(int tileX, int tileY) =>
      codes[(tileY - key.cz * side + margin) * span + (tileX - key.cx * side + margin)];

  /// How many of the 256 tiles of the chunk carry [code].
  int count(int code) {
    var n = 0;
    for (var j = margin; j < margin + side; j++) {
      for (var i = margin; i < margin + side; i++) {
        if (codes[j * span + i] == code) n++;
      }
    }
    return n;
  }

  @override
  bool operator ==(Object other) => other is FogChunk && other.key == key && listEquals(other.codes, codes);

  @override
  int get hashCode => Object.hash(key, Object.hashAll(codes));

  /// Grid cells per tile and side.
  static const int _sub = 2;

  /// Draws the fog of the chunk (a generator, one step per row of tiles): one
  /// sheet of 2 x 2 cells per tile whose vertex colours run softly from clear
  /// over the veil of what is out of sight to the dark of the unexplored. The
  /// colour of a vertex depends only on its place and the tiles round it, so
  /// neighbouring chunks meet without a seam.
  Iterable<void> build(ShapeBuffer out, HeightFn h) sync* {
    const n = _sub + 1;
    final colours = List<OverlayColor?>.filled(n * n, null);
    for (var j = 0; j < side; j++) {
      for (var i = 0; i < side; i++) {
        final x = key.cx * side + i, z = key.cz * side + j;
        var any = false;
        for (var b = 0; b < n; b++) {
          for (var a = 0; a < n; a++) {
            final c = colours[b * n + a] = colourAt(x - 0.5 + a / _sub, z - 0.5 + b / _sub);
            if (c.a > 0) any = true;
          }
        }
        if (!any) continue;
        final base = out.begin(n * n);
        for (var b = 0; b < n; b++) {
          for (var a = 0; a < n; a++) {
            final wx = x - 0.5 + a / _sub, wz = z - 0.5 + b / _sub;
            out.vertex(wx, h(wx, wz) + OverlayStyle.fogLift, wz, colours[b * n + a]!);
          }
        }
        for (var b = 0; b < _sub; b++) {
          for (var a = 0; a < _sub; a++) {
            final v = base + b * n + a, w = v + n;
            out.tri(v, w, w + 1);
            out.tri(v, w + 1, v + 1);
          }
        }
      }
      yield null;
    }
  }

  /// The colour of the fog at the world point (x, z) inside the chunk. How much
  /// is unexplored and how much is out of sight are averaged over the tiles
  /// round the point, read a little off the point (smooth noise), so that an
  /// edge runs as a wavy soft band instead of along the tile stairs.
  OverlayColor colourAt(double x, double z) {
    final sx = x + _wobble(x, z, 0), sz = z + _wobble(x, z, 1);
    var total = 0.0, dark = 0.0, hidden = 0.0;
    final x0 = (sx - _reach).ceil(), x1 = (sx + _reach).floor();
    final z0 = (sz - _reach).ceil(), z1 = (sz + _reach).floor();
    for (var tz = z0; tz <= z1; tz++) {
      for (var tx = x0; tx <= x1; tx++) {
        final d2 = ((tx - sx) * (tx - sx) + (tz - sz) * (tz - sz)) / (_reach * _reach);
        if (d2 >= 1) continue;
        final w = (1 - d2) * (1 - d2);
        total += w;
        final code = codeOf(tx, tz);
        if (code != FogCode.clear) hidden += w;
        if (code == FogCode.dark) dark += w;
      }
    }
    final d = _smooth(dark / total), o = _smooth(hidden / total);
    final alpha = o * (OverlayStyle.fogOutOfSight + d * (OverlayStyle.fogUnexplored - OverlayStyle.fogOutOfSight));
    final tint = OverlayColor.argb(OverlayStyle.fogTint), deep = OverlayColor.argb(OverlayStyle.fogDeep);
    double mix(double from, double to) => from + (to - from) * d;
    return OverlayColor(mix(tint.r, deep.r), mix(tint.g, deep.g), mix(tint.b, deep.b), alpha < 0.01 ? 0 : alpha);
  }

  /// How far (tiles) round a point the tiles count.
  static const double _reach = 1.7;

  /// The furthest the reading point is moved (tiles).
  static const double _wobbleSize = 0.45;

  /// Smooth noise in [-_wobbleSize, _wobbleSize] of the world point (two waves
  /// of different lengths, [axis] 0 or 1 for the two directions).
  static double _wobble(double x, double z, int axis) {
    final a = axis == 0 ? x * 0.9 + z * 1.7 : x * 1.6 - z * 1.1;
    final b = axis == 0 ? z * 2.3 - x * 0.6 : x * 0.7 + z * 2.1;
    return _wobbleSize * (0.65 * math.sin(a + axis * 2.0) + 0.35 * math.sin(b + 4.0 * axis + 1.0));
  }

  static double _smooth(double v) {
    final t = v.clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }
}

/// What decides whether the fog needs recomputing: the explored area (its size and
/// bounds; it only grows or is cleared), whether the whole world is shown (no fog of
/// war) and the sight function (equal while the
/// game state is the same).
class FogSignature {
  final int count, minX, maxX, minY, maxY;
  final bool hasExplored, showAll;
  final Object? inSight;

  const FogSignature({
    this.hasExplored = false,
    this.showAll = false,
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
          showAll: explored.showAll,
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
      other.showAll == showAll &&
      other.count == count &&
      other.minX == minX &&
      other.maxX == maxX &&
      other.minY == minY &&
      other.maxY == maxY &&
      other.inSight == inSight;

  @override
  int get hashCode => Object.hash(hasExplored, showAll, count, minX, maxX, minY, maxY, inSight);
}
