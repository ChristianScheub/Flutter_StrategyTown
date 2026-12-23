import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_scene/scene.dart';

import '../scene_layer.dart';
import '../terrain/chunk_book.dart';
import '../terrain/chunk_key.dart';
import 'fog_plan.dart';
import 'ground_shapes.dart';
import 'overlay_mesh.dart';
import 'slice_job.dart';

class _FogEntry {
  FogChunk? data;
  bool stale = true;
  OverlayMesh? mesh;
  FogChunk? building;
  SliceJob? job;
  ShapeBuffer? buffer;
}

/// The shader of the fog (see the file).
const String fogMaterialPath = 'assets/fog.fmat';

/// Fog of war on the ground: tiles the player has not explored are darkened, and
/// with fog of war the explored tiles out of sight are dimmed. It is one
/// translucent mesh per chunk of 16 x 16 tiles that follows the terrain, made for
/// the chunks round the view only. Whether anything changed is read from the
/// explored area and the sight function; the chunks are then asked again, a few
/// per frame, and only a chunk whose answer differs gets a new mesh (built in
/// slices, one upload per frame).
class FogLayer implements SceneLayer {
  /// How far beyond the view radius chunks are kept, and the most chunks kept.
  final double margin;
  final int maxChunks;

  /// Time one frame may spend on the fog (microseconds).
  final int budgetMicros;

  FogLayer({this.margin = 6, this.maxChunks = 64, this.budgetMicros = 3000});

  @override
  String get name => 'fog';

  Scene? _scene;
  Material? _material;
  final Map<ChunkKey, _FogEntry> _entries = {};
  FogSignature? _signature;
  final Stopwatch _clock = Stopwatch();

  @override
  Future<void> attach(Scene scene) async {
    _scene = scene;
    try {
      final material = await loadFmatMaterial(fogMaterialPath);
      await material.whenLoaded;
      _material = material..renderOrder = 3;
    } catch (e) {
      // Without the cooked shader the fog only covers the ground.
      debugPrint('Fog material failed, using a plain overlay: $e');
      _material = overlayMaterial(renderOrder: 3);
    }
  }

  @override
  void update(SceneFrame frame) {
    final scene = _scene, material = _material;
    if (scene == null || material == null) return;
    final map = frame.input.map;
    final explored = map.explored;
    final rules = FogQuestions(explored: explored == null || explored.showAll ? null : explored.contains, inSight: map.inSight);
    if (rules.isOff) {
      _clearAll();
      _signature = null;
      return;
    }
    final signature = FogSignature.of(explored, map.inSight);
    if (signature != _signature) {
      _signature = signature;
      for (final e in _entries.values) {
        e.stale = true;
      }
    }

    var wanted = ChunkBook.wanted(frame.center.x.toDouble(), frame.center.y.toDouble(), frame.viewRadius + margin);
    if (wanted.length > maxChunks) wanted = wanted.sublist(0, maxChunks);
    final keep = wanted.toSet();
    for (final k in _entries.keys.toList()) {
      if (!keep.contains(k)) _drop(k);
    }

    final height = groundHeightFn(map.map);
    _clock
      ..reset()
      ..start();
    var uploaded = false;
    for (final key in wanted) {
      final e = _entries.putIfAbsent(key, _FogEntry.new);
      final job = e.job;
      if (job != null) {
        final left = budgetMicros - _clock.elapsedMicroseconds;
        if (job.step(left < 200 ? 200 : left) && !uploaded) {
          _finish(scene, material, e);
          uploaded = true;
        }
      } else if (e.stale) {
        final fresh = FogChunk.compute(key, rules);
        e.stale = false;
        if (e.data != fresh) {
          if (fresh.isClear) {
            e.data = fresh;
            e.mesh?.clear();
          } else {
            e.building = fresh;
            final buffer = e.buffer = ShapeBuffer();
            e.job = SliceJob(fresh.build(buffer, height));
          }
        }
      }
      if (_clock.elapsedMicroseconds >= budgetMicros) break;
    }
  }

  void _finish(Scene scene, Material material, _FogEntry e) {
    (e.mesh ??= OverlayMesh(scene, material)).show(e.buffer!);
    e.data = e.building;
    e.job = null;
    e.buffer = null;
    e.building = null;
  }

  void _drop(ChunkKey key) {
    _entries.remove(key)?.mesh?.clear();
  }

  void _clearAll() {
    for (final e in _entries.values) {
      e.mesh?.clear();
    }
    _entries.clear();
  }

  @override
  void dispose() {
    _clearAll();
    _material = null;
    _scene = null;
    _signature = null;
  }
}
