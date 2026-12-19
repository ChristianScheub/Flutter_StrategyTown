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
class ObjectsLayer implements SceneLayer {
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
  final Map<String, (double, double, double)> _uLast = {};

  // Animated parts of the shown models (only objects with moving parts).
  final Map<String, AnimationRig> _bAnim = {};
  final Map<String, AnimationRig> _uAnim = {};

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
  final Map<Material, Map<int, PhysicallyBasedMaterial>> _tinted = {};
  Node? _ringUnit, _ringBuilding;

  @override
  String get name => 'objects';

  @override
  Future<void> attach(Scene scene) async {
    _scene = scene;
    final geometry = RingGeometry(innerRadius: 0.38, outerRadius: 0.5);
    final ring = UnlitMaterial()..setBaseColor(Rgba.fromArgb32(Ui3dTheme.selection.toARGB32()));
    _ringUnit = Node(mesh: Mesh(geometry, ring))..visible = false;
    _ringBuilding = Node(mesh: Mesh(geometry, ring))..visible = false;
    scene.add(_ringUnit!);
    scene.add(_ringBuilding!);
  }

  @override
  void update(SceneFrame frame) {
    final scene = _scene;
    if (scene == null || _disposed) return;
    final map = frame.input.map;
    final time = frame.time;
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
      final n = _uNodes.remove(id);
      if (n != null) scene.remove(n);
    }
    for (final id in u.create) {
      final v = _uViews[id];
      if (v == null) continue;
      final node = _unitNode(_colors[id]!);
      _uNodes[id] = node;
      _uKeys[id] = _uWanted[id]!;
      scene.add(node);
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
      buildings: map.buildings,
      enemyBuildings: map.enemyBuildings ?? const [],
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
      root.add(model);
      final rig = entry == null
          ? null
          : AnimationRig.attach(objectId: id, modelId: entry.id, model: model);
      if (rig != null) _bAnim[id] = rig;
    }
    final y = TerrainHeight.at(tiles, view.x.toDouble(), view.y.toDouble());
    root.position = vm.Vector3(view.x.toDouble(), y, view.y.toDouble());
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
    root.add(model);
    _uModelled.add(id);
    final rig = AnimationRig.attach(objectId: id, modelId: entry.id, model: model);
    if (rig != null) _uAnim[id] = rig;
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
      final off = spreadOffsets(slot.$2)[slot.$1];
      final x = p.x + off.x, z = p.y + off.y;
      var y = TerrainHeight.at(tiles, x, z);
      if (v.isNaval && y < TerrainHeight.waterLevel) y = TerrainHeight.waterLevel;
      if (v.isAir) y += _uModelled.contains(e.key) ? 0.1 : 0.8;
      final last = _uLast[e.key];
      if (last != null && last.$1 == x && last.$2 == y && last.$3 == z) continue;
      _uLast[e.key] = (x, y, z);
      e.value.position = vm.Vector3(x, y, z);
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

  /// The colour of an owner, darker for a remembered opponent thing.
  Rgba _tone(Color c, bool dimmed) {
    final k = dimmed ? 0.55 : 1.0;
    final r = Rgba.fromArgb32(c.toARGB32());
    return Rgba(r.r * k, r.g * k, r.b * k);
  }

  /// Gives the material named [materialName] in the instance [root] the owner
  /// colour. The instance shares its materials with the loaded model, so the
  /// primitive gets its own (cached) copy of the material; the shared one is
  /// never changed.
  void _tint(Node root, String? materialName, Rgba color) {
    if (materialName == null) return;
    final key = color.toArgb32();
    void visit(Node n) {
      final mesh = n.mesh;
      if (mesh != null) {
        for (final p in mesh.primitives) {
          final m = p.material;
          if (m.name == materialName && m is PhysicallyBasedMaterial) {
            p.material = (_tinted[m] ??= {}).putIfAbsent(key, () => _copyWithColor(m, color));
          }
        }
      }
      for (final c in n.children) {
        visit(c);
      }
    }

    visit(root);
  }

  static PhysicallyBasedMaterial _copyWithColor(PhysicallyBasedMaterial m, Rgba color) {
    final c = PhysicallyBasedMaterial(
      definition: m.definition,
      baseColorTexture: m.baseColorTexture,
      metallicRoughnessTexture: m.metallicRoughnessTexture,
      normalTexture: m.normalTexture,
      emissiveTexture: m.emissiveTexture,
      occlusionTexture: m.occlusionTexture,
      environment: m.environment,
    )
      ..name = m.name
      ..metallicFactor = m.metallicFactor
      ..roughnessFactor = m.roughnessFactor
      ..normalScale = m.normalScale
      ..emissiveFactor = m.emissiveFactor
      ..occlusionStrength = m.occlusionStrength
      ..alphaMode = m.alphaMode
      ..alphaCutoff = m.alphaCutoff
      ..doubleSided = m.doubleSided
      ..setBaseColor(color);
    return c;
  }

  @override
  void dispose() {
    _disposed = true;
    final scene = _scene;
    if (scene != null) {
      for (final n in [..._bNodes.values, ..._uNodes.values, ?_ringUnit, ?_ringBuilding]) {
        scene.remove(n);
      }
    }
    _bNodes.clear();
    _uNodes.clear();
    _bAnim.clear();
    _uAnim.clear();
    _bKeys.clear();
    _uKeys.clear();
    _pending.clear();
    _uLast.clear();
    _unitMaterials.clear();
    _tinted.clear();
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
