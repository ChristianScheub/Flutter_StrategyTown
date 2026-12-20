import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:game_core/game_core.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../scene_layer.dart';
import '../terrain/chunk_key.dart';
import '../realistic/scene_debug.dart';
import '../terrain/terrain_height.dart';
import 'prop_chunk_book.dart';
import 'prop_placer.dart';
import 'vegetation_table.dart';

/// Trees, rocks and bushes, drawn with instanced models.
///
/// Props of a chunk are placed once ([PropPlacer]), then drawn with one
/// [InstancedMesh] per model part and chunk. Chunks are built a few per frame
/// (never a whole area in one frame) and freed when the view moves away.
class PropsLayer implements SceneLayer, BusyLayer {
  final VegetationTable table;

  /// Chunks built per frame at most.
  final int chunksPerFrame;

  final PropChunkBook _book;

  Scene? _scene;
  bool _ready = false;

  /// Model parts by file name: the geometry and material of each part and the
  /// transform of its node inside the glb.
  final Map<String, List<_Part>> _parts = {};

  /// The far versions: their geometry with the materials of the near model.
  final Map<String, List<_Part>> _farParts = {};

  /// Chunks whose large plants are drawn with the far models now.
  final Set<ChunkKey> _farChunks = {};

  /// Distance (world units) from the camera to a chunk from which the far models
  /// are used: a tree is then well under a tenth of the view height. At the
  /// closest zoom this lies beyond the view, so nothing seen there changes.
  static const double farDistance = 40;

  /// Nodes of the built chunks (one node per kind and part).
  final Map<ChunkKey, List<Node>> _nodes = {};

  /// Nodes of the small props (grass, flowers, ...) of the chunks near the
  /// camera. Far away they are too small to see and cost most of the instances.
  final Map<ChunkKey, List<Node>> _detailNodes = {};

  /// Chunks (Chebyshev distance to the view centre) that get their small props. At the
  /// closest zoom the view covers exactly these, so nothing visible loses its grass.
  static const int detailRadius = 2;

  /// The detail radius for a view [viewRadius] tiles wide: zoomed out, a tuft is
  /// a speck, so only the chunks around the centre get them.
  static int detailRadiusFor(double viewRadius) => viewRadius > 50 ? 1 : detailRadius;

  /// Variants that count as small props.
  static const Set<String> smallVariants = {
    'grass_tall',
    'grass_dry',
    'reed',
    'flowers_white',
    'flowers_pink',
    'fern',
  };

  /// Number of chunks that currently have small props (for the tests).
  int get detailChunks => _detailNodes.length;

  /// Number of instanced meshes (draw calls per pass) now in the scene (for the readout).
  int get meshCount => [..._nodes.values, ..._detailNodes.values].fold(0, (n, l) => n + l.length);

  /// Chunks drawn with the far models (for the readout and the tests).
  int get farCount => _farChunks.length;

  PropsLayer({
    this.table = VegetationTable.standard,
    this.chunksPerFrame = 2,
    int maxChunks = 80,
  }) : _book = PropChunkBook(maxChunks: maxChunks);

  bool _busy = false;

  @override
  bool get busy => _busy;

  @override
  String get name => 'props';

  /// Number of chunks currently built (for the status page and the tests).
  int get builtChunks => _book.built.length;

  @override
  Future<void> attach(Scene scene) async {
    _scene = scene;
    final files = {for (final v in table.variantsById.values) v.file};
    for (final file in files) {
      final root = await loadScene('assets/models/vegetation/$file');
      final parts = <_Part>[];
      for (final node in root.meshNodes) {
        final mesh = node.mesh;
        if (mesh == null) continue;
        final offset = _offsetFromRoot(node);
        for (final primitive in mesh.primitives) {
          parts.add(_Part(primitive.geometry, primitive.material, offset));
        }
      }
      _parts[file] = parts;
    }
    for (final variant in table.variantsById.values) {
      final farFile = variant.farFile;
      if (farFile == null || _farParts.containsKey(variant.file)) continue;
      final near = _parts[variant.file]!;
      final root = await loadScene('assets/models/vegetation/$farFile');
      final far = <_Part>[];
      for (final node in root.meshNodes) {
        final mesh = node.mesh;
        if (mesh == null) continue;
        final offset = _offsetFromRoot(node);
        for (final primitive in mesh.primitives) {
          final i = far.length;
          if (i >= near.length) break;
          far.add(_Part(primitive.geometry, near[i].material, offset));
        }
      }
      // Only used when it has the same parts as the near model.
      if (far.length == near.length) _farParts[variant.file] = far;
    }
    _ready = true;
  }

  @override
  void update(SceneFrame frame) {
    final s = _scene;
    if (!_ready || s == null) return;
    final centre = ChunkKey.of(frame.center.x, frame.center.y);
    final radius = math.min((frame.viewRadius / ChunkKey.size).ceil(), _book.maxRadius);

    for (final key in _book.release(centre, radius)) {
      for (final node in _nodes.remove(key) ?? const <Node>[]) {
        s.remove(node);
      }
      for (final node in _detailNodes.remove(key) ?? const <Node>[]) {
        s.remove(node);
      }
      _book.markFreed(key);
      _farChunks.remove(key);
    }
    final map = frame.input.map.map;
    final blocked = {for (final b in frame.input.map.buildings) b.position};
    var building = false;
    final cameraDistance = frame.viewRadius / 1.7;
    for (final key in _book.wanted(centre, radius, perFrame: chunksPerFrame)) {
      if (_isFarChunk(key, frame, cameraDistance, wasFar: false)) _farChunks.add(key);
      _build(s, key, map, blocked, small: false);
      _book.markBuilt(key);
      building = true;
    }

    final detail = detailRadiusFor(frame.viewRadius);
    if (_switchFarNear(frame, s, map, blocked, cameraDistance)) building = true;

    // Small props only near the camera; one chunk per frame.
    for (final key in _detailNodes.keys.toList()) {
      if (_chebyshev(key, centre) > detail + 1) {
        for (final node in _detailNodes.remove(key)!) {
          s.remove(node);
        }
      }
    }
    for (final key in _book.built) {
      if (SceneDebug.off('nograss') || _detailNodes.containsKey(key) || _chebyshev(key, centre) > detail) continue;
      _detailNodes[key] = _build(s, key, map, blocked, small: true);
      building = true;
      break;
    }
    _busy = building;
  }

  /// Whether a chunk at [distance] tiles from the view centre, seen from a camera
  /// [cameraDistance] away, is far: no better than the far models are visible there.
  /// [wasFar] gives a 12 % margin so a chunk on the border does not flip back and forth.
  static bool isFar(double distance, double cameraDistance, {required bool wasFar}) {
    final d = math.sqrt(distance * distance + cameraDistance * cameraDistance);
    return d > (wasFar ? farDistance * 0.88 : farDistance * 1.12);
  }

  /// Rebuilds one chunk per frame whose far/near state changed since it was built.
  bool _switchFarNear(SceneFrame frame, Scene s, TileMap map, Set<Position> blocked, double cameraDistance) {
    for (final key in _book.built) {
      final far = _isFarChunk(key, frame, cameraDistance, wasFar: _farChunks.contains(key));
      if (far == _farChunks.contains(key)) continue;
      for (final node in _nodes.remove(key) ?? const <Node>[]) {
        s.remove(node);
      }
      if (far) {
        _farChunks.add(key);
      } else {
        _farChunks.remove(key);
      }
      _build(s, key, map, blocked, small: false);
      return true;
    }
    return false;
  }

  bool _isFarChunk(ChunkKey key, SceneFrame frame, double cameraDistance, {required bool wasFar}) {
    final cx = (key.cx + 0.5) * ChunkKey.size - frame.center.x;
    final cz = (key.cz + 0.5) * ChunkKey.size - frame.center.y;
    return isFar(math.sqrt(cx * cx + cz * cz), cameraDistance, wasFar: wasFar);
  }

  static int _chebyshev(ChunkKey a, ChunkKey b) => math.max((a.cx - b.cx).abs(), (a.cz - b.cz).abs());

  @override
  void dispose() {
    final s = _scene;
    if (s != null) {
      for (final nodes in [..._nodes.values, ..._detailNodes.values]) {
        for (final node in nodes) {
          s.remove(node);
        }
      }
    }
    _nodes.clear();
    _detailNodes.clear();
    _parts.clear();
    _scene = null;
    _ready = false;
  }

  /// Builds the props of [key]: the small ones when [small], else all others.
  /// Returns the nodes (also stored in [_nodes] for the large ones).
  List<Node> _build(Scene scene, ChunkKey key, TileMap map, Set<Position> blocked, {required bool small}) {
    if (!small && SceneDebug.off('notrees')) {
      _nodes[key] = const [];
      return const [];
    }
    final props = PropPlacer.place(map, key, table, blocked: blocked);
    final nodes = <Node>[];
    final byKind = <String, List<PropInstance>>{};
    for (final p in props) {
      if (smallVariants.contains(p.kind) != small) continue;
      byKind.putIfAbsent(p.kind, () => []).add(p);
    }
    for (final entry in byKind.entries) {
      final variant = table.variantsById[entry.key]!;
      final far = !small && _farChunks.contains(key);
      final parts = (far ? _farParts[variant.file] : null) ?? _parts[variant.file] ?? const <_Part>[];
      final meshes = [for (final part in parts) InstancedMesh(geometry: part.geometry, material: part.material, cullInstances: true)];
      for (final p in entry.value) {
        final y = TerrainHeight.at(map, p.x, p.z);
        final placed = vm.Matrix4.compose(
          vm.Vector3(p.x, y, p.z),
          vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), p.yawRadians),
          vm.Vector3.all(p.scale),
        );
        for (var i = 0; i < meshes.length; i++) {
          meshes[i].addInstance(placed * parts[i].offset);
        }
      }
      for (final mesh in meshes) {
        final node = Node(name: 'props ${key.cx},${key.cz} ${entry.key}')..addComponent(InstancedMeshComponent(mesh));
        scene.add(node);
        nodes.add(node);
      }
    }
    if (!small) _nodes[key] = nodes;
    return nodes;
  }

  /// The transform of [node] inside its glb (all parents up to the root).
  static vm.Matrix4 _offsetFromRoot(Node node) {
    var m = vm.Matrix4.identity();
    Node? cur = node;
    while (cur != null) {
      m = cur.localTransform * m;
      cur = cur.parent;
    }
    return m;
  }
}

class _Part {
  final Geometry geometry;
  final Material material;
  final vm.Matrix4 offset;

  const _Part(this.geometry, this.material, this.offset);
}
