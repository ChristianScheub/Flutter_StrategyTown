import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../camera/view_volume.dart';
import '../scene_layer.dart';
import '../terrain/chunk_book.dart';
import '../terrain/chunk_key.dart';
import '../terrain/terrain_height.dart';
import 'look_preset.dart';
import 'water_chunk_job.dart';

/// Where the water material source lives (cooked by the build hook).
const String waterMaterialPath = 'assets/water.fmat';

class _WaterChunk {
  final ChunkKey key;
  final WaterChunkJob job;
  Node? node;
  List<(double, double)> cells = const [];

  _WaterChunk(this.key, this.job);
}

/// The water of the realistic map: one mesh per chunk of 16 x 16 tiles that has
/// any water, drawn with the water material (waves, depth colour, foam, glint).
///
/// The meshes are built a little per frame like the terrain, and only for chunks
/// near the view. A chunk with no water gets no node. The ground height under the
/// water comes from `TerrainHeight`, so the shore matches the terrain that is drawn.
class WaterSurface {
  final LookPreset look;

  /// Time spent per frame on building water meshes, in microseconds.
  final int meshBudgetMicros;

  final ChunkBook<_WaterChunk> _book;
  final List<_WaterChunk> _building = [];
  final Stopwatch _clock = Stopwatch();
  Scene? _scene;
  Material? _material;
  FmatMaterial? _fmat;

  WaterSurface({this.look = LookPreset.day, this.meshBudgetMicros = 2500, int maxChunks = 80})
      : _book = ChunkBook<_WaterChunk>(maxChunks: maxChunks);

  /// How many chunks are held, with or without water (for tests and logs).
  int get chunkCount => _book.length;

  double _viewX = 0, _viewZ = 0, _viewRadius = 0;

  ViewVolume? _view;

  /// Water meshes are still to be built: the map stays at the full rate until they are there.
  bool get building => _building.isNotEmpty;

  /// Whether water is on the screen: its waves move with the time.
  bool get animating {
    final view = _view;
    for (final key in _book.keys) {
      final chunk = _book[key];
      if (chunk?.node == null) continue;
      if (view == null) {
        if (ChunkBook.distanceTo(key, _viewX, _viewZ) <= _viewRadius) return true;
      } else if (chunk!.cells
          .any((c) => view.sees(c.$1, TerrainHeight.waterLevel, c.$2, WaterChunkJob.cellRadius))) {
        return true;
      }
    }
    return false;
  }

  Future<void> attach(Scene scene) async {
    _scene = scene;
    try {
      final material = await loadFmatMaterial(waterMaterialPath);
      await material.whenLoaded;
      _applyLook(material);
      _fmat = material;
      _material = material;
    } catch (e) {
      // Without the cooked shader the water is a plain translucent surface.
      debugPrint('Water material failed, using a plain surface: $e');
      final w = look.water;
      _material = PhysicallyBasedMaterial()
        ..roughnessFactor = 0.1
        ..metallicFactor = 0.0
        ..alphaMode = AlphaMode.blend
        ..setBaseColor(Rgba(w.deep.r, w.deep.g, w.deep.b, 0.8));
    }
  }

  void _applyLook(FmatMaterial m) {
    final w = look.water;
    final p = m.parameters;
    p.setVec3('shallow_color', vm.Vector3(w.shallow.r, w.shallow.g, w.shallow.b));
    p.setVec3('deep_color', vm.Vector3(w.deep.r, w.deep.g, w.deep.b));
    p.setVec3('sky_color', vm.Vector3(look.sky.horizon.r, look.sky.horizon.g, look.sky.horizon.b));
    p.setFloat('deep_depth', w.deepDepth);
    p.setFloat('shallow_alpha', w.shallowAlpha);
    p.setFloat('deep_alpha', w.deepAlpha);
    p.setFloat('wave_amp', w.waveAmplitude);
    p.setFloat('wave_scale', w.waveScale);
    p.setFloat('wave_speed', w.waveSpeed);
    p.setFloat('shore_fade', w.shoreFadeDepth);
    p.setFloat('foam_width', w.foamWidth);
    p.setFloat('foam_strength', w.foamStrength);
    p.setFloat('reflectivity', w.reflectivity);
    p.setFloat('glint', w.glint);
  }

  void update(SceneFrame frame) {
    final scene = _scene;
    final material = _material;
    if (scene == null || material == null) return;
    _fmat?.parameters.setFloat('time', frame.motionTime);
    final map = frame.input.map.map;
    final cx = frame.center.x.toDouble();
    final cz = frame.center.y.toDouble();
    _viewX = cx;
    _viewZ = cz;
    _viewRadius = frame.viewRadius;
    _view = frame.view;

    for (final e in _book.prune(cx, cz, frame.viewRadius)) {
      _free(scene, e.value);
    }
    for (final key in ChunkBook.wanted(cx, cz, frame.viewRadius)) {
      if (_book.contains(key)) continue;
      if (_book.length >= _book.maxChunks) break;
      final chunk = _WaterChunk(key, WaterChunkJob(map, key));
      _book.put(key, chunk);
      _building.add(chunk);
    }
    _building.removeWhere((c) => !identical(_book[c.key], c));

    _clock
      ..reset()
      ..start();
    var uploaded = false;
    while (_building.isNotEmpty && _clock.elapsedMicroseconds < meshBudgetMicros) {
      final chunk = _building.first;
      chunk.job.step(500);
      if (!chunk.job.isDone) continue;
      if (uploaded) break; // one GPU upload per frame
      _building.removeAt(0);
      if (chunk.job.hasWater) {
        _addNode(scene, chunk, material);
        uploaded = true;
      }
    }
  }

  void _addNode(Scene scene, _WaterChunk chunk, Material material) {
    final job = chunk.job;
    final geometry = MeshGeometry.fromArrays(
      positions: job.positions,
      normals: job.normals,
      texCoords: job.texCoords,
      colors: job.colors,
      indices: job.indices,
      retainCpuData: false,
    );
    final node = Node(mesh: Mesh(geometry, material))..shadowCastingMode = ShadowCastingMode.off;
    scene.add(node);
    chunk.node = node;
    chunk.cells = job.waterCells;
  }

  void _free(Scene scene, _WaterChunk chunk) {
    final node = chunk.node;
    if (node != null) scene.remove(node);
    chunk.node = null;
  }

  void dispose() {
    final scene = _scene;
    if (scene != null) {
      for (final e in _book.clear()) {
        _free(scene, e.value);
      }
    }
    _building.clear();
    _scene = null;
    _material = null;
    _fmat = null;
  }
}
