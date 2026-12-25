import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:game_core/game_core.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../../ui3d/render/event_marks.dart' show RuinMark;
import '../../widgets/explored_area.dart' show ExploredArea;
import '../scene_layer.dart';
import '../terrain/chunk_key.dart';
import '../realistic/scene_debug.dart';
import '../terrain/terrain_height.dart';
import 'plant_clearing.dart';
import 'prop_chunk_book.dart';
import 'prop_placer.dart';
import 'prop_tint.dart';
import 'vegetation_table.dart';

/// Trees, rocks and bushes, drawn with instanced models.
///
/// Props of a chunk are placed once ([PropPlacer]), then drawn with one
/// [InstancedMesh] per model part and chunk. Chunks are built a few per frame
/// (never a whole area in one frame) and freed when the view moves away.
class PropsLayer implements SceneLayer, BusyLayer, AnimatedLayer {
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

  /// The third level, thrown as shadow by the plants of far chunks (geometry only, the materials of the near model).
  final Map<String, List<_Part>> _far2Parts = {};

  /// Chunks whose large plants are drawn with the far models now.
  final Set<ChunkKey> _farChunks = {};

  /// Distance (world units) from the camera to a chunk from which the far models
  /// are used: a tree is then well under a tenth of the view height. At the
  /// closest zoom this lies beyond the view, so nothing seen there changes.
  static const double farDistance = 40;

  /// The placed instances of every built chunk (large and small props apart).
  final Map<ChunkKey, _ChunkProps> _data = {};

  /// Chunks that show their small props (grass, flowers, ...): only those near
  /// the camera. Far away they are too small to see and cost most of the instances.
  final Set<ChunkKey> _detail = {};

  /// The scene nodes: one instanced mesh per kind, model part and far/near state
  /// for a whole group of [groupChunks] x [groupChunks] chunks, not per chunk. The
  /// engine culls single instances, so a big group costs no more to draw but far
  /// fewer draw calls (each call is repeated in every shadow cascade).
  final Map<_GroupId, List<Node>> _groupNodes = {};

  /// Groups whose meshes must be rebuilt (a chunk was built, freed or switched).
  final Set<_GroupId> _dirty = {};

  /// Chunks per side of one group of meshes.
  static const int groupChunks = 3;

  /// Groups rebuilt per frame at most.
  static const int groupsPerFrame = 2;

  /// While the layer builds up the first picture (until it has caught up once), a frame may spend this long on plants,
  /// however many chunks and groups that is: nobody pans in the first second, and the picture should be complete fast.
  static const int startupBudgetMs = 24;

  /// False until the layer has built everything wanted once, with all models loaded.
  bool _settled = false;
  final Stopwatch _work = Stopwatch();

  /// Chunks (Chebyshev distance to the view centre) that get their small props. One ring is all
  /// the view shows at any zoom: the pictures with two rings are the same, but the meshes of
  /// the grass are not culled one by one, so the second ring was drawn without being seen
  /// (at the closest zoom 93 against 54 ms on the M1).
  static const int detailRadius = 1;

  /// The detail radius for a view [viewRadius] tiles wide.
  static int detailRadiusFor(double viewRadius) => SceneDebug.detailRadius ?? detailRadius;

  /// Bushes: the large plants that are thinned when zoomed out (trees keep their number).
  static const Set<String> bushVariants = {'bush_a', 'bush_b', 'bush_c', 'forest_bush'};

  /// The kinds that are trees (what is lowered in front of buildings).
  static const Set<String> treeKinds = {
    'spruce_a', 'spruce_b', 'pine_a', 'spruce_snow', 'oak_a', 'oak_b', 'oak_c', 'birch_a', 'birch_b', //
    'oak_single_a', 'oak_single_b', 'oak_single_c', 'birch_single_a', 'birch_single_b',
  };

  /// The share of the small props and of the bushes that stay at thinning level 0 (close), 1 and
  /// 2 (zoomed far out, where a tuft or a bush is a few pixels and the meadow stays as green).
  static const List<double> smallKeep = [1.0, 0.65, 0.4];
  static const List<double> bushKeep = [1.0, 0.75, 0.55];

  /// View radii (tiles) above which thinning level 1 and 2 start.
  static const List<double> thinLimits = [50, 70];

  /// The thinning level for a view [viewRadius] tiles wide; [was] gives a margin of 8 % so a view
  /// on a limit does not flip back and forth.
  static int thinLevelFor(double viewRadius, {required int was}) {
    var level = 0;
    for (var i = 0; i < thinLimits.length; i++) {
      if (viewRadius > thinLimits[i] * (was > i ? 0.92 : 1.0)) level = i + 1;
    }
    return level;
  }

  /// Whether the plant placed by [placed] stays when only the [fraction] of them is kept. The choice
  /// comes from the position, so the same plants stay every time, and a plant kept at a lower
  /// fraction is also kept at a higher one (zooming out only removes, never swaps).
  static bool keeps(vm.Matrix4 placed, double fraction) {
    if (fraction >= 1) return true;
    final t = placed.getTranslation();
    final s = math.sin(t.x * 12.9898 + t.z * 78.233) * 43758.5453;
    return s - s.floorToDouble() < fraction;
  }

  int _thin = 0;

  /// The plants in front of units are small (see [PlantClearing]); where each plant is drawn, so that it can change its
  /// size without building its group again.
  final PlantClearing _clearing = PlantClearing();
  final Map<vm.Matrix4, List<(InstancedMesh, int, vm.Matrix4)>> _slots = Map.identity();
  final Map<_GroupId, List<vm.Matrix4>> _groupPlants = {};
  double _time = 0;
  Object? _unitsOfMap;

  @override
  bool get animating => _clearing.moving;

  /// Variants that count as small props.
  static const Set<String> smallVariants = {
    'grass_tall',
    'grass_dry',
    'fern',
  };

  /// Number of chunks that currently have small props (for the tests).
  int get detailChunks => _detail.length;

  /// Number of instanced meshes (draw calls per pass) now in the scene (for the readout).
  int get meshCount => _groupNodes.values.fold(0, (n, l) => n + l.length);

  /// Chunks drawn with the far models (for the readout and the tests).
  int get farCount => _farChunks.length;

  /// The distance from which the far models are used (`?fard` replaces it).
  final double farFrom;

  /// The shares of the small plants and of the bushes that are kept, on top of the thinning by zoom.
  final double smallShare;
  final double bushShare;

  /// Whether trees and bushes throw shadows.
  final bool shadows;

  PropsLayer({
    this.table = VegetationTable.standard,
    this.chunksPerFrame = 2,
    int maxChunks = 80,
    this.farFrom = farDistance,
    this.smallShare = 1,
    this.bushShare = 1,
    this.shadows = true,
  }) : _book = PropChunkBook(maxChunks: maxChunks);

  bool _busy = false;

  @override
  bool get busy => _busy || _loading > 0;

  @override
  String get name => 'props';

  /// Number of chunks currently built (for the status page and the tests).
  int get builtChunks => _book.built.length;

  /// Models still loading (the layer works with what has arrived, see [attach]).
  int _loading = 0;

  /// Models loaded at once.
  static const int loadParallel = 4;

  // The model files by name, loaded once for the whole app: a second visit to the map (or a warm-up while the game is
  // still being set up) finds them ready.
  static final Map<String, Future<Node?>> _models = {};

  static Future<Node?> _modelFile(String file) => _models[file] ??= () async {
        try {
          return await loadScene('assets/models/vegetation/$file');
        } catch (_) {
          return null;
        }
      }();

  /// Loads all plant models (near and far) in the background, one after the other with [pause] between two, so the map
  /// finds them ready. Never throws.
  static Future<void> warmUp({VegetationTable table = VegetationTable.standard, Future<void> Function()? pause}) async {
    final files = <String>{
      for (final v in table.variantsById.values) ...[v.file, if (v.farFile != null) v.farFile!, if (v.far2File != null) v.far2File!],
    };
    for (final file in files) {
      await _modelFile(file);
      if (pause != null) await pause();
    }
  }

  @override
  Future<void> attach(Scene scene) async {
    _scene = scene;
    // The layer is ready at once: the model files load in the background, a few at
    // a time, and every chunk is rebuilt with what has arrived (kinds whose model is
    // still missing are simply not drawn yet). Waiting for all ~45 files first kept
    // every tree away for a long time after switching to the map.
    _ready = true;
    final files = {for (final v in table.variantsById.values) v.file}.toList();
    final farFiles = <String, String>{
      for (final v in table.variantsById.values)
        if (v.farFile != null) v.file: v.farFile!,
    };
    final far2Files = <String, String>{
      for (final v in table.variantsById.values)
        if (v.far2File != null) v.file: v.far2File!,
    };
    _loading = files.length + farFiles.length + far2Files.length;
    unawaited(_loadModels(files, farFiles, far2Files));
  }

  Future<void> _loadModels(List<String> files, Map<String, String> farFiles, Map<String, String> far2Files) async {
    var next = 0;
    Future<void> worker() async {
      while (next < files.length) {
        final file = files[next++];
        final root = await _modelFile(file);
        if (_scene == null) return;
        // A model that could not be loaded leaves its kind undrawn.
        if (root != null) _parts[file] = _partsOf(root);
        _loading--;
        if (_loading % 8 == 0) _markAllDirty();
      }
    }

    await Future.wait([for (var i = 0; i < loadParallel; i++) worker()]);
    // The far versions need the near model (same parts, its materials).
    Future<void> loadLevel(Map<String, String> files, Map<String, List<_Part>> into) async {
      final levels = files.entries.toList();
      var nextLevel = 0;
      Future<void> worker() async {
        while (nextLevel < levels.length) {
          final e = levels[nextLevel++];
          try {
            final near = _parts[e.key];
            final root = near == null || _scene == null ? null : await _modelFile(e.value);
            if (_scene == null) return;
            if (near != null && root != null) {
              final parts = <_Part>[];
              for (final node in root.meshNodes) {
                final mesh = node.mesh;
                if (mesh == null) continue;
                final offset = _offsetFromRoot(node);
                for (final primitive in mesh.primitives) {
                  final i = parts.length;
                  if (i >= near.length) break;
                  parts.add(_Part(primitive.geometry, near[i].material, offset));
                }
              }
              // Only used when it has the same parts as the near model.
              if (parts.length == near.length) into[e.key] = parts;
            }
          } catch (_) {
            // The near model is used instead.
          }
          _loading--;
          if (_loading % 8 == 0) _markAllDirty();
        }
      }

      await Future.wait([for (var i = 0; i < loadParallel; i++) worker()]);
    }

    await loadLevel(farFiles, _farParts);
    await loadLevel(far2Files, _far2Parts);
  }

  static List<_Part> _partsOf(Node root) {
    final parts = <_Part>[];
    for (final node in root.meshNodes) {
      final mesh = node.mesh;
      if (mesh == null) continue;
      final offset = _offsetFromRoot(node);
      for (final primitive in mesh.primitives) {
        final material = primitive.material;
        final tint = material is PhysicallyBasedMaterial ? propTints[material.name] : null;
        if (tint != null) {
          final alpha = (material as PhysicallyBasedMaterial).baseColorFactor.w;
          material.baseColorFactor = vm.Vector4(tint.$1, tint.$2, tint.$3, alpha);
        }
        parts.add(_Part(primitive.geometry, material, offset));
      }
    }
    return parts;
  }

  /// A model arrived: every built chunk is drawn again (a few groups per frame).
  void _markAllDirty() {
    for (final key in _data.keys) {
      _dirty.add(_GroupId.of(key, small: false));
      _dirty.add(_GroupId.of(key, small: true));
    }
  }

  Set<Position> _finds = {};

  /// The buildings on the map and how far trees in front of them are lowered (see [PropPlacer.treeScale]).
  Map<Position, double> _screens = {};

  /// Whether a tile has been explored (null: the whole world is shown). Plants of
  /// unexplored tiles are not drawn: they would stand bright above the fog.
  bool Function(int x, int y)? _explored;

  /// What [_explored] last answered, as a stamp of the explored area and, per
  /// built chunk, of its tiles.
  Object? _exploredStamp;
  final Map<ChunkKey, int> _hidden = {};

  /// A number that changes when another of the tiles of [key] is explored
  /// (0 when all of them are, or nothing is hidden).
  static int hiddenStamp(ChunkKey key, bool Function(int x, int y)? explored) {
    if (explored == null) return 0;
    var hidden = 0;
    for (var j = 0; j < ChunkKey.size; j++) {
      for (var i = 0; i < ChunkKey.size; i++) {
        if (!explored(key.cx * ChunkKey.size + i, key.cz * ChunkKey.size + j)) hidden++;
      }
    }
    return hidden;
  }

  /// Whether the plant placed by [placed] stands on an explored tile.
  static bool stands(vm.Matrix4 placed, bool Function(int x, int y)? explored) {
    if (explored == null) return true;
    final t = placed.getTranslation();
    return explored(t.x.round(), t.z.round());
  }

  /// Takes over the explored area of the frame; true when a chunk must be drawn again.
  bool _followExplored(ExploredArea? area) {
    final mask = area?.mask;
    final stamp = area == null || mask == null ? null : (area, area.count, area.minX, area.maxX, area.minY, area.maxY);
    _explored = mask;
    if (stamp == _exploredStamp) return false;
    _exploredStamp = stamp;
    var changed = false;
    for (final key in _data.keys) {
      final hidden = hiddenStamp(key, mask);
      if (_hidden[key] == hidden) continue;
      _hidden[key] = hidden;
      _dirty.add(_GroupId.of(key, small: false));
      _dirty.add(_GroupId.of(key, small: true));
      changed = true;
    }
    return changed;
  }

  @override
  void update(SceneFrame frame) {
    final s = _scene;
    if (!_ready || s == null) return;
    final centre = ChunkKey.of(frame.center.x, frame.center.y);
    final radius = math.min((frame.viewRadius / ChunkKey.size).ceil(), _book.maxRadius);

    for (final key in _book.release(centre, radius)) {
      _data.remove(key);
      _hidden.remove(key);
      _detail.remove(key);
      _dirty.add(_GroupId.of(key, small: false));
      _dirty.add(_GroupId.of(key, small: true));
      _book.markFreed(key);
      _farChunks.remove(key);
    }
    final map = frame.input.map.map;
    // Nothing grows where a building or a find (ruin, sword) stands.
    final finds = {for (final r in frame.input.map.eventMarks?.ruins ?? const <RuinMark>[]) r.at};
    final blocked = {for (final b in frame.input.map.buildings) b.position, ...finds};
    var building = _followExplored(frame.input.map.explored);
    final screens = {
      for (final b in [...frame.input.map.buildings, ...?frame.input.map.enemyBuildings])
        if (b.type != BuildingType.wall)
          b.position: b.type == BuildingType.cityCenter ? PropPlacer.centreSight : PropPlacer.buildingSight,
    };
    // A find or a building appeared or is gone: the chunks around it, if built, are placed again.
    final changed = {
      ...finds.difference(_finds),
      ..._finds.difference(finds),
      for (final p in screens.keys)
        if (screens[p] != _screens[p]) p,
      for (final p in _screens.keys)
        if (!screens.containsKey(p)) p,
    };
    _finds = finds;
    _screens = screens;
    // (the lowered trees stand up to 4 tiles toward +x and +z of a building)
    for (final key in {
      for (final p in changed)
        for (final dx in const [-1, 4])
          for (final dy in const [-1, 4]) ChunkKey.of(p.x + dx, p.y + dy)
    }) {
      if (!_data.containsKey(key)) continue;
      _data[key] = _place(key, map, blocked);
      _dirty.add(_GroupId.of(key, small: false));
      _dirty.add(_GroupId.of(key, small: true));
      building = true;
    }
    final cameraDistance = frame.viewRadius / 1.7;
    _work
      ..reset()
      ..start();
    for (final key in _book.wanted(centre, radius, perFrame: _settled ? chunksPerFrame : 16)) {
      if (_isFarChunk(key, frame, cameraDistance, wasFar: false)) _farChunks.add(key);
      _data[key] = _place(key, map, blocked);
      _hidden[key] = hiddenStamp(key, _explored);
      _dirty.add(_GroupId.of(key, small: false));
      _book.markBuilt(key);
      building = true;
      if (!_settled && _work.elapsedMilliseconds >= startupBudgetMs ~/ 2) break;
    }

    final detail = detailRadiusFor(frame.viewRadius);
    final thin = thinLevelFor(frame.viewRadius, was: _thin);
    if (thin != _thin) {
      // Zoomed out or back in: the groups are built again with fewer or more plants.
      _thin = thin;
      for (final key in _data.keys) {
        _dirty.add(_GroupId.of(key, small: false));
        _dirty.add(_GroupId.of(key, small: true));
      }
      building = true;
    }
    if (_switchFarNear(frame, cameraDistance)) building = true;

    // Small props only near the camera.
    for (final key in _detail.toList()) {
      if (_chebyshev(key, centre) > detail + 1) {
        _detail.remove(key);
        _dirty.add(_GroupId.of(key, small: true));
      }
    }
    if (!SceneDebug.off('nograss')) {
      for (final key in _book.built) {
        if (_detail.contains(key) || _chebyshev(key, centre) > detail) continue;
        _detail.add(key);
        _dirty.add(_GroupId.of(key, small: true));
        building = true;
      }
    }
    _followUnits(frame);
    if (_rebuildGroups(s)) building = true;
    _busy = building;
    if (!_settled && !building && _loading == 0) _settled = true;
  }

  /// The tiles of the units the player sees: own ones, and others only in sight (so that nothing under the fog shows).
  /// Aircraft count too: their models fly lower than the trees are high.
  static Set<Position> unitTiles({
    required Iterable<Unit> units,
    required Iterable<Unit> enemyUnits,
    bool Function(Position p)? inSight,
  }) =>
      {
        for (final u in units) u.position,
        for (final u in enemyUnits)
          if (inSight == null || inSight(u.position)) u.position,
      };

  /// Shrinks the plants in front of units and lets those of the places the units left grow back.
  void _followUnits(SceneFrame frame) {
    _time = frame.time;
    final map = frame.input.map;
    if (!identical(map, _unitsOfMap)) {
      _unitsOfMap = map;
      final changed = _clearing.follow(
        unitTiles(units: map.units, enemyUnits: map.enemyUnits ?? const [], inSight: map.inSight),
        frame.time,
        plantsNear: _plantsNear,
        jump: frame.still,
      );
      _resize(changed.toSet());
    }
    final moving = _clearing.step(frame.time);
    if (moving.isNotEmpty) _resize(moving.toSet());
  }

  /// The chunks that hold plants which a unit on one of [tiles] could cover.
  Set<ChunkKey> _chunksNear(Iterable<Position> tiles) => {
        for (final p in tiles)
          for (final dx in const [-1, 4])
            for (final dy in const [-1, 4]) ChunkKey.of(p.x + dx, p.y + dy)
      };

  Iterable<(double, double)> _plantsNear(Set<Position> tiles) sync* {
    for (final key in _chunksNear(tiles)) {
      for (final list in _data[key]?.all ?? const <List<vm.Matrix4>>[]) {
        for (final m in list) {
          final t = m.getTranslation();
          if (tiles.any((p) => (t.x - p.x - 1).abs() <= 3 && (t.z - p.y - 1).abs() <= 3)) yield (t.x, t.z);
        }
      }
    }
  }

  /// Gives the drawn plants at [places] their size of now.
  void _resize(Set<(double, double)> places) {
    if (places.isEmpty) return;
    final chunks = _chunksNear({for (final p in places) Position(x: p.$1.round() - 1, y: p.$2.round() - 1)});
    for (final key in chunks) {
      for (final list in _data[key]?.all ?? const <List<vm.Matrix4>>[]) {
        for (final m in list) {
          final slots = _slots[m];
          if (slots == null) continue;
          final t = m.getTranslation();
          if (!places.contains((t.x, t.z))) continue;
          final sized = _sized(m);
          for (final (mesh, index, offset) in slots) {
            mesh.setInstanceTransform(index, sized * offset);
          }
        }
      }
    }
  }

  /// How much a tree was already lowered for a building when it was placed.
  final Expando<double> _lowered = Expando<double>();

  /// What is left to scale a plant already lowered to [building] so that a unit's [unit] size holds: the smaller of the
  /// two counts, not both (a tree lowered twice would look like a stump).
  static double extraScale(double building, double unit) => unit >= building ? 1 : unit / building;

  /// The placed rocks: they never go away entirely, as they show what a tile holds (stone, iron).
  final Expando<bool> _rocks = Expando<bool>();

  /// The size a unit leaves the plant or rock [kind] for the factor [unit] of its place.
  static double unitSizeFor(String kind, double unit) =>
      kind.startsWith('rock') ? math.max(unit, PropPlacer.unitScale) : unit;

  /// [placed] at the size the units around leave it.
  vm.Matrix4 _sized(vm.Matrix4 placed) {
    final t = placed.getTranslation();
    var unit = _clearing.factor(t.x, t.z, _time);
    if (_rocks[placed] ?? false) unit = unitSizeFor('rock', unit);
    final f = extraScale(_lowered[placed] ?? 1, unit);
    return f == 1 ? placed : (placed.clone()..scaleByDouble(f, f, f, 1));
  }

  /// Whether a chunk at [distance] tiles from the view centre, seen from a camera
  /// [cameraDistance] away, is far: no better than the far models are visible there.
  /// [wasFar] gives a 12 % margin so a chunk on the border does not flip back and forth.
  static bool isFar(double distance, double cameraDistance, {required bool wasFar, double farFrom = farDistance}) {
    final d = math.sqrt(distance * distance + cameraDistance * cameraDistance);
    final far = SceneDebug.farDistance ?? farFrom;
    return d > (wasFar ? far * 0.88 : far * 1.12);
  }

  /// Switches one chunk per frame whose far/near state changed since it was built.
  bool _switchFarNear(SceneFrame frame, double cameraDistance) {
    for (final key in _book.built) {
      final was = _farChunks.contains(key);
      final far = _isFarChunk(key, frame, cameraDistance, wasFar: was);
      if (far == was) continue;
      if (far) {
        _farChunks.add(key);
      } else {
        _farChunks.remove(key);
      }
      _dirty.add(_GroupId.of(key, small: false));
      return true;
    }
    return false;
  }

  bool _isFarChunk(ChunkKey key, SceneFrame frame, double cameraDistance, {required bool wasFar}) {
    final cx = (key.cx + 0.5) * ChunkKey.size - frame.center.x;
    final cz = (key.cz + 0.5) * ChunkKey.size - frame.center.y;
    return isFar(math.sqrt(cx * cx + cz * cz), cameraDistance, wasFar: wasFar, farFrom: farFrom);
  }

  static int _chebyshev(ChunkKey a, ChunkKey b) => math.max((a.cx - b.cx).abs(), (a.cz - b.cz).abs());

  @override
  void dispose() {
    final s = _scene;
    if (s != null) {
      for (final nodes in _groupNodes.values) {
        for (final node in nodes) {
          s.remove(node);
        }
      }
    }
    _groupNodes.clear();
    _slots.clear();
    _groupPlants.clear();
    _clearing.clear();
    _unitsOfMap = null;
    _data.clear();
    _hidden.clear();
    _exploredStamp = null;
    _detail.clear();
    _dirty.clear();
    _farChunks.clear();
    _parts.clear();
    _scene = null;
    _ready = false;
  }

  /// Places the props of [key] once: the instance transforms per kind, large and
  /// small props apart.
  _ChunkProps _place(ChunkKey key, TileMap map, Set<Position> blocked) {
    final out = _ChunkProps();
    for (final p in PropPlacer.place(map, key, table, blocked: blocked)) {
      final y = TerrainHeight.at(map, p.x, p.z);
      final tall = treeKinds.contains(p.kind);
      final lowered = tall ? PropPlacer.treeScale(p.x, p.z, _screens) : 1.0;
      final placed = vm.Matrix4.compose(
        vm.Vector3(p.x, y, p.z),
        vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), p.yawRadians),
        vm.Vector3.all(p.scale * lowered),
      );
      if (lowered != 1) _lowered[placed] = lowered;
      if (p.kind.startsWith('rock')) _rocks[placed] = true;
      final target = smallVariants.contains(p.kind) ? out.small : out.large;
      target.putIfAbsent(p.kind, () => []).add(placed);
    }
    return out;
  }

  /// Rebuilds the meshes of up to [groupsPerFrame] dirty groups; true if any.
  bool _rebuildGroups(Scene scene) {
    if (_dirty.isEmpty) return false;
    for (final id in _dirty.take(_settled ? groupsPerFrame : 64).toList()) {
      if (!_settled && _work.elapsedMilliseconds >= startupBudgetMs) break;
      _dirty.remove(id);
      for (final node in _groupNodes.remove(id) ?? const <Node>[]) {
        scene.remove(node);
      }
      for (final m in _groupPlants.remove(id) ?? const <vm.Matrix4>[]) {
        _slots.remove(m);
      }
      final nodes = _buildGroup(scene, id);
      if (nodes.isNotEmpty) _groupNodes[id] = nodes;
    }
    return true;
  }

  /// One instanced mesh per kind, far/near state and model part over all chunks of [id].
  List<Node> _buildGroup(Scene scene, _GroupId id) {
    if (!id.small && SceneDebug.off('notrees')) return const [];
    // (kind, far) -> transforms of all member chunks
    final instances = <(String, bool), List<vm.Matrix4>>{};
    for (var dz = 0; dz < groupChunks; dz++) {
      for (var dx = 0; dx < groupChunks; dx++) {
        final key = ChunkKey(id.gx * groupChunks + dx, id.gz * groupChunks + dz);
        final data = _data[key];
        if (data == null) continue;
        if (id.small && !_detail.contains(key)) continue;
        final far = !id.small && _farChunks.contains(key);
        for (final e in (id.small ? data.small : data.large).entries) {
          final keep = id.small
              ? smallKeep[_thin] * smallShare
              : (bushVariants.contains(e.key) ? bushKeep[_thin] * bushShare : 1.0);
          final shown = keep >= 1 ? e.value : e.value.where((m) => keeps(m, keep));
          final explored = _explored;
          instances.putIfAbsent((e.key, far), () => []).addAll(explored == null ? shown : shown.where((m) => stands(m, explored)));
        }
      }
    }
    final nodes = <Node>[];
    for (final entry in instances.entries) {
      final (kind, far) = entry.key;
      final variant = table.variantsById[kind]!;
      final parts = (far ? _farParts[variant.file] : null) ?? _parts[variant.file] ?? const <_Part>[];
      // Plants of near chunks throw their shadow with the far model, those of far chunks with the third level.
      final proxies = id.small || !shadows ? null : (far ? (SceneDebug.off('nofar2') ? null : _far2Parts[variant.file]) : _farParts[variant.file]);
      final useProxy = proxies != null && proxies.length == parts.length;
      // Worked out once per plant: every part and the shadow proxy are drawn at the same size.
      final sized = [for (final placed in entry.value) _sized(placed)];
      for (var i = 0; i < parts.length; i++) {
        final part = parts[i];
        // Culling checks every instance in the Dart code each frame (and once more per shadow
        // pass); for tens of thousands of grass tufts that costs more than the graphics card
        // needs to draw them, so only the big plants are culled one by one.
        final mesh = InstancedMesh(geometry: part.geometry, material: part.material, cullInstances: !id.small);
        for (var n = 0; n < sized.length; n++) {
          final index = mesh.addInstance(sized[n] * part.offset);
          _slot(id, entry.value[n], mesh, index, part.offset);
        }
        // The plants of a group never move once placed (a changed group is built again; only those in front of a unit
        // change their size, which tells the engine), so the engine keeps their shadow tiles between frames instead of
        // drawing them into every cascade.
        final node = Node(name: 'props ${id.gx},${id.gz} $kind')
          ..addComponent(InstancedMeshComponent(mesh))
          ..shadowStatic = SceneDebug.staticShadows;
        // The shadow of a tuft of grass or a flower is not seen, but thousands of
        // them would be drawn again into every shadow cascade. Near trees and bushes
        // throw their shadow with the simple far model instead (below): the shadow
        // passes (one per cascade) then draw a fraction of the triangles.
        if (id.small || useProxy || !shadows) node.shadowCastingMode = ShadowCastingMode.off;
        scene.add(node);
        nodes.add(node);
        if (useProxy) {
          final proxyMesh = InstancedMesh(geometry: proxies[i].geometry, material: part.material, cullInstances: true);
          for (var n = 0; n < sized.length; n++) {
            final index = proxyMesh.addInstance(sized[n] * proxies[i].offset);
            _slot(id, entry.value[n], proxyMesh, index, proxies[i].offset);
          }
          final proxy = Node(name: 'props shadow ${id.gx},${id.gz} $kind')
            ..addComponent(InstancedMeshComponent(proxyMesh))
            ..shadowCastingMode = ShadowCastingMode.shadowsOnly
            ..shadowStatic = SceneDebug.staticShadows;
          scene.add(proxy);
          nodes.add(proxy);
        }
      }
    }
    return nodes;
  }

  void _slot(_GroupId id, vm.Matrix4 placed, InstancedMesh mesh, int index, vm.Matrix4 offset) {
    (_slots[placed] ??= () {
      (_groupPlants[id] ??= []).add(placed);
      return <(InstancedMesh, int, vm.Matrix4)>[];
    }())
        .add((mesh, index, offset));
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

/// The placed instance transforms of one chunk, per kind.
class _ChunkProps {
  final Map<String, List<vm.Matrix4>> large = {};
  final Map<String, List<vm.Matrix4>> small = {};

  /// Every placed plant, large and small: grass and ferns would cover a unit's ring too.
  Iterable<List<vm.Matrix4>> get all => large.values.followedBy(small.values);
}

/// One group of chunks that share their meshes (large or small props).
class _GroupId {
  final int gx;
  final int gz;
  final bool small;

  const _GroupId(this.gx, this.gz, this.small);

  factory _GroupId.of(ChunkKey key, {required bool small}) =>
      _GroupId(_floorDiv(key.cx, PropsLayer.groupChunks), _floorDiv(key.cz, PropsLayer.groupChunks), small);

  static int _floorDiv(int v, int d) => (v / d).floor();

  @override
  bool operator ==(Object other) => other is _GroupId && other.gx == gx && other.gz == gz && other.small == small;

  @override
  int get hashCode => Object.hash(gx, gz, small);
}
