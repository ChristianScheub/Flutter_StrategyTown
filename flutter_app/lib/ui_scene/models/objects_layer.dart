import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:flutter_scene/scene.dart';
import 'package:game_core/game_core.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../../ui3d/render/scene_painter.dart' show OwnerColors;
import '../../ui3d/theme/ui3d_theme.dart';
import '../scene_layer.dart';
import '../terrain/terrain_height.dart';
import 'model_library.dart';
import 'model_manifest.dart';
import 'objects/animation_rig.dart';
import 'objects/objects_plan.dart';
import 'owner_tint.dart';

/// What [ObjectsLayer] needs from the model table: the model for a kind and
/// tier (the lookup falls back to lower tiers). `ModelTable` is adapted to it by
/// the integrator.
abstract interface class ModelLookup {
  ModelEntry? lookup(String kind, {int? era, int tier});
}

/// Buildings and units of the realistic map. Buildings are models from the
/// [ModelLibrary] (a grey block where a kind has none); units are simple
/// placeholders until unit models exist. The pure decisions (what is shown, what
/// is created or removed, how units glide) are in `objects/objects_plan.dart`.
class ObjectsLayer implements SceneLayer, BusyLayer {
  final ModelLibrary library;
  final ModelLookup table;

  /// How many building models may be loading at once, and how many objects may
  /// be started in one frame.
  final int maxPending;
  final int perFrame;

  ObjectsLayer({required this.library, required this.table, this.maxPending = 3, this.perFrame = 3});

  static const _placeholderKey = '#block';

  Scene? _scene;
  bool _disposed = false;

  // What is shown now: id -> key (model id, colour, dimmed) and the node.
  final Map<String, String> _bKeys = {};
  final Map<String, Node> _bNodes = {};
  final Map<String, String> _uKeys = {};
  final Map<String, Node> _uNodes = {};
  final Set<String> _pending = {};

  @override
  bool get busy => _pending.isNotEmpty;

  /// Number of drawn parts (one draw call each, again per shadow cascade) of all
  /// buildings and units now in the scene, and how many objects that is (for the readout).
  int get partCount =>
      _batches.length + [..._bNodes.values, ..._uNodes.values].fold(0, (n, node) => n + node.meshNodes.fold(0, (m, x) => m + (x.mesh?.primitives.length ?? 0)));
  int get objectCount => _bNodes.length + _uNodes.length;
  final Map<String, (double, double, double)> _uLast = {};

  // Animated parts of the shown models (only objects with moving parts).
  final Map<String, AnimationRig> _bAnim = {};
  final Map<String, AnimationRig> _uAnim = {};

  // Still models are drawn through shared instanced meshes: all parts with the
  // same geometry and material (all farms of one owner, say) are one draw call.
  final Map<(Geometry, Material), _Batch> _batches = {};
  final Map<String, List<_Placed>> _bBatched = {};
  final Map<String, List<_Placed>> _uBatched = {};

  // What is wanted (from the last selection).
  Map<String, BuildingView> _bViews = {};
  Map<String, UnitView> _uViews = {};
  Map<String, String> _bWanted = {};
  Map<String, String> _uWanted = {};
  Map<String, ModelEntry?> _uEntries = {};
  final Set<String> _uModelled = {};
  Map<String, ModelEntry?> _bEntries = {};
  Map<String, Color> _colors = {};
  Map<String, math.Point<int>> _bPos = {};
  Map<String, math.Point<int>> _uPos = {};
  Map<String, (int, int)> _slots = {};

  Object? _lastMap;
  Position? _lastCenter;
  double _lastRadius = -1;

  final UnitMotion _motion = UnitMotion();
  final Map<String, ModelEntry?> _lookups = {};

  // Shared placeholder resources.
  CuboidGeometry? _block;
  CapsuleGeometry? _body;
  PhysicallyBasedMaterial? _blockMaterial;
  final Map<int, PhysicallyBasedMaterial> _unitMaterials = {};
  final OwnerTint _ownerTint = OwnerTint();
  Node? _ringUnit, _ringBuilding;

  /// A flat ring in the owner's colour under every unit (one for a whole crowd), so
  /// units stay easy to find between trees and bushes.
  final Map<String, Node> _teamRings = {};
  final Map<int, UnlitMaterial> _teamRingMaterials = {};
  RingGeometry? _teamRingGeometry;
  static const double _teamRingMid = 0.18;

  @override
  String get name => 'objects';

  @override
  Future<void> attach(Scene scene) async {
    _scene = scene;
    final geometry = RingGeometry(innerRadius: 0.38, outerRadius: 0.5);
    final ring = UnlitMaterial()..setBaseColor(Rgba.fromArgb32(Ui3dTheme.selection.toARGB32()));
    _ringUnit = Node(mesh: Mesh(geometry, ring))
      ..visible = false
      ..shadowCastingMode = ShadowCastingMode.off;
    _ringBuilding = Node(mesh: Mesh(geometry, ring))
      ..visible = false
      ..shadowCastingMode = ShadowCastingMode.off;
    scene.add(_ringUnit!);
    scene.add(_ringBuilding!);
  }

  @override
  void update(SceneFrame frame) {
    final scene = _scene;
    if (scene == null || _disposed) return;
    final map = frame.input.map;
    final time = frame.time;
    _updateUnitShadows(frame.viewRadius / 1.7, _uNodes.values);
    if (!identical(map, _lastMap) || frame.center != _lastCenter || frame.viewRadius != _lastRadius) {
      _lastMap = map;
      _lastCenter = frame.center;
      _lastRadius = frame.viewRadius;
      _select(frame);
    }
    for (final u in _uViews.values) {
      _motion.observe(u.id, u.x, u.y, time);
    }

    final center = math.Point(frame.center.x, frame.center.y);
    final tiles = map.map;

    // Buildings: remove what is gone, start a few new ones.
    final b = reconcile(
      current: _bKeys,
      wanted: _bWanted,
      positions: _bPos,
      center: center,
      budget: math.min(perFrame, maxPending - _pending.length),
      pending: _pending,
    );
    for (final id in b.remove) {
      _bKeys.remove(id);
      _bAnim.remove(id);
      _unbatch(scene, _bBatched.remove(id));
      final n = _bNodes.remove(id);
      if (n != null) scene.remove(n);
    }
    for (final id in b.create) {
      _createBuilding(scene, tiles, id);
    }

    // Units: cheap, built at once but still only a few per frame.
    final u = reconcile(
      current: _uKeys,
      wanted: _uWanted,
      positions: _uPos,
      center: center,
      budget: perFrame * 3,
    );
    for (final id in u.remove) {
      _uKeys.remove(id);
      _uLast.remove(id);
      _uAnim.remove(id);
      _uModelled.remove(id);
      _unbatch(scene, _uBatched.remove(id));
      final n = _uNodes.remove(id);
      if (n != null) scene.remove(n);
      final r = _teamRings.remove(id);
      if (r != null) scene.remove(r);
    }
    for (final id in u.create) {
      final v = _uViews[id];
      if (v == null) continue;
      final node = _unitNode(_colors[id]!);
      _uNodes[id] = node;
      _uKeys[id] = _uWanted[id]!;
      scene.add(node);
      _addTeamRing(scene, id, _colors[id]!);
      final entry = _uEntries[id];
      if (entry != null) _loadUnitModel(id, node, entry, _uWanted[id]!);
    }
    _placeUnits(tiles, time);
    _placeRings(tiles, time, map.selectedUnitId, map.selectedBuildingId);
    // Only shown objects with moving parts are in these maps; the rest cost nothing.
    for (final r in _bAnim.values) {
      r.apply(time);
    }
    for (final r in _uAnim.values) {
      r.apply(time);
    }
  }

  void _select(SceneFrame frame) {
    final map = frame.input.map;
    final sel = ObjectsSelection.select(
      // Walls are drawn by the walls layer.
      buildings: map.buildings.where((b) => b.type != BuildingType.wall),
      enemyBuildings: (map.enemyBuildings ?? const <Building>[]).where((b) => b.type != BuildingType.wall),
      units: map.units,
      enemyUnits: map.enemyUnits ?? const [],
      center: frame.center,
      radius: frame.viewRadius,
      inSight: map.inSight,
      explored: map.explored == null ? null : (p) => map.explored!.contains(p),
    );
    final owners = OwnerColors.of({
      for (final b in map.enemyBuildings ?? const <Building>[]) b.ownerID,
      for (final u in map.enemyUnits ?? const <Unit>[]) u.ownerID,
    });
    _colors = {};
    _bViews = {for (final v in sel.buildings) v.id: v};
    _uViews = {for (final v in sel.units) v.id: v};
    _bWanted = {};
    _bEntries = {};
    for (final v in sel.buildings) {
      final tier = tierForLevel(v.level);
      final entry = _lookups.putIfAbsent('${v.kind}#$tier', () => table.lookup(v.kind, tier: tier));
      final color = owners.of(v.ownerId, own: v.own);
      _colors[v.id] = color;
      _bEntries[v.id] = entry;
      _bWanted[v.id] = '${entry?.id ?? _placeholderKey}|${color.toARGB32()}|${v.dimmed}';
    }
    _uWanted = {};
    _uEntries = {};
    for (final v in sel.units) {
      final color = owners.of(v.ownerId, own: v.own);
      final entry = _lookups.putIfAbsent('${v.kind}#unit', () => table.lookup(v.kind));
      _colors[v.id] = color;
      _uEntries[v.id] = entry;
      _uWanted[v.id] = '${entry?.id ?? _placeholderKey}|${color.toARGB32()}|${v.dimmed}';
    }
    _bPos = {for (final v in sel.buildings) v.id: math.Point(v.x, v.y)};
    _uPos = {for (final v in sel.units) v.id: math.Point(v.x, v.y)};
    _slots = stackSlots(sel.units);
    _motion.retain(_uViews.keys.toSet());
  }

  Future<void> _createBuilding(Scene scene, TileMap tiles, String id) async {
    final view = _bViews[id];
    final key = _bWanted[id];
    if (view == null || key == null) return;
    final entry = _bEntries[id];
    _pending.add(id);
    Node? model;
    try {
      if (entry != null) model = await library.instantiate(entry.id);
    } catch (_) {
      model = null;
    }
    _pending.remove(id);
    // Gone, changed or the layer is disposed while it loaded: drop the result;
    // the next frame decides again.
    if (_disposed || _bWanted[id] != key) return;
    final root = Node();
    final color = _tone(_colors[id]!, view.dimmed);
    if (model == null) {
      root.add(_blockNode(color));
    } else {
      _tint(model, entry?.ownerMaterial, color);
      final rig = entry == null
          ? null
          : AnimationRig.attach(objectId: id, modelId: entry.id, model: model);
      if (rig != null) {
        // Moving parts: this one is drawn as its own node.
        root.add(model);
        _bAnim[id] = rig;
      }
    }
    final y = TerrainHeight.at(tiles, view.x.toDouble(), view.y.toDouble());
    root.position = vm.Vector3(view.x.toDouble(), y, view.y.toDouble());
    if (model != null && root.children.isEmpty) {
      // Still model: its parts join the shared instanced meshes.
      _bBatched[id] = _batch(scene, id, model, root.position, unit: false);
    }
    // The old node of this id (if its key changed) was removed before.
    scene.add(root);
    _bNodes[id] = root;
    _bKeys[id] = key;
  }

  Node _blockNode(Rgba color) {
    _block ??= CuboidGeometry(vm.Vector3(0.5, 0.5, 0.5));
    _blockMaterial ??= PhysicallyBasedMaterial()
      ..roughnessFactor = 0.9
      ..metallicFactor = 0
      ..setBaseColor(const Rgba(0.55, 0.55, 0.55));
    return Node(mesh: Mesh(_block!, _blockMaterial!))..position = vm.Vector3(0, 0.25, 0);
  }

  /// Replaces the placeholder of a unit by its model once the model is loaded.
  Future<void> _loadUnitModel(String id, Node root, ModelEntry entry, String key) async {
    Node? model;
    try {
      model = await library.instantiate(entry.id);
    } catch (_) {
      model = null;
    }
    if (model == null || _disposed || _uWanted[id] != key || _uNodes[id] != root) return;
    for (final c in List<Node>.of(root.children)) {
      root.remove(c);
    }
    _tint(model, entry.ownerMaterial, _tone(_colors[id]!, _uViews[id]?.dimmed ?? false));
    final rig = AnimationRig.attach(objectId: id, modelId: entry.id, model: model);
    if (rig != null) {
      _setShadows(model, _unitShadows);
      root.add(model);
      _uAnim[id] = rig;
    } else {
      final scene = _scene;
      if (scene == null) return;
      _uBatched[id] = _batch(scene, id, model, root.position, unit: true);
    }
    _uModelled.add(id);
  }

  /// Adds the parts of [model] (placed at [position]) to the shared batches.
  List<_Placed> _batch(Scene scene, String id, Node model, vm.Vector3 position, {required bool unit}) {
    final placed = <_Placed>[];
    var n = 0;
    for (final node in model.meshNodes) {
      final mesh = node.mesh;
      if (mesh == null) continue;
      final offset = _offsetFromRoot(node);
      for (final primitive in mesh.primitives) {
        final batch = _batches.putIfAbsent((primitive.geometry, primitive.material), () {
          final instanced = InstancedMesh(geometry: primitive.geometry, material: primitive.material, cullInstances: true);
          final batchNode = Node(name: 'objects')..addComponent(InstancedMeshComponent(instanced));
          batchNode.shadowCastingMode = unit && !_unitShadows ? ShadowCastingMode.off : ShadowCastingMode.on;
          scene.add(batchNode);
          return _Batch(instanced, batchNode, unit);
        });
        final slot = '$id#${n++}';
        batch.index[slot] = batch.mesh.addInstance(vm.Matrix4.translation(position) * offset);
        placed.add(_Placed(batch, slot, offset, (primitive.geometry, primitive.material)));
      }
    }
    return placed;
  }

  void _moveBatched(String id, List<_Placed> parts, vm.Vector3 position) {
    final base = vm.Matrix4.translation(position);
    for (final p in parts) {
      final i = p.batch.index[p.slot];
      if (i != null) p.batch.mesh.setInstanceTransform(i, base * p.offset);
    }
  }

  void _unbatch(Scene scene, List<_Placed>? parts) {
    if (parts == null) return;
    for (final p in parts) {
      final batch = p.batch;
      final i = batch.index.remove(p.slot);
      if (i == null) continue;
      batch.mesh.removeInstanceAt(i);
      for (final e in batch.index.entries.toList()) {
        if (e.value > i) batch.index[e.key] = e.value - 1;
      }
      if (batch.index.isEmpty) {
        scene.remove(batch.node);
        _batches.remove(p.key);
      }
    }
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

  /// Whether units cast shadows: not when zoomed out, where a unit is a few pixels
  /// and each one would be drawn again (all its parts) into every shadow cascade.
  bool _unitShadows = true;

  /// Camera distance beyond which units cast no shadow (back at 10 % less).
  static const double unitShadowDistance = 30;

  /// Whether units cast shadows at [cameraDistance], given the state [was].
  static bool unitShadowsAt(double cameraDistance, {required bool was}) =>
      cameraDistance <= (was ? unitShadowDistance * 1.1 : unitShadowDistance);

  void _updateUnitShadows(double cameraDistance, Iterable<Node> units) {
    final on = unitShadowsAt(cameraDistance, was: _unitShadows);
    if (on == _unitShadows) return;
    _unitShadows = on;
    for (final n in units) {
      _setShadows(n, on);
    }
    for (final b in _batches.values) {
      if (b.unit) b.node.shadowCastingMode = on ? ShadowCastingMode.on : ShadowCastingMode.off;
    }
  }

  static void _setShadows(Node node, bool on) {
    for (final n in node.meshNodes) {
      n.shadowCastingMode = on ? ShadowCastingMode.on : ShadowCastingMode.off;
    }
  }

  void _addTeamRing(Scene scene, String id, Color own) {
    _teamRingGeometry ??= RingGeometry(innerRadius: 0.14, outerRadius: 0.22);
    final material = _teamRingMaterials.putIfAbsent(
      own.toARGB32(),
      () => UnlitMaterial()..setBaseColor(Rgba.fromArgb32(own.toARGB32())),
    );
    final ring = Node(mesh: Mesh(_teamRingGeometry!, material))..shadowCastingMode = ShadowCastingMode.off;
    _teamRings[id] = ring;
    scene.add(ring);
  }

  Node _unitNode(Color own) {
    _body ??= CapsuleGeometry(radius: 0.125, height: 0.25, radialSegments: 12, capRings: 4);
    final material = _unitMaterials.putIfAbsent(
      own.toARGB32(),
      () => PhysicallyBasedMaterial()
        ..roughnessFactor = 0.7
        ..metallicFactor = 0
        ..setBaseColor(Rgba.fromArgb32(own.toARGB32())),
    );
    final root = Node();
    root.add(Node(mesh: Mesh(_body!, material))..position = vm.Vector3(0, 0.25, 0));
    return root;
  }

  /// Moves every unit to where it is drawn now (its glide, plus its share of a
  /// shared tile). Writes a node only when its place changed.
  void _placeUnits(TileMap tiles, double time) {
    for (final e in _uNodes.entries) {
      final v = _uViews[e.key];
      if (v == null) continue;
      final p = _motion.position(e.key, time);
      final slot = _slots[e.key] ?? (0, 1);
      final offsets = spreadOffsets(slot.$2);
      final off = offsets[slot.$1];
      final x = p.x + off.x, z = p.y + off.y;
      var y = TerrainHeight.at(tiles, x, z);
      _placeTeamRing(e.key, v, slot, p.x, p.y, x, y, z, tiles);
      if (v.isNaval && y < TerrainHeight.waterLevel) y = TerrainHeight.waterLevel;
      if (v.isAir) y += _uModelled.contains(e.key) ? 0.1 : 0.8;
      final last = _uLast[e.key];
      if (last != null && last.$1 == x && last.$2 == y && last.$3 == z) continue;
      _uLast[e.key] = (x, y, z);
      e.value.position = vm.Vector3(x, y, z);
      final parts = _uBatched[e.key];
      if (parts != null) _moveBatched(e.key, parts, e.value.position);
    }
  }

  /// One ring per unit when few share a tile; for a crowd one ring around the
  /// whole formation (on its first unit). Air units have none.
  void _placeTeamRing(String id, UnitView v, (int, int) slot, double cx, double cz, double x, double y, double z, TileMap tiles) {
    final ring = _teamRings[id];
    if (ring == null) return;
    final crowd = slot.$2 > 4;
    if (v.isAir || (crowd && slot.$1 != 0)) {
      ring.visible = false;
      return;
    }
    ring.visible = true;
    if (!crowd) {
      ring.scale = vm.Vector3.all(1);
      ring.position = vm.Vector3(x, y + 0.02, z);
    } else {
      final r = crowdRadius(slot.$2);
      ring.scale = vm.Vector3.all(r / _teamRingMid);
      ring.position = vm.Vector3(cx, TerrainHeight.at(tiles, cx, cz) + 0.02, cz);
    }
  }

  void _placeRings(TileMap tiles, double time, String? unitId, String? buildingId) {
    final unit = _ringUnit, building = _ringBuilding;
    if (unit == null || building == null) return;
    final un = unitId == null ? null : _uNodes[unitId];
    if (un != null) {
      final p = un.position;
      unit.position = vm.Vector3(p.x, p.y + 0.03, p.z);
      unit.visible = true;
    } else {
      unit.visible = false;
    }
    final bn = buildingId == null ? null : _bNodes[buildingId];
    if (bn != null) {
      final p = bn.position;
      building.position = vm.Vector3(p.x, p.y + 0.03, p.z);
      building.scale = vm.Vector3.all(1.3);
      building.visible = true;
    } else {
      building.visible = false;
    }
  }

  Rgba _tone(Color c, bool dimmed) => OwnerTint.tone(c, dimmed);

  void _tint(Node root, String? materialName, Rgba color) => _ownerTint.apply(root, materialName, color);

  @override
  void dispose() {
    _disposed = true;
    final scene = _scene;
    if (scene != null) {
      for (final n in [..._bNodes.values, ..._uNodes.values, ..._teamRings.values, ?_ringUnit, ?_ringBuilding]) {
        scene.remove(n);
      }
    }
    if (scene != null) {
      for (final b in _batches.values) {
        scene.remove(b.node);
      }
    }
    _batches.clear();
    _bBatched.clear();
    _uBatched.clear();
    _bNodes.clear();
    _uNodes.clear();
    _teamRings.clear();
    _teamRingMaterials.clear();
    _teamRingGeometry = null;
    _bAnim.clear();
    _uAnim.clear();
    _bKeys.clear();
    _uKeys.clear();
    _pending.clear();
    _uLast.clear();
    _unitMaterials.clear();
    _ownerTint.clear();
    _lookups.clear();
    _bViews = {};
    _uViews = {};
    _bWanted = {};
    _uWanted = {};
    _uEntries = {};
    _uModelled.clear();
    _block = null;
    _body = null;
    _blockMaterial = null;
    _scene = null;
  }
}

/// One shared instanced mesh for a geometry and material, with the slot of each instance.
class _Batch {
  final InstancedMesh mesh;
  final Node node;
  final bool unit;
  final Map<String, int> index = {};

  _Batch(this.mesh, this.node, this.unit);
}

/// A part of one object inside a [_Batch].
class _Placed {
  final _Batch batch;
  final String slot;
  final vm.Matrix4 offset;
  final (Geometry, Material) key;

  _Placed(this.batch, this.slot, this.offset, this.key);
}
