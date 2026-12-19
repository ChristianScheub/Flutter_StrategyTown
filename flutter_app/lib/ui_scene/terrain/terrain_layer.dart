import 'package:flutter_scene/gpu.dart' as gpu;
import 'package:flutter_scene/scene.dart';
import 'package:game_core/game_core.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../scene_layer.dart';
import 'chunk_book.dart';
import 'chunk_key.dart';
import 'chunk_mesh.dart';
import 'ground_bake_job.dart';
import 'terrain_height.dart';

/// What the layer knows about one chunk. The GPU objects are created lazily and
/// only by [TerrainLayer]; the rest is plain data.
class _Chunk {
  final ChunkKey key;
  final ChunkMeshJob job;
  GroundBakeJob? bake;
  Node? node;
  PhysicallyBasedMaterial? material;
  bool textured = false;

  _Chunk(this.key, this.job);
}

/// The ground and the water of the realistic map.
///
/// Chunks of 16 x 16 tiles within the view radius are built a little per frame:
/// the mesh first (a plain colour at once), then the ground texture and normal map
/// from the [GroundBaker]. Far chunks are removed from the scene and dropped; the
/// engine frees their GPU buffers and textures when nothing refers to them.
class TerrainLayer implements SceneLayer {
  final GroundBaker baker;

  /// Pixels per side of a chunk's ground texture.
  final int textureSize;

  /// Time spent per frame on building meshes and baking, in microseconds.
  final int meshBudgetMicros;
  final int bakeBudgetMicros;

  final ChunkBook<_Chunk> _book;
  Scene? _scene;
  Node? _water;
  final List<_Chunk> _meshing = [];
  final Stopwatch _clock = Stopwatch();

  TerrainLayer({
    required this.baker,
    this.textureSize = 512,
    this.meshBudgetMicros = 2500,
    this.bakeBudgetMicros = 2500,
    int maxChunks = 80,
  }) : _book = ChunkBook<_Chunk>(maxChunks: maxChunks);

  @override
  String get name => 'terrain';

  /// How many chunks are held (for logs and tests of the layer's behaviour).
  int get chunkCount => _book.length;

  @override
  Future<void> attach(Scene scene) async {
    _scene = scene;
    final material = PhysicallyBasedMaterial()
      ..roughnessFactor = 0.08
      ..metallicFactor = 0.0
      ..alphaMode = AlphaMode.blend
      ..setBaseColor(const Rgba(0.10, 0.36, 0.45, 0.72));
    _water = Node(mesh: Mesh(PlaneGeometry(width: 400, depth: 400, segmentsX: 1, segmentsZ: 1), material))
      ..position = vm.Vector3(0, TerrainHeight.waterLevel, 0);
    scene.add(_water!);
  }

  @override
  void update(SceneFrame frame) {
    final scene = _scene;
    if (scene == null) return;
    final map = frame.input.map.map;
    final cx = frame.center.x.toDouble();
    final cz = frame.center.y.toDouble();
    _water?.position = vm.Vector3(cx.roundToDouble(), TerrainHeight.waterLevel, cz.roundToDouble());

    // Drop what is far away.
    for (final e in _book.prune(cx, cz, frame.viewRadius)) {
      _free(scene, e.value);
    }

    // Queue what is missing (nearest first).
    for (final key in ChunkBook.wanted(cx, cz, frame.viewRadius)) {
      if (_book.contains(key)) continue;
      if (_book.length >= _book.maxChunks) break;
      final chunk = _Chunk(key, ChunkMeshJob(map, key));
      _book.put(key, chunk);
      _meshing.add(chunk);
    }
    _meshing.removeWhere((c) => !identical(_book[c.key], c));

    _clock
      ..reset()
      ..start();
    _stepMeshes(scene);
    _stepBakes(map, cx, cz);
  }

  void _stepMeshes(Scene scene) {
    var uploaded = false;
    while (_meshing.isNotEmpty && _clock.elapsedMicroseconds < meshBudgetMicros) {
      final chunk = _meshing.first;
      chunk.job.step(600);
      if (!chunk.job.isDone) continue;
      if (uploaded) break; // one GPU upload per frame
      _meshing.removeAt(0);
      _addNode(scene, chunk);
      uploaded = true;
    }
  }

  void _addNode(Scene scene, _Chunk chunk) {
    final job = chunk.job;
    final c = job.plainColor();
    final material = PhysicallyBasedMaterial()
      ..roughnessFactor = 0.95
      ..metallicFactor = 0.0
      ..setBaseColor(Rgba(c[0], c[1], c[2], 1));
    final geometry = MeshGeometry.fromArrays(
      positions: job.positions,
      normals: job.normals,
      texCoords: job.texCoords,
      tangents: job.tangents,
      indices: job.indices,
      retainCpuData: false,
    );
    final node = Node(mesh: Mesh(geometry, material));
    scene.add(node);
    chunk.node = node;
    chunk.material = material;
  }

  void _stepBakes(TileMap map, double cx, double cz) {
    // Textures: bake the nearest chunk that has a mesh and no texture yet.
    _Chunk? next;
    var best = double.infinity;
    for (final chunk in _book.values) {
      if (chunk.node == null || chunk.textured) continue;
      final d = ChunkBook.distanceTo(chunk.key, cx, cz);
      if (chunk.bake != null && chunk.bake!.isDone) {
        next = chunk; // a finished bake waiting for its upload goes first
        break;
      }
      if (d < best) {
        best = d;
        next = chunk;
      }
    }
    if (next == null) return;
    final bake = next.bake ??= baker.start(map, next.key, size: textureSize);
    while (!bake.isDone && _clock.elapsedMicroseconds < meshBudgetMicros + bakeBudgetMicros) {
      bake.step(8);
    }
    if (!bake.isDone) return;
    final size = bake.size;
    final sampling = TextureSampling(addressMode: gpu.SamplerAddressMode.clampToEdge);
    final material = next.material!;
    material.baseColorTexture = Texture2D.fromPixels(bake.rgba, size, size, sampling: sampling);
    material.normalTexture =
        Texture2D.fromPixels(bake.normalRgba, size, size, content: TextureContent.normal, sampling: sampling);
    material.setBaseColor(const Rgba(1, 1, 1, 1));
    next.textured = true;
    next.bake = null;
  }

  void _free(Scene scene, _Chunk chunk) {
    final node = chunk.node;
    if (node != null) scene.remove(node);
    chunk.node = null;
    chunk.material?.baseColorTexture = null;
    chunk.material?.normalTexture = null;
    chunk.material = null;
    chunk.bake = null;
  }

  @override
  void dispose() {
    final scene = _scene;
    if (scene != null) {
      for (final e in _book.clear()) {
        _free(scene, e.value);
      }
      if (_water != null) scene.remove(_water!);
    }
    _meshing.clear();
    _water = null;
    _scene = null;
  }
}
