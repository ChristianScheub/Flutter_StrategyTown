import 'dart:math' as math;
import 'dart:typed_data';

import 'package:game_core/game_core.dart';

import 'chunk_key.dart';
import 'terrain_height.dart';

/// Subdivisions of one tile along each side.
const int meshSubdivisions = 8;

/// Quads along one side of a chunk mesh.
const int meshQuads = chunkTiles * meshSubdivisions;

/// Vertices along one side of a chunk mesh (neighbour chunks share the edge ones).
const int meshSide = meshQuads + 1;

/// A resumable build of the mesh of one chunk, so the work can be sliced over
/// frames. Pure Dart (no GPU): the result is flat arrays for the engine.
///
/// The mesh covers world x in [cx * 16 - 0.5, cx * 16 + 15.5] (tile centres are
/// whole numbers, so a tile spans +-0.5 around its centre), likewise for z.
/// Vertex positions and heights are exact functions of the world position, so two
/// neighbouring chunks produce identical edge vertices; normals use a one-vertex
/// ring around the chunk so they match across the seam too.
class ChunkMeshJob {
  final TileMap map;
  final ChunkKey key;

  static const int _gridSide = meshSide + 2;
  static const double _step = 1.0 / meshSubdivisions;

  final Float32List _heights = Float32List(_gridSide * _gridSide);
  final Float32List positions = Float32List(meshSide * meshSide * 3);
  final Float32List normals = Float32List(meshSide * meshSide * 3);
  final Float32List tangents = Float32List(meshSide * meshSide * 4);
  final Float32List texCoords = Float32List(meshSide * meshSide * 2);

  /// Triangle indices (shared by every chunk).
  Uint16List get indices => _indices;

  int _heightDone = 0;
  int _attrDone = 0;

  ChunkMeshJob(this.map, this.key);

  double get _baseX => key.cx * chunkTiles - 0.5;
  double get _baseZ => key.cz * chunkTiles - 0.5;

  bool get isDone => _attrDone >= meshSide * meshSide;

  /// Fraction of the work done, 0..1.
  double get progress => (_heightDone + _attrDone) / (_gridSide * _gridSide + meshSide * meshSide);

  /// Does about [vertexBudget] vertices of work; returns when done or used up.
  void step(int vertexBudget) {
    var left = vertexBudget;
    while (left > 0 && _heightDone < _gridSide * _gridSide) {
      final i = _heightDone % _gridSide;
      final j = _heightDone ~/ _gridSide;
      _heights[_heightDone] = TerrainHeight.at(map, _baseX + (i - 1) * _step, _baseZ + (j - 1) * _step);
      _heightDone++;
      left--;
    }
    if (_heightDone < _gridSide * _gridSide) return;
    while (left > 0 && _attrDone < meshSide * meshSide) {
      _fillVertex(_attrDone % meshSide, _attrDone ~/ meshSide);
      _attrDone++;
      left--;
    }
  }

  double _h(int i, int j) => _heights[(j + 1) * _gridSide + (i + 1)];

  void _fillVertex(int i, int j) {
    final v = j * meshSide + i;
    positions[v * 3] = _baseX + i * _step;
    positions[v * 3 + 1] = _h(i, j);
    positions[v * 3 + 2] = _baseZ + j * _step;
    // Central differences over one step in each direction.
    final dx = (_h(i + 1, j) - _h(i - 1, j)) / (2 * _step);
    final dz = (_h(i, j + 1) - _h(i, j - 1)) / (2 * _step);
    final inv = 1 / math.sqrt(dx * dx + 1 + dz * dz);
    normals[v * 3] = -dx * inv;
    normals[v * 3 + 1] = inv;
    normals[v * 3 + 2] = -dz * inv;
    // Tangent along +x (the texture u direction), bitangent along +z.
    final tinv = 1 / math.sqrt(1 + dx * dx);
    tangents[v * 4] = tinv;
    tangents[v * 4 + 1] = dx * tinv;
    tangents[v * 4 + 2] = 0;
    tangents[v * 4 + 3] = 1;
    texCoords[v * 2] = i / meshQuads;
    texCoords[v * 2 + 1] = j / meshQuads;
  }

  /// A flat colour for the chunk before its texture is ready: the mean of the
  /// tile colours (r, g, b in 0..1), from the tile types alone.
  List<double> plainColor() {
    var r = 0.0, g = 0.0, b = 0.0;
    for (var ty = 0; ty < chunkTiles; ty++) {
      for (var tx = 0; tx < chunkTiles; tx++) {
        final t = map.getTileAt(key.cx * chunkTiles + tx, key.cz * chunkTiles + ty).type;
        final c = _tileColor[t.index];
        r += c[0];
        g += c[1];
        b += c[2];
      }
    }
    const n = chunkTiles * chunkTiles;
    return [r / n, g / n, b / n];
  }

  // Indexed by TileType.index: grass, water, mountain, forest.
  static const List<List<double>> _tileColor = [
    [0.36, 0.55, 0.23],
    [0.15, 0.30, 0.38],
    [0.50, 0.48, 0.44],
    [0.22, 0.40, 0.17],
  ];

  static final Uint16List _indices = _buildIndices();

  static Uint16List _buildIndices() {
    final out = Uint16List(meshQuads * meshQuads * 6);
    var k = 0;
    for (var j = 0; j < meshQuads; j++) {
      for (var i = 0; i < meshQuads; i++) {
        final a = j * meshSide + i;
        final b = (j + 1) * meshSide + i;
        final c = a + 1;
        final d = b + 1;
        // Counter-clockwise seen from above (+y).
        out[k++] = a;
        out[k++] = b;
        out[k++] = c;
        out[k++] = c;
        out[k++] = b;
        out[k++] = d;
      }
    }
    return out;
  }
}
