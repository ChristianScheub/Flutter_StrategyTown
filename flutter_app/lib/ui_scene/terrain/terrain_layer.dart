import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show debugPrint;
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
import 'ground_grain.dart';

/// The colour and normal texture of a chunk at one resolution.
class _TexSet {
  final Texture2D color, normal;

  /// Pixels per side of the colour texture and of the normal map.
  final int side, normalSide;
  _TexSet(this.color, this.normal, this.side, this.normalSide);

  /// Graphics memory of both textures with their mip chains.
  int get bytes => ((side * side + normalSide * normalSide) * 4 * 4 / 3).round();
}

/// What the layer knows about one chunk. The GPU objects are created lazily and
/// only by [TerrainLayer]; the rest is plain data.
/// What one go of [TerrainLayer._bakeOne] did.
enum _Bake { nothing, unfinished, finished, firstTexture }

class _Chunk {
  final ChunkKey key;
  ChunkMeshJob job;

  /// Subdivisions per tile of the mesh being built or shown, and the build of a mesh with
  /// other subdivisions that is going to replace it (the chunk moved into another distance band).
  int lod;
  ChunkMeshJob? relod;

  /// Mountains in or next to the chunk: it needs a finer mesh than flat ground (see [TerrainLayer.subdivisionsFor]).
  final bool rugged;
  GroundBakeJob? bake;
  Node? node;
  /// The plain colour until the first texture; then the ground material with the grain (see [TerrainLayer.groundMaterialPath]),
  /// or still this kind with the textures where that shader did not load.
  Material? material;

  /// The coarse texture (128 or 256 px) every chunk gets quickly, and the detail
  /// texture (512 or 1024 px) of a chunk near the camera while the view is close enough
  /// to show it. [shown] is the one on the material now.
  _TexSet? base, detail, shown;

  /// A baked texture is being uploaded (the chunk is not baked again meanwhile).
  bool uploading = false;
  int uploadFailures = 0;
  bool get textured => shown != null;

  _Chunk(this.key, this.job, {required this.rugged}) : lod = job.subdivisions;
}

/// The ground and the water of the realistic map.
///
/// Chunks of 16 x 16 tiles within the view radius are built a little per frame:
/// the mesh first (a plain colour at once), then the ground texture and normal map
/// from the [GroundBaker]. Far chunks are removed from the scene and dropped; the
/// engine frees their GPU buffers and textures when nothing refers to them.
class TerrainLayer implements SceneLayer, BusyLayer, AnimatedLayer {
  final GroundBaker baker;

  /// Pixels per side of the finest ground texture, for chunks near the camera.
  final int textureSize;

  /// Pixels per side of the first, coarse texture every chunk gets quickly.
  final int coarseSize;

  /// Chunks closer than this (tiles, to the view centre) get a detail texture.
  final double fineRadius;

  static const double defaultFineRadius = 20;

  /// Chunks farther than this get a coarse texture of half the size (they are a few pixels wide).
  static const double farTextureDistance = 70;

  /// How long (seconds) the view radius has to stay put before the meshes and textures are made for it,
  /// so a zoom does not build a mesh for every radius it passes.
  static const double settleSeconds = 0.4;

  /// The texture side a chunk [distance] tiles from the view centre wants, given the side it shows now
  /// ([shown], 0 for none): the 1024 px texture near the centre, 256 px further out and 128 px far out.
  /// A margin on the limit keeps a chunk on the border from flipping. The size does not depend on the
  /// zoom: a tile in the middle of the screen is 45 device pixels wide even zoomed out to the limit,
  /// so a chunk there needs all its 1024 pixels.
  static int wantedSide(double distance,
      {required int shown, int fine = 1024, int coarse = 256, double fineRadius = defaultFineRadius}) {
    if (SceneDebug.off('notiers')) return distance <= fineRadius ? fine : coarse;
    if (distance <= fineRadius * (shown >= fine ? 1.2 : 1.0)) return fine;
    return distance > farTextureDistance ? coarse ~/ 2 : coarse;
  }

  /// Subdivisions per tile of the mesh of a chunk [distance] tiles from the view centre at
  /// [viewRadius], given the ones it has now ([current], 0 for none yet). The finest mesh (8) has
  /// 33 thousand triangles; beyond the first ring a chunk is a few dozen pixels wide, where a quad
  /// of an eighth of a tile is smaller than a pixel. A margin on each limit keeps a chunk from flipping.
  ///
  /// A [rugged] chunk (mountains in it or next to it, whose relief has a wavelength of about a tile) keeps 8 within 44 tiles
  /// of the centre and never gets fewer than 4: with fewer its slopes lose their shading or turn into flat facets.
  static int subdivisionsFor(double distance, double viewRadius, {required int current, bool rugged = false}) {
    if (SceneDebug.groundQuads != null) return SceneDebug.groundQuads!;
    final s = _subdivisionsFor(distance, viewRadius, current: current);
    if (!rugged) return s;
    final near = distance <= (current >= meshSubdivisions ? 44 * 1.15 : 44);
    return s < (near ? meshSubdivisions : 4) ? (near ? meshSubdivisions : 4) : s;
  }

  static int _subdivisionsFor(double distance, double viewRadius, {required int current}) {
    if (SceneDebug.off('nolod')) return meshSubdivisions;
    final zoomedOut = viewRadius > (current >= meshSubdivisions ? 56 * 1.1 : (current > 0 ? 56 / 1.1 : 56));
    if (distance <= (current >= meshSubdivisions ? 16 * 1.2 : 16)) return zoomedOut ? 4 : meshSubdivisions;
    if (!zoomedOut && distance <= (current >= 4 ? 44 * 1.15 : 44)) return 4;
    return 2;
  }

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
  static int budgetFor(double frameMicros, int baseMicros, {bool starting = false}) => starting
      ? math.max(baseMicros, math.min(startupBudgetMicros, (frameMicros * 0.6).round()))
      : math.max(baseMicros, math.min(maxBudgetMicros, (frameMicros / 4).round()));

  /// In the first [startupSeconds] after the layer starts, the ground may take more of each frame (a longer frame is no
  /// harm while nobody is moving yet), so the sharp textures of the chunks near the camera are there sooner.
  static const int startupBudgetMicros = 48000;
  static const double startupSeconds = 8;
  double _firstTime = -1;

  /// The sharp (detail) textures are baked only once the view has stood still for this long: a bake is 250-340 ms of main
  /// thread per chunk, and while the camera moves it costs the player frames, while the chunks that just came into view
  /// still get their quick 128 px and 256 px textures.
  static const double stillSeconds = 0.35;
  double _movedAt = -1e9;
  double _lastCx = double.nan, _lastCz = double.nan;
  bool _still = true;

  final ChunkBook<_Chunk> _book;

  /// Detail textures that are not shown (the chunk was dropped, or the view moved out), newest
  /// last, at most [cacheBytes] of graphics memory. They are used again when the view comes
  /// back, instead of baking (342 ms for 1024 px) and uploading again.
  final Map<ChunkKey, _TexSet> _cache = {};
  final int cacheBytes;
  int _cachedBytes = 0;
  double _lastRadius = 0, _radiusChangedAt = -1e9, _tierRadius = 0;
  Scene? _scene;

  /// Where the ground material source lives (cooked by the build hook).
  static const String groundMaterialPath = 'assets/ground.fmat';

  /// The grain the ground material tiles over the baked colour; null before [attach] and when the shader failed.
  Texture2D? _grain;
  final WaterSurface _water;
  final List<_Chunk> _meshing = [];
  final List<_Chunk> _relodding = [];
  final Stopwatch _clock = Stopwatch();

  TerrainLayer({
    required this.baker,
    this.textureSize = 1024,
    this.coarseSize = 256,
    this.fineRadius = defaultFineRadius,
    this.cacheBytes = 48 * 1024 * 1024,
    this.meshBudgetMicros = 2500,
    this.bakeBudgetMicros = 2500,
    int maxChunks = 170,
    LookPreset look = LookPreset.day,
  })  : _book = ChunkBook<_Chunk>(maxChunks: maxChunks),
        _water = WaterSurface(look: look);

  bool _busy = false;

  @override
  bool get busy => _busy || _water.building;

  /// Water in view moves with the time.
  @override
  bool get animating => _water.animating;

  @override
  String get name => 'terrain';

  /// How many chunks are held (for logs and tests of the layer's behaviour).
  int get chunkCount => _book.length;

  /// Chunks with a ground texture, chunks showing a detail texture, and detail textures kept
  /// in the cache (for the `?fps=1` readout).
  int get texturedCount => _book.values.where((c) => c.textured).length;
  int get detailCount => _book.values.where((c) => c.detail != null).length;
  int get cachedCount => _cache.length;

  @override
  Future<void> attach(Scene scene) async {
    _scene = scene;
    await _water.attach(scene);
    try {
      _grain = Texture2D.fromPixels(groundGrain(), groundGrainSide, groundGrainSide, content: TextureContent.data);
    } catch (e) {
      debugPrint('Ground grain failed: $e');
    }
  }

  @override
  void update(SceneFrame frame) {
    final scene = _scene;
    if (scene == null) return;
    final map = frame.input.map.map;
    final cx = frame.center.x.toDouble();
    final cz = frame.center.y.toDouble();
    _water.update(frame);

    // The radius the texture sizes are chosen for: the view radius once it has stopped changing.
    final radius = frame.viewRadius;
    if ((radius - _lastRadius).abs() > _lastRadius * 0.004) {
      _lastRadius = radius;
      _radiusChangedAt = frame.time;
      _movedAt = frame.time;
    }
    if (_tierRadius == 0 || frame.time - _radiusChangedAt >= settleSeconds) _tierRadius = radius;

    // Drop what is far away.
    for (final e in _book.prune(cx, cz, frame.viewRadius)) {
      _free(scene, e.value);
    }

    // Queue what is missing (nearest first).
    for (final key in ChunkBook.wanted(cx, cz, frame.viewRadius)) {
      if (_book.contains(key)) continue;
      if (_book.length >= _book.maxChunks) break;
      final d = ChunkBook.distanceTo(key, cx, cz);
      final rugged = ChunkMeshJob.isRugged(map, key);
      final job = ChunkMeshJob(map, key,
          subdivisions: subdivisionsFor(d, _tierRadius, current: 0, rugged: rugged), skirtDrop: meshSkirtDrop);
      final chunk = _Chunk(key, job, rugged: rugged);
      _book.put(key, chunk);
      _meshing.add(chunk);
    }
    _meshing.removeWhere((c) => !identical(_book[c.key], c));
    _relodding.removeWhere((c) => !identical(_book[c.key], c) || c.relod == null);
    _planRelods(map, cx, cz);

    if (_lastTime >= 0 && frame.time > _lastTime) {
      final micros = (frame.time - _lastTime) * 1e6;
      _frameMicros = _frameMicros == 0 ? micros : _frameMicros * 0.9 + micros * 0.1;
    }
    _lastTime = frame.time;
    if (_firstTime < 0) _firstTime = frame.time;
    if (cx != _lastCx || cz != _lastCz) _movedAt = frame.time;
    _lastCx = cx;
    _lastCz = cz;
    _still = frame.time - _movedAt >= stillSeconds || frame.time - _firstTime < startupSeconds;
    _budget = budgetFor(_frameMicros, meshBudgetMicros + bakeBudgetMicros, starting: frame.time - _firstTime < startupSeconds);
    _clock
      ..reset()
      ..start();
    _busy = _meshing.isNotEmpty;
    _updateCasting(cx, cz);
    _stepMeshes(scene);
    _stepBakes(map, cx, cz);
  }

  /// Starts the new mesh of chunks that moved into another band of subdivisions (the textures
  /// stay: only the geometry is replaced).
  void _planRelods(TileMap map, double cx, double cz) {
    for (final chunk in _book.values) {
      if (chunk.node == null || chunk.relod != null) continue;
      final want = subdivisionsFor(ChunkBook.distanceTo(chunk.key, cx, cz), _tierRadius, current: chunk.lod, rugged: chunk.rugged);
      if (want == chunk.lod) continue;
      chunk.relod = ChunkMeshJob(map, chunk.key, subdivisions: want, skirtDrop: meshSkirtDrop);
      _relodding.add(chunk);
    }
  }

  void _stepMeshes(Scene scene) {
    // A mesh is about 50 KB: as many as the time allows go to the GPU in one frame. Zoomed far out
    // there are over a hundred chunks to build, and one per frame left holes on slow screens.
    while (_meshing.isNotEmpty && _clock.elapsedMicroseconds < _budget ~/ 2) {
      final chunk = _meshing.first;
      chunk.job.step(600);
      if (!chunk.job.isDone) continue;
      _meshing.removeAt(0);
      _addNode(scene, chunk);
    }
    // New chunks come first; then the meshes that change their subdivisions.
    while (_meshing.isEmpty && _relodding.isNotEmpty && _clock.elapsedMicroseconds < _budget ~/ 2) {
      final chunk = _relodding.first;
      final job = chunk.relod;
      final node = chunk.node;
      final material = chunk.material;
      if (job == null || node == null || material == null) {
        _relodding.removeAt(0);
        chunk.relod = null;
        continue;
      }
      job.step(600);
      if (!job.isDone) continue;
      _relodding.removeAt(0);
      chunk.relod = null;
      chunk.job = job;
      chunk.lod = job.subdivisions;
      node.mesh = Mesh(_geometry(job), material);
    }
  }

  static MeshGeometry _geometry(ChunkMeshJob job) => MeshGeometry.fromArrays(
        positions: job.positions,
        normals: job.normals,
        texCoords: job.texCoords,
        tangents: job.tangents,
        indices: job.indices,
        retainCpuData: false,
      );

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
    final geometry = _geometry(job);
    // A chunk's mesh does not change once built, so its shadow tile is kept between frames.
    final node = Node(mesh: Mesh(geometry, material))..shadowStatic = SceneDebug.staticShadows;
    scene.add(node);
    chunk.node = node;
    chunk.material = material;
  }

  /// Pixels per side of the very first texture of a chunk: a quarter of the work of [coarseSize], so the ground has a
  /// texture everywhere within a few frames of the start, before it is baked again at the size the view needs.
  static const int firstSize = 128;

  void _stepBakes(TileMap map, double cx, double cz) {
    // The first texture of a chunk is quick (a few milliseconds), so several fit into one frame.
    while (_clock.elapsedMicroseconds < _budget && _bakeOne(map, cx, cz) == _Bake.firstTexture) {}
  }

  _Bake _bakeOne(TileMap map, double cx, double cz) {
    // Three rounds, each one done for all chunks before the next starts: a first small texture where there is none,
    // then the coarse size where the view wants at least that, then the detail size near the camera.
    _Chunk? next;
    var nextSide = 0;
    var best = double.infinity;
    var round = 4;
    for (final chunk in _book.values) {
      if (chunk.uploading) _busy = true;
      if (chunk.node == null || chunk.uploading || chunk.uploadFailures >= 2) continue;
      final d = ChunkBook.distanceTo(chunk.key, cx, cz);
      if (chunk.bake != null && chunk.bake!.isDone) {
        next = chunk; // a finished bake waiting for its upload goes first
        nextSide = chunk.bake!.size;
        break;
      }
      final want =
          wantedSide(d, shown: chunk.shown?.side ?? 0, fine: textureSize, coarse: coarseSize, fineRadius: fineRadius);
      if (_useStored(chunk, want)) continue;
      final shown = chunk.shown?.side ?? 0;
      final mine = shown == 0 ? 1 : (shown < math.min(want, coarseSize) ? 2 : 3);
      if (mine > round || (mine == 3 && !_still && !SceneDebug.off('stillbake'))) continue;
      if (mine < round) {
        round = mine;
        best = double.infinity;
      }
      if (d < best) {
        best = d;
        next = chunk;
        nextSide = mine == 1 ? math.min(want, firstSize) : (mine == 2 ? math.min(want, coarseSize) : want);
      }
    }
    if (next == null) return _Bake.nothing;
    _busy = true;
    // A chunk that is already baking carries on with its own size.
    final bake = next.bake ??= baker.start(map, next.key, size: nextSide);
    while (!bake.isDone && _clock.elapsedMicroseconds < _budget) {
      bake.step(8);
    }
    if (!bake.isDone) return _Bake.unfinished;
    next.bake = null;
    next.uploading = true;
    unawaited(_upload(next, bake.rgba, bake.normalRgba, bake.size, bake.normalSize));
    return bake.size <= firstSize ? _Bake.firstTexture : _Bake.finished;
  }

  /// Shows what the chunk already holds (or what the cache has) for the wanted [side] and
  /// puts away what the view no longer shows. Returns whether nothing has to be baked.
  bool _useStored(_Chunk chunk, int want) {
    final material = chunk.material;
    if (material == null) return true;
    final shown = chunk.shown?.side ?? 0;
    if (want <= coarseSize) {
      // The view needs no detail: the coarse texture shows, the detail goes to the cache.
      final base = chunk.base;
      if (chunk.detail != null) {
        if (base != null) _show(chunk, base);
        _stash(chunk);
      }
      return (chunk.shown?.side ?? 0) >= want;
    }
    // Detail wanted. What is here is used if it is big enough; a bigger one found in the cache too.
    var detail = chunk.detail;
    if (detail == null || detail.side < want) {
      final cached = _cache[chunk.key];
      if (cached != null && cached.side >= want) {
        _cache.remove(chunk.key);
        _cachedBytes -= cached.bytes;
        chunk.detail = detail = cached;
      }
    }
    if (detail != null && detail.side >= want) {
      if (!identical(chunk.shown, detail)) _show(chunk, detail);
      return true;
    }
    return shown >= want;
  }

  void _show(_Chunk chunk, _TexSet set) {
    final material = chunk.material;
    if (material is FmatMaterial) {
      material.parameters.setTextureSource('base_map', set.color);
      material.parameters.setTextureSource('normal_map', set.normal);
    } else if (material is PhysicallyBasedMaterial) {
      material.baseColorTexture = set.color;
      material.normalTexture = set.normal;
      material.setBaseColor(const Rgba(1, 1, 1, 1));
    } else {
      return;
    }
    chunk.shown = set;
  }

  /// Gives the chunk its own ground material with the grain, once. Without the cooked shader it keeps the plain one.
  Future<void> _useGroundMaterial(_Chunk chunk) async {
    final grain = _grain;
    if (grain == null || chunk.material is FmatMaterial) return;
    final FmatMaterial material;
    try {
      material = await loadFmatMaterial(groundMaterialPath);
      await material.whenLoaded;
    } catch (e) {
      _grain = null;
      debugPrint('Ground material failed, using a plain surface: $e');
      return;
    }
    final node = chunk.node;
    final mesh = node?.mesh;
    if (node == null || mesh == null) return; // freed meanwhile
    material.parameters.setTextureSource('grain_map', grain);
    node.mesh = Mesh(mesh.primitives.first.geometry, material);
    chunk.material = material;
  }

  /// Moves the chunk's detail textures to the cache (it is not shown any more).
  void _stash(_Chunk chunk) {
    final detail = chunk.detail;
    if (detail == null) return;
    chunk.detail = null;
    if (identical(chunk.shown, detail)) chunk.shown = chunk.base;
    _cache.remove(chunk.key);
    _cache[chunk.key] = detail;
    _cachedBytes = _cache.values.fold(0, (sum, t) => sum + t.bytes);
    while (_cachedBytes > cacheBytes && _cache.isNotEmpty) {
      _cache.remove(_cache.keys.first);
      _cachedBytes = _cache.values.fold(0, (sum, t) => sum + t.bytes);
    }
  }

  /// Uploads a baked ground texture and its normal map. The pixels go through
  /// [ui.Image] and [Texture2D.fromImage]: on the web the engine then builds the
  /// mip chain on the GPU, while [Texture2D.fromPixels] builds it in Dart on the
  /// main thread (about 100 ms per chunk, a visible stutter).
  Future<void> _upload(_Chunk chunk, Uint8List rgba, Uint8List normal, int side, int normalSide) async {
    final sampling = TextureSampling(addressMode: gpu.SamplerAddressMode.clampToEdge);
    Texture2D? color, normalTexture;
    try {
      final colorImage = await _image(rgba, side);
      final normalImage = await _image(normal, normalSide);
      color = await Texture2D.fromImage(colorImage, sampling: sampling);
      normalTexture = await Texture2D.fromImage(normalImage, content: TextureContent.normal, sampling: sampling);
      colorImage.dispose();
      normalImage.dispose();
      await _useGroundMaterial(chunk);
      if (_scene == null || chunk.material == null || chunk.node == null) {
        // freed meanwhile: nothing refers to the textures any more
        return;
      }
      final set = _TexSet(color, normalTexture, side, normalSide);
      if (side > coarseSize) {
        chunk.detail = set;
        _show(chunk, set);
      } else {
        chunk.base = set;
        // The coarse texture is shown unless a detail texture already is.
        if (chunk.detail == null || (chunk.shown?.side ?? 0) < set.side) _show(chunk, set);
      }
    } catch (_) {
      // The chunk keeps its plain colour (or its coarse texture) and is tried again once.
      if (++chunk.uploadFailures >= 2) chunk.uploadFailures = 99; // see _useStored: gives up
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
    final node = chunk.node;
    if (node != null) scene.remove(node);
    chunk.node = null;
    final material = chunk.material;
    if (material is PhysicallyBasedMaterial) {
      material.baseColorTexture = null;
      material.normalTexture = null;
    }
    chunk.material = null;
    chunk.bake = null;
    chunk.relod = null;
    // The detail textures wait in the cache for the view to come back; the coarse ones are freed.
    _stash(chunk);
    chunk.base = null;
    chunk.shown = null;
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
    _cache.clear();
    _cachedBytes = 0;
    _meshing.clear();
    _relodding.clear();
    _scene = null;
  }
}
