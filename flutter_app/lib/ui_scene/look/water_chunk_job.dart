import 'dart:typed_data';

import 'package:game_core/game_core.dart';

import '../terrain/chunk_key.dart';
import '../terrain/terrain_height.dart';

/// Quads per tile side of a water chunk.
const int waterSubdivisions = 4;

/// Quads along one side of a water chunk.
const int waterQuads = chunkTiles * waterSubdivisions;

/// Vertices along one side of a water chunk.
const int waterSide = waterQuads + 1;

/// A resumable build of the water mesh of one chunk (pure Dart, built in slices).
///
/// The mesh is a flat grid at the water level over the chunk's footprint. Each
/// vertex carries the water depth (water level minus ground height, from
/// [TerrainHeight]) in the red channel of its colour; the shader turns that into
/// colour, foam and wave damping. Quads far inside the land are left out, so a
/// chunk with no water at all has no triangles ([hasWater] is false).
class WaterChunkJob {
  final TileMap map;
  final ChunkKey key;

  /// Quads with every corner this far above the water (negative depth) are dropped.
  static const double landCutoff = -0.25;

  static const double _step = 1.0 / waterSubdivisions;

  final Float32List positions = Float32List(waterSide * waterSide * 3);
  final Float32List normals = Float32List(waterSide * waterSide * 3);
  final Float32List colors = Float32List(waterSide * waterSide * 4);
  final Float32List texCoords = Float32List(waterSide * waterSide * 2);
  final Float32List _depth = Float32List(waterSide * waterSide);

  int _done = 0;
  Uint16List? _indices;

  WaterChunkJob(this.map, this.key);

  double get _baseX => key.cx * chunkTiles - 0.5;
  double get _baseZ => key.cz * chunkTiles - 0.5;

  bool get isDone => _indices != null;

  /// The triangle list; valid when [isDone].
  Uint16List get indices => _indices!;

  /// Whether the chunk has any water to draw; valid when [isDone].
  bool get hasWater => _indices!.isNotEmpty;

  /// Tiles along one side of a cell of [waterCells].
  static const int cellTiles = 4;

  /// Radius of the circle around a cell of [waterCells] that covers it, and half a tile more: the ground of a far chunk
  /// is coarser than the water and may show the shore that far beyond its quad.
  static const double cellRadius = cellTiles * 0.7072 + 0.5;

  /// From this depth on water may be seen. The mesh also lies under low land (down to [landCutoff]), flat and hidden:
  /// the swell is damped to nothing where there is no depth.
  static const double seenDepth = -0.05;

  /// The middles (world x, z) of the cells of [cellTiles] x [cellTiles] tiles where water may be seen; valid when
  /// [isDone].
  List<(double, double)> get waterCells {
    const cellQuads = cellTiles * waterSubdivisions, perSide = waterQuads ~/ cellQuads;
    final wet = <int>{};
    // The first index of a triangle is a corner of its quad.
    for (var t = 0; t < indices.length; t += 6) {
      // a, c, b, b, c, d (see [_buildIndices]).
      final a = indices[t];
      if ([a, indices[t + 1], indices[t + 2], indices[t + 5]].every((v) => _depth[v] < seenDepth)) continue;
      wet.add((a ~/ waterSide) ~/ cellQuads * perSide + (a % waterSide) ~/ cellQuads);
    }
    return [
      for (final c in wet) (_baseX + (c % perSide + 0.5) * cellTiles, _baseZ + (c ~/ perSide + 0.5) * cellTiles),
    ];
  }

  /// Water depth at grid vertex (i, j); valid for vertices already built.
  double depthAt(int i, int j) => _depth[j * waterSide + i];

  /// Does about [vertexBudget] vertices of work; returns when done or used up.
  void step(int vertexBudget) {
    var left = vertexBudget;
    const total = waterSide * waterSide;
    while (left > 0 && _done < total) {
      final i = _done % waterSide;
      final j = _done ~/ waterSide;
      final x = _baseX + i * _step;
      final z = _baseZ + j * _step;
      final depth = TerrainHeight.waterLevel - TerrainHeight.at(map, x, z);
      _depth[_done] = depth;
      positions[_done * 3] = x;
      positions[_done * 3 + 1] = TerrainHeight.waterLevel;
      positions[_done * 3 + 2] = z;
      normals[_done * 3 + 1] = 1;
      colors[_done * 4] = depth;
      colors[_done * 4 + 3] = 1;
      texCoords[_done * 2] = x;
      texCoords[_done * 2 + 1] = z;
      _done++;
      left--;
    }
    if (_done >= total && _indices == null) _buildIndices();
  }

  void _buildIndices() {
    final out = <int>[];
    for (var j = 0; j < waterQuads; j++) {
      for (var i = 0; i < waterQuads; i++) {
        final a = j * waterSide + i;
        final b = a + 1;
        final c = a + waterSide;
        final d = c + 1;
        final deepest = [_depth[a], _depth[b], _depth[c], _depth[d]].reduce((p, q) => p > q ? p : q);
        if (deepest < landCutoff) continue;
        // Counter-clockwise seen from above (+Y).
        out.addAll([a, c, b, b, c, d]);
      }
    }
    _indices = Uint16List.fromList(out);
  }
}
