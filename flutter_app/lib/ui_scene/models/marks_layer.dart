import 'package:flutter_scene/scene.dart';
import 'package:game_core/game_core.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../../ui3d/render/event_marks.dart' show RuinMark;
import '../scene_layer.dart';
import '../terrain/terrain_height.dart';
import 'instance_batches.dart';
import 'model_library.dart';
import 'objects_layer.dart' show ModelLookup;

/// A thing on a tile that is neither a building nor a unit: a sea mine, a ruin
/// or the magic sword. [kind] is the manifest kind of its model.
typedef MapThing = ({String kind, Position at});

/// The things to show within [radius] tiles of [center]: the sea mines the player
/// sees and the finds it knows of. The key says what stands where, so a changed
/// thing is built again.
Map<String, MapThing> mapThings(
    {required Iterable<Position> mines, required Iterable<RuinMark> ruins, required Position center, required double radius}) {
  final out = <String, MapThing>{};
  void add(String kind, Position p) {
    if ((p.x - center.x).abs() > radius || (p.y - center.y).abs() > radius) return;
    out['$kind:${p.x},${p.y}'] = (kind: kind, at: p);
  }

  for (final p in mines) {
    add('seaMine', p);
  }
  for (final r in ruins) {
    add(r.sword ? 'magicSword' : 'ruin', r.at);
  }
  return out;
}

/// Sea mines, ruins and the magic sword of the realistic map, as still models
/// from the [ModelLibrary] (kinds `seaMine`, `ruin`, `magicSword`). The tiles of
/// the finds are tinted and outlined by the event marks overlay.
class MarksLayer implements SceneLayer, BusyLayer {
  final ModelLibrary library;
  final ModelLookup table;

  MarksLayer({required this.library, required this.table});

  Scene? _scene;
  bool _disposed = false;
  final InstanceBatches _batches = InstanceBatches();
  final Map<String, List<BatchedPart>> _shown = {};
  final Set<String> _pending = {};
  Map<String, MapThing> _wanted = {};

  Object? _lastMap;
  Position? _lastCenter;
  double _lastRadius = -1;

  @override
  String get name => 'marks';

  @override
  bool get busy => _pending.isNotEmpty;

  @override
  Future<void> attach(Scene scene) async {
    _scene = scene;
  }

  @override
  void update(SceneFrame frame) {
    final scene = _scene;
    if (scene == null || _disposed) return;
    final map = frame.input.map;
    if (identical(map, _lastMap) && frame.center == _lastCenter && frame.viewRadius == _lastRadius) return;
    _lastMap = map;
    _lastCenter = frame.center;
    _lastRadius = frame.viewRadius;
    _wanted = mapThings(
        mines: map.mines, ruins: map.eventMarks?.ruins ?? const [], center: frame.center, radius: frame.viewRadius);
    for (final key in _shown.keys.toList()) {
      if (!_wanted.containsKey(key)) _batches.remove(scene, _shown.remove(key));
    }
    for (final e in _wanted.entries) {
      if (!_shown.containsKey(e.key) && !_pending.contains(e.key)) _add(scene, map.map, e.key, e.value);
    }
  }

  Future<void> _add(Scene scene, TileMap tiles, String key, MapThing thing) async {
    final entry = table.lookup(thing.kind);
    if (entry == null) return;
    _pending.add(key);
    Node? model;
    try {
      model = await library.instantiate(entry.id);
    } catch (_) {
      model = null;
    }
    _pending.remove(key);
    if (model == null || _disposed || !_wanted.containsKey(key) || _shown.containsKey(key)) return;
    final x = thing.at.x.toDouble(), z = thing.at.y.toDouble();
    var y = TerrainHeight.at(tiles, x, z);
    // A mine floats: its model has the water line at its origin.
    if (thing.kind == 'seaMine' && y < TerrainHeight.waterLevel) y = TerrainHeight.waterLevel;
    _shown[key] = _batches.add(scene, key, model, vm.Vector3(x, y, z));
  }

  @override
  void dispose() {
    _disposed = true;
    _batches.clear(_scene);
    _shown.clear();
    _pending.clear();
    _wanted = {};
    _scene = null;
  }
}
