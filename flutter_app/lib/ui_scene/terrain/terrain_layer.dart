import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_scene/gpu.dart' as gpu;
import 'package:flutter_scene/scene.dart';
import 'package:game_core/game_core.dart';

import '../look/look_preset.dart';
import '../look/water_surface.dart';
import '../realistic/scene_debug.dart';
import '../scene_layer.dart';
import 'chunk_book.dart';
import 'chunk_key.dart';
import 'chunk_mesh.dart';
import 'ground_bake_job.dart';

/// What the layer knows about one chunk. The GPU objects are created lazily and
/// only by [TerrainLayer]; the rest is plain data.
class _Chunk {
  final ChunkKey key;
  final ChunkMeshJob job;
  GroundBakeJob? bake;
  Node? node;
  PhysicallyBasedMaterial? material;
  /// 0 none yet, 1 coarse texture, 2 fine texture.
  int level = 0;

  /// A baked texture is being uploaded (the chunk is not baked again meanwhile).
  bool uploading = false;
  int uploadFailures = 0;
  bool get textured => level > 0;

  /// The fine textures (colour, normal map) while the chunk is kept, so a chunk that
  /// is dropped and comes back soon does not have to be baked and uploaded again.
  Texture2D? fineColor, fineNormal;

  _Chunk(this.key, this.job);
}

/// The ground and the water of the realistic map.
///
/// Chunks of 16 x 16 tiles within the view radius are built a little per frame:
/// the mesh first (a plain colour at once), then the ground texture and normal map
/// from the [GroundBaker]. Far chunks are removed from the scene and dropped; the
/// engine frees their GPU buffers and textures when nothing refers to them.
class TerrainLayer implements SceneLayer, BusyLayer, AnimatedLayer {
  final GroundBaker baker;

  /// Pixels per side of the fine ground texture of chunks near the camera.
  final int textureSize;

  /// Pixels per side of the first, coarse texture every chunk gets quickly.
  final int coarseSize;

  /// Chunks closer than this (tiles, to the view centre) are refined to [textureSize].
  final double fineRadius;

  /// Time spent per frame on building meshes and baking, in microseconds.
  final int meshBudgetMicros;
  final int bakeBudgetMicros;

  /// The budget grows with the frame time (a quarter of it, at most
  /// [maxBudgetMicros] for meshes and baking together): when frames are long anyway,
  /// 5 ms of work adds nothing noticeable and would take 20 frames more to load.
  static const int maxBudgetMicros = 24000;
  double _frameMicros = 0;
  double _lastTime = -1;
  int _budget = 5000;

  /// The budget (microseconds, meshes and baking together) for a frame whose
  /// previous frames took [frameMicros] on average, given the base [baseMicros].
  static int budgetFor(double frameMicros, int baseMicros) =>
      math.max(baseMicros, math.min(maxBudgetMicros, (frameMicros / 4).round()));

  final ChunkBook<_Chunk> _book;

  /// Fine textures of chunks that were dropped, newest last (about 10 MB of graphics
  /// memory each). They are used again when the view comes back, instead of baking
  /// (342 ms) and uploading again.
  final Map<ChunkKey, ({Texture2D color, Texture2D normal})> _fineCache = {};
  static const int fineCacheSize = 6;
  Scene? _scene;
  final WaterSurface _water;
  final List<_Chunk> _meshing = [];
  final Stopwatch _clock = Stopwatch();

  TerrainLayer({
    required this.baker,
    this.textureSize = 1024,
    this.coarseSize = 256,
    this.fineRadius = 20,
    this.meshBudgetMicros = 2500,
    this.bakeBudgetMicros = 2500,
    int maxChunks = 80,
    LookPreset look = LookPreset.day,
  })  : _book = ChunkBook<_Chunk>(maxChunks: maxChunks),
        _water = WaterSurface(look: look);

  bool _busy = false;

  @override
  bool get busy => _busy;

  /// Water in view moves with the time.
  @override
  bool get animating => _water.animating;

  @override
  String get name => 'terrain';

  /// How many chunks are held (for logs and tests of the layer's behaviour).
  int get chunkCount => _book.length;

  @override
  Future<void> attach(Scene scene) async {
    _scene = scene;
    await _water.attach(scene);
  }

  @override
  void update(SceneFrame frame) {
    final scene = _scene;
    if (scene == null) return;
    final map = frame.input.map.map;
    final cx = frame.center.x.toDouble();
    final cz = frame.center.y.toDouble();
    _water.update(frame);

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

    if (_lastTime >= 0 && frame.time > _lastTime) {
      final micros = (frame.time - _lastTime) * 1e6;
      _frameMicros = _frameMicros == 0 ? micros : _frameMicros * 0.9 + micros * 0.1;
    }
    _lastTime = frame.time;
    _budget = budgetFor(_frameMicros, meshBudgetMicros + bakeBudgetMicros);
    _clock
      ..reset()
      ..start();
    _busy = _meshing.isNotEmpty;
    _updateCasting(cx, cz);
    _stepMeshes(scene);
    _stepBakes(map, cx, cz);
  }

  void _stepMeshes(Scene scene) {
    var uploaded = false;
    while (_meshing.isNotEmpty && _clock.elapsedMicroseconds < _budget ~/ 2) {
      final chunk = _meshing.first;
      chunk.job.step(600);
      if (!chunk.job.isDone) continue;
      if (uploaded) break; // one GPU upload per frame
      _meshing.removeAt(0);
      _addNode(scene, chunk);
      uploaded = true;
    }
  }

  /// Distance (tiles from the view centre) up to which a chunk casts shadows: the
  /// shadow of a far hill is not seen, and every chunk is drawn again in each cascade.
  static const double castDistance = 40;

  /// Whether a chunk [distance] tiles away casts shadows, given whether it did.
  static bool castsAt(double distance, {required bool was}) => distance <= (was ? castDistance * 1.15 : castDistance);

  void _updateCasting(double cx, double cz) {
    for (final chunk in _book.values) {
      final node = chunk.node;
      if (node == null) continue;
      final was = node.shadowCastingMode != ShadowCastingMode.off;
      final on = castsAt(ChunkBook.distanceTo(chunk.key, cx, cz), was: was);
      if (on != was) node.shadowCastingMode = on ? ShadowCastingMode.on : ShadowCastingMode.off;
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
    // A chunk's mesh does not change once built, so its shadow tile is kept between frames.
    final node = Node(mesh: Mesh(geometry, material))..shadowStatic = SceneDebug.staticShadows;
    scene.add(node);
    chunk.node = node;
    chunk.material = material;
  }

  void _stepBakes(TileMap map, double cx, double cz) {
    // First every chunk gets a coarse texture (nearest first), so the ground is
    // never a plain colour for long. Then the chunks near the camera are baked
    // again at full size, nearest first.
    _Chunk? next;
    var best = double.infinity;
    var needsCoarse = false;
    for (final chunk in _book.values) {
      if (chunk.uploading) _busy = true;
      if (chunk.node == null || chunk.uploading) continue;
      final d = ChunkBook.distanceTo(chunk.key, cx, cz);
      if (chunk.bake != null && chunk.bake!.isDone) {
        next = chunk; // a finished bake waiting for its upload goes first
        break;
      }
      final wantsCoarse = chunk.level == 0;
      final wantsFine = chunk.level == 1 && d <= fineRadius;
      if (!wantsCoarse && !wantsFine) continue;
      // A coarse bake always beats a refinement; within a kind the nearest wins.
      if (wantsCoarse && !needsCoarse) {
        needsCoarse = true;
        best = double.infinity;
      }
      if (needsCoarse && !wantsCoarse) continue;
      if (d < best) {
        best = d;
        next = chunk;
      }
    }
    if (next == null) return;
    _busy = true;
    // A chunk baked fine before and dropped since: its textures are used again at once.
    final cached = next.bake == null ? _fineCache.remove(next.key) : null;
    final material = next.material;
    if (cached != null && next.level <= 1 && material != null) {
      material.baseColorTexture = cached.color;
      material.normalTexture = cached.normal;
      material.setBaseColor(const Rgba(1, 1, 1, 1));
      next.fineColor = cached.color;
      next.fineNormal = cached.normal;
      next.level = 2;
      return;
    }
    final size = next.level == 0 ? coarseSize : textureSize;
    final bake = next.bake ??= baker.start(map, next.key, size: size);
    while (!bake.isDone && _clock.elapsedMicroseconds < _budget) {
      bake.step(8);
    }
    if (!bake.isDone) return;
    next.bake = null;
    next.uploading = true;
    unawaited(_upload(next, bake.rgba, bake.normalRgba, bake.size, fine: bake.size == textureSize));
  }

  /// Uploads a baked ground texture and its normal map. The pixels go through
  /// [ui.Image] and [Texture2D.fromImage]: on the web the engine then builds the
  /// mip chain on the GPU, while [Texture2D.fromPixels] builds it in Dart on the
  /// main thread (about 100 ms per chunk, a visible stutter).
  Future<void> _upload(_Chunk chunk, Uint8List rgba, Uint8List normal, int side, {bool fine = false}) async {
    final sampling = TextureSampling(addressMode: gpu.SamplerAddressMode.clampToEdge);
    try {
      final colorImage = await _image(rgba, side);
      final normalImage = await _image(normal, side);
      final color = await Texture2D.fromImage(colorImage, sampling: sampling);
      final normalTexture = await Texture2D.fromImage(normalImage, content: TextureContent.normal, sampling: sampling);
      colorImage.dispose();
      normalImage.dispose();
      final material = chunk.material;
      if (_scene == null || material == null || chunk.node == null) return; // freed meanwhile
      material.baseColorTexture = color;
      material.normalTexture = normalTexture;
      material.setBaseColor(const Rgba(1, 1, 1, 1));
      chunk.level = fine ? 2 : (chunk.level == 0 ? 1 : 2);
      if (fine) {
        chunk.fineColor = color;
        chunk.fineNormal = normalTexture;
      }
    } catch (_) {
      // The chunk keeps its plain colour (or its coarse texture) and is tried again once.
      if (++chunk.uploadFailures >= 2) chunk.level = 2;
    } finally {
      chunk.uploading = false;
    }
  }

  static Future<ui.Image> _image(Uint8List pixels, int side) {
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(pixels, side, side, ui.PixelFormat.rgba8888, done.complete);
    return done.future;
  }

  void _free(Scene scene, _Chunk chunk) {
    final color = chunk.fineColor, normal = chunk.fineNormal;
    if (color != null && normal != null && chunk.level == 2) {
      _fineCache.remove(chunk.key);
      _fineCache[chunk.key] = (color: color, normal: normal);
      while (_fineCache.length > fineCacheSize) {
        _fineCache.remove(_fineCache.keys.first);
      }
    }
    chunk.fineColor = null;
    chunk.fineNormal = null;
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
    }
    _water.dispose();
    _fineCache.clear();
    _meshing.clear();
    _scene = null;
  }
}
