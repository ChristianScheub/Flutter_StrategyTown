import 'dart:math' as math;
import 'dart:typed_data';

import 'package:game_core/game_core.dart';

import 'chunk_key.dart';
import 'terrain_height.dart';

/// Subdivisions of one tile along each side of the finest mesh (the chunks near the camera).
const int meshSubdivisions = 8;

/// Quads along one side of a chunk mesh.
const int meshQuads = chunkTiles * meshSubdivisions;

/// Vertices along one side of a chunk mesh (neighbour chunks share the edge ones).
const int meshSide = meshQuads + 1;

/// How far (world units) the skirt of a chunk hangs below its edge: it hides the cracks between
/// neighbours with different [ChunkMeshJob.subdivisions].
const double meshSkirtDrop = 0.4;

/// Ground below this height is shore: the edges of the chunk meshes there are the same for every number of subdivisions.
const double shoreBand = 0.25;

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

  /// Subdivisions of one tile along each side (8 near the camera, fewer far away, where a
  /// quad would be smaller than a pixel) and the depth of the skirt along the four edges
  /// (0 for none).
  final int subdivisions;
  final double skirtDrop;

  /// Quads and vertices along one side of the grid, and the number of vertices of the grid.
  final int quads, side, gridVertices;
  final int _gridSide;
  final double _step;

  final Float32List _heights;
  final Float32List positions;
  final Float32List normals;
  final Float32List tangents;
  final Float32List texCoords;

  /// Triangle indices (shared by every chunk of the same kind).
  final Uint16List indices;

  int _heightDone = 0;
  int _attrDone = 0;

  ChunkMeshJob(this.map, this.key, {this.subdivisions = meshSubdivisions, this.skirtDrop = 0})
      : quads = chunkTiles * subdivisions,
        side = chunkTiles * subdivisions + 1,
        gridVertices = (chunkTiles * subdivisions + 1) * (chunkTiles * subdivisions + 1),
        _gridSide = chunkTiles * subdivisions + 3,
        _step = 1.0 / subdivisions,
        _heights = Float32List((chunkTiles * subdivisions + 3) * (chunkTiles * subdivisions + 3)),
        positions = Float32List(_vertexCount(subdivisions, skirtDrop) * 3),
        normals = Float32List(_vertexCount(subdivisions, skirtDrop) * 3),
        tangents = Float32List(_vertexCount(subdivisions, skirtDrop) * 4),
        texCoords = Float32List(_vertexCount(subdivisions, skirtDrop) * 2),
        indices = _indicesFor(subdivisions, skirtDrop > 0);

  static int _vertexCount(int subdivisions, double skirtDrop) {
    final side = chunkTiles * subdivisions + 1;
    return side * side + (skirtDrop > 0 ? 4 * side : 0);
  }

  /// Whether a mountain tile is in the chunk or within two tiles of it (the relief of a mountain
  /// reaches that far over its neighbours).
  static bool isRugged(TileMap map, ChunkKey key) {
    for (var ty = -2; ty < chunkTiles + 2; ty++) {
      for (var tx = -2; tx < chunkTiles + 2; tx++) {
        if (map.getTileAt(key.cx * chunkTiles + tx, key.cz * chunkTiles + ty).type == TileType.mountain) return true;
      }
    }
    return false;
  }

  double get _baseX => key.cx * chunkTiles - 0.5;
  double get _baseZ => key.cz * chunkTiles - 0.5;

  bool get isDone => _attrDone >= _vertexCount(subdivisions, skirtDrop);

  /// Fraction of the work done, 0..1.
  double get progress => (_heightDone + _attrDone) / (_gridSide * _gridSide + _vertexCount(subdivisions, skirtDrop));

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
    final total = _vertexCount(subdivisions, skirtDrop);
    while (left > 0 && _attrDone < total) {
      if (_attrDone < gridVertices) {
        _fillVertex(_attrDone % side, _attrDone ~/ side);
      } else {
        _fillSkirtVertex(_attrDone - gridVertices);
      }
      _attrDone++;
      left--;
    }
  }

  double _h(int i, int j) => _heights[(j + 1) * _gridSide + (i + 1)];

  /// The skirt vertex [n] (edges in the order top, bottom, left, right; [side] vertices each): a copy
  /// of the edge vertex, dropped by [skirtDrop].
  void _fillSkirtVertex(int n) {
    final edge = n ~/ side, k = n % side;
    final src = switch (edge) {
      0 => k, // j = 0
      1 => (side - 1) * side + k, // j = last
      2 => k * side, // i = 0
      _ => k * side + side - 1, // i = last
    };
    final v = gridVertices + n;
    for (var c = 0; c < 3; c++) {
      positions[v * 3 + c] = positions[src * 3 + c];
      normals[v * 3 + c] = normals[src * 3 + c];
    }
    positions[v * 3 + 1] -= skirtDrop;
    for (var c = 0; c < 4; c++) {
      tangents[v * 4 + c] = tangents[src * 4 + c];
    }
    texCoords[v * 2] = texCoords[src * 2];
    texCoords[v * 2 + 1] = texCoords[src * 2 + 1];
  }

  /// Height a vertex is drawn at. Neighbours may have different [subdivisions]; on the shared edge near the water a finer mesh
  /// follows the straight pieces of the coarsest one (two per tile), so the shoreline runs on across the seam without a step.
  double _surface(int i, int j) {
    final h = _h(i, j);
    if (subdivisions <= 2 || subdivisions.isOdd) return h;
    final onX = j == 0 || j == quads, onZ = i == 0 || i == quads;
    if (onX == onZ) return h; // inside, or a corner that every mesh has
    final span = subdivisions ~/ 2;
    final at = onX ? i : j;
    final r = at % span;
    if (r == 0) return h;
    final a = onX ? _h(i - r, j) : _h(i, j - r);
    final b = onX ? _h(i - r + span, j) : _h(i, j - r + span);
    if (math.min(a, b) >= shoreBand) return h;
    return a + (b - a) * r / span;
  }

  void _fillVertex(int i, int j) {
    final v = j * side + i;
    positions[v * 3] = _baseX + i * _step;
    positions[v * 3 + 1] = _surface(i, j);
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
    texCoords[v * 2] = i / quads;
    texCoords[v * 2 + 1] = j / quads;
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

  static final Map<(int, bool), Uint16List> _indexCache = {};

  static Uint16List _indicesFor(int subdivisions, bool skirt) =>
      _indexCache[(subdivisions, skirt)] ??= _buildIndices(subdivisions, skirt);

  static Uint16List _buildIndices(int subdivisions, bool skirt) {
    final quads = chunkTiles * subdivisions;
    final side = quads + 1;
    final skirtQuads = skirt ? 4 * quads : 0;
    // Skirt quads are drawn from both sides: the material may cull back faces.
    final out = Uint16List(quads * quads * 6 + skirtQuads * 12);
    var k = 0;
    for (var j = 0; j < quads; j++) {
      for (var i = 0; i < quads; i++) {
        final a = j * side + i;
        final b = (j + 1) * side + i;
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
    if (skirt) {
      final base = side * side;
      for (var edge = 0; edge < 4; edge++) {
        for (var q = 0; q < quads; q++) {
          int top(int n) => switch (edge) {
                0 => n,
                1 => (side - 1) * side + n,
                2 => n * side,
                _ => n * side + side - 1,
              };
          final e0 = top(q), e1 = top(q + 1);
          final s0 = base + edge * side + q, s1 = base + edge * side + q + 1;
          out[k++] = e0;
          out[k++] = s0;
          out[k++] = e1;
          out[k++] = e1;
          out[k++] = s0;
          out[k++] = s1;
          out[k++] = e0;
          out[k++] = e1;
          out[k++] = s0;
          out[k++] = e1;
          out[k++] = s1;
          out[k++] = s0;
        }
      }
    }
    return out;
  }
}
