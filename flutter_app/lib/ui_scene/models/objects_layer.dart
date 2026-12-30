import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart' show ValueNotifier, listEquals;
import 'package:flutter/semantics.dart' show SemanticsBinding;
import 'package:flutter_scene/scene.dart';
import 'package:game_core/game_core.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../../ui3d/render/air_bases_view.dart';
import '../../ui3d/render/scene_painter.dart' show OwnerColors;
import '../../ui3d/theme/ui3d_theme.dart';
import '../scene_layer.dart';
import '../terrain/terrain_height.dart';
import 'building_fade.dart';
import 'instance_batches.dart';
import 'model_library.dart';
import 'model_manifest.dart';
import 'objects/animation_rig.dart';
import 'objects/badge_plan.dart';
import 'objects/objects_plan.dart';
import 'objects/sight_plan.dart';
import '../camera/view_geometry.dart';
import 'owner_tint.dart';

/// What [ObjectsLayer] needs from the model table: the model for a kind and
/// tier (the lookup falls back to lower tiers). `ModelTable` is adapted to it by
/// the integrator.
abstract interface class ModelLookup {
  ModelEntry? lookup(String kind, {int? era, int tier});
}

/// The model of [entry]; if that is the model of one era and it cannot be loaded, the base model of [kind] instead. The
/// second value is the entry of the model that was returned.
Future<(Node?, ModelEntry?)> instantiateWithBase(
    ModelLibrary library, ModelLookup table, String kind, int tier, ModelEntry? entry) async {
  Future<Node?> load(ModelEntry e) async {
    try {
      return await library.instantiate(e.id);
    } catch (_) {
      return null;
    }
  }

  if (entry == null) return (null, null);
  final model = await load(entry);
  if (model != null) return (model, entry);
  final base = entry.era == null ? null : table.lookup(kind, tier: tier);
  if (base == null) return (null, null);
  return (await load(base), base);
}

/// Buildings and units of the realistic map. Buildings are models from the
/// [ModelLibrary] (a grey block where a kind has none); units are simple
/// placeholders until unit models exist. The pure decisions (what is shown, what
/// is created or removed, how units glide) are in `objects/objects_plan.dart`.
class ObjectsLayer implements SceneLayer, BusyLayer, AnimatedLayer {
  final ModelLibrary library;
  final ModelLookup table;

  /// How many building models may be loading at once, and how many objects may
  /// be started in one frame.
  final int maxPending;
  final int perFrame;

  /// The owner badges over the units, at their places (see `UnitBadgesPainter`); null: none are wanted.
  final ValueNotifier<List<PlacedBadge>>? badges;

  ObjectsLayer(
      {required this.library,
      required this.table,
      this.maxPending = 6,
      this.perFrame = 12,
      this.badges,
      this.unitShadows = true});

  /// Whether units throw shadows at all (close up; far away they never do).
  final bool unitShadows;

  List<BadgeGroup> _groups = const [];
  String? _selectedUnit;

  /// How far above its ground a unit's badge starts (tiles).
  static const double badgeLift = 0.62;

  /// How far above its airfield or carrier the number of aircraft stands.
  static const double airBadgeLift = 0.9;

  /// How far above its ground an aircraft is placed (tiles): its model brings its own height, the block shown until
  /// it is loaded does not.
  static double airLift({required bool modelled}) => modelled ? 0.1 : 0.8;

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

  bool _animating = false;

  /// Radius around a model's foot that holds all of it (a mill's sails, a carrier, an aircraft at its height) and its
  /// moving shadow, also on ground that falls away by a mountain's height.
  static const double _movingRadius = 6;

  /// Turning parts (a mill), boats and planes, and units on their way between tiles move.
  @override
  bool get animating => _animating;

  /// Number of drawn parts (one draw call each, again per shadow cascade) of all
  /// buildings and units now in the scene, and how many objects that is (for the readout).
  int get partCount =>
      _batches.drawCalls + [..._bNodes.values, ..._uNodes.values].fold(0, (n, node) => n + node.meshNodes.fold(0, (m, x) => m + (x.mesh?.primitives.length ?? 0)));
  int get objectCount => _bNodes.length + _uNodes.length;
  final Map<String, (double, double, double)> _uLast = {};

  // Animated parts of the shown models (only objects with moving parts).
  final Map<String, AnimationRig> _bAnim = {};
  final Map<String, AnimationRig> _uAnim = {};

  // Still models are drawn through shared instanced meshes: all parts with the
  // same geometry and material (all farms of one owner, say) are one draw call.
  final InstanceBatches _batches = InstanceBatches();
  final Map<String, List<BatchedPart>> _bBatched = {};
  final Map<String, List<BatchedPart>> _uBatched = {};

  // Units stand in front of the building on their tile; a building that still hides one turns see-through.
  Map<Position, double> _steps = const {};
  // Tiles with a wall under a unit the player sees: it is a low parapet there and the unit stands on it.
  Set<Position> _parapets = const {};
  final Map<String, Node> _bModels = {};
  final Map<String, CoverBox> _bBoxes = {};
  // The top of the building on a tile, for aircraft flying over it.
  final Map<Position, double> _roofs = {};
  /// The opacity of each surface of a building that hides a unit. Roof and walls lie over each other, so the building
  /// as a whole reads as about a quarter opaque.
  static const double _seeThrough = 0.18;
  late final FadeSet _fades = FadeSet(
      seeThrough: _seeThrough,
      batches: _batches,
      batched: _bBatched,
      modelOf: (id) => _bModels[id],
      nodeOf: (id) => _bNodes[id],
      alwaysOwnNode: _bAnim.containsKey);
  Set<String> _covering = const {};
  bool _sightDirty = true;
  double _fadeTime = 0;
  vm.Vector3? _eye;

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
  List<(AirBaseBadge, String)> _airBases = const [];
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
  RingGeometry? _teamRingGeometry, _airRingGeometry, _waveGeometry;

  /// The foam around a unit that can swim, shown while it does.
  final Map<String, Node> _waves = {};
  UnlitMaterial? _waveMaterial;

  /// How deep a swimming figure sinks into the water (tiles).
  static const double swimSink = 0.07;
  List<RingGeometry>? _rimGeometry;
  UnlitMaterial? _rimMaterial;

  /// The owner's ring under a unit and its dark rim (tiles): wide enough to read on a phone, well inside the selection ring
  /// (0.38 to 0.5).
  static const double teamRingInner = 0.18, teamRingOuter = 0.27, teamRimWidth = 0.035;
  static const Color teamRimColor = Color(0xFF0B1016);

  /// The owner's colour, lightened until it stands out from grass and woods.
  static Color teamRingColor(Color own) => Color.lerp(own, const Color(0xFFFFFFFF), 0.4)!;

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
    // What hides what depends on where the camera stands: looked at again after it has moved a tile.
    final eye = frame.view?.eye;
    if (eye != null && (_eye == null || eye.distanceToSquared(_eye!) > 1)) {
      _eye = eye.clone();
      _sightDirty = true;
    }
    if (!identical(map, _lastMap) || frame.center != _lastCenter || frame.viewRadius != _lastRadius) {
      _lastMap = map;
      _lastCenter = frame.center;
      _lastRadius = frame.viewRadius;
      _select(frame);
    }
    for (final u in _uViews.values) {
      _motion.observe(u.id, u.x, u.y, time, _stepOf(u));
    }
    // "Reduce motion": no gliding and no fading.
    final calm = frame.still || SemanticsBinding.instance.disableAnimations;
    if (calm) _motion.settle();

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
      _bModels.remove(id);
      final gone = _bBoxes.remove(id);
      if (gone != null) _roofs.remove(Position(x: gone.x.round(), y: gone.z.round()));
      _fades.forget(id);
      _sightDirty = true;
      _batches.remove(scene, _bBatched.remove(id));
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
      _batches.remove(scene, _uBatched.remove(id));
      final n = _uNodes.remove(id);
      if (n != null) scene.remove(n);
      final r = _teamRings.remove(id);
      if (r != null) scene.remove(r);
      _waves.remove(id);
    }
    for (final id in u.create) {
      final v = _uViews[id];
      if (v == null) continue;
      final node = _unitNode(_colors[id]!);
      if (v.own && v.dimmed) _ownerTint.conceal(node, naval: v.isNaval);
      _uNodes[id] = node;
      _uKeys[id] = _uWanted[id]!;
      scene.add(node);
      _addTeamRing(scene, id, _colors[id]!);
      final entry = _uEntries[id];
      if (entry != null) _loadUnitModel(id, node, entry, _uWanted[id]!);
    }
    _placeUnits(tiles, time);
    _placeBadges(tiles, time);
    _placeRings(tiles, time, map.selectedUnitId, map.selectedBuildingId);
    final fading = _fadeBuildings(scene, tiles, time, calm);
    // Only shown objects with moving parts are in these maps; the rest cost nothing.
    for (final r in _bAnim.values) {
      r.apply(frame.motionTime);
    }
    for (final r in _uAnim.values) {
      r.apply(frame.motionTime);
    }
    // A unit on its way counts wherever it is (it may glide into the view); looping parts only on the screen.
    final view = frame.view;
    bool seen(Node? node) {
      if (node == null || view == null) return true;
      final p = node.position;
      return view.sees(p.x, p.y, p.z, _movingRadius);
    }

    _animating = fading ||
        _bAnim.keys.any((id) => seen(_bNodes[id])) ||
        _uAnim.keys.any((id) => seen(_uNodes[id])) ||
        _motion.anyGliding(time);
  }

  void _select(SceneFrame frame) {
    final map = frame.input.map;
    final sel = ObjectsSelection.select(
      // Walls are drawn by the walls layer.
      buildings: map.buildings.where((b) => b.type != BuildingType.wall),
      enemyBuildings: (map.enemyBuildings ?? const <Building>[]).where((b) => b.type != BuildingType.wall),
      units: map.units,
      concealed: frame.input.concealed,
      passengers: frame.input.passengers,
      enemyUnits: map.enemyUnits ?? const [],
      center: frame.center,
      radius: frame.viewRadius,
      inSight: map.inSight,
      explored: map.explored == null ? null : (p) => map.explored!.shows(p),
      eraOf: map.eras.styleOf,
      swimming: (u) =>
          u.spec.amphibious &&
          map.map.getTileAt(u.position.x, u.position.y).type == TileType.water &&
          ![...map.buildings, ...?map.enemyBuildings].any((b) => b.type == BuildingType.dam && b.position == u.position),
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
      final entry = _lookups.putIfAbsent('${v.kind}#$tier#${v.era}', () => table.lookup(v.kind, era: v.era, tier: tier));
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
    final walls = {
      for (final b in [...map.buildings, ...?map.enemyBuildings])
        if (b.type == BuildingType.wall) b.position,
    };
    _parapets = wallUnitTiles(
      units: map.units,
      enemyUnits: map.enemyUnits ?? const [],
      inSight: map.inSight,
      explored: map.explored == null ? null : (p) => map.explored!.shows(p),
    ).intersection(walls);
    _steps = {
      for (final v in sel.buildings)
        if (stepFor(v.kind) > 0) Position(x: v.x, y: v.y): stepFor(v.kind),
    };
    _sightDirty = true;
    _motion.retain(_uViews.keys.toSet());
    _selectedUnit = map.selectedUnitId;
    _groups = badges == null
        ? const []
        : badgeGroups(map.units, map.enemyUnits ?? const [],
            shown: _uViews.keys.toSet(), passengers: frame.input.passengers, selectedUnitId: _selectedUnit);
    _airBases = [
      for (final base in map.airBases)
        if (_baseView(base, sel) case final id?) (base, id),
    ];
  }

  /// The id of the drawn airfield or carrier of [base] (null: it is not in the picture).
  String? _baseView(AirBaseBadge base, ObjectsSelection sel) {
    final owner = base.lead.ownerID;
    for (final v in sel.buildings) {
      if (v.x == base.at.x && v.y == base.at.y && v.ownerId == owner && v.kind == BuildingType.airfield.name) return v.id;
    }
    for (final v in sel.units) {
      if (v.x == base.at.x && v.y == base.at.y && v.ownerId == owner && v.isNaval) return v.id;
    }
    return null;
  }

  /// The badges follow their units as they glide; the notifier changes only when one of them does.
  void _placeBadges(TileMap tiles, double time) {
    final notifier = badges;
    if (notifier == null) return;
    final next = <PlacedBadge>[];
    for (final g in _groups) {
      final v = _uViews[g.lead.id];
      final color = _colors[g.lead.id];
      if (v == null || color == null) continue;
      final p = _motion.position(v.id, time);
      var y = _stand(tiles, p.x, p.y);
      if (v.afloat && y < TerrainHeight.waterLevel) y = TerrainHeight.waterLevel;
      if (v.isAir) y = _airHeight(v, p.x, p.y, y);
      next.add(PlacedBadge(
          unit: g.lead,
          own: g.own,
          faded: !g.own && v.dimmed,
          selected: g.lead.id == _selectedUnit,
          count: g.count,
          ready: g.ready,
          color: color,
          x: p.x,
          y: y + badgeLift,
          z: p.y));
    }
    for (final (base, id) in _airBases) {
      final ship = _uViews[id];
      final color = _colors[id];
      if (color == null) continue;
      final p = ship != null ? _motion.position(id, time) : math.Point<double>(base.at.x.toDouble(), base.at.y.toDouble());
      next.add(PlacedBadge(
          unit: base.lead,
          own: base.own,
          faded: !base.own && (ship?.dimmed ?? _bViews[id]?.dimmed ?? false),
          selected: false,
          count: base.count,
          ready: base.ready,
          color: color,
          x: p.x,
          y: math.max(_stand(tiles, p.x, p.y), TerrainHeight.waterLevel) + airBadgeLift,
          z: p.y,
          air: true,
          label: base.label));
    }
    if (!listEquals(next, notifier.value)) notifier.value = next;
  }

  Future<void> _createBuilding(Scene scene, TileMap tiles, String id) async {
    final view = _bViews[id];
    final key = _bWanted[id];
    if (view == null || key == null) return;
    final entry = _bEntries[id];
    _pending.add(id);
    final (model, used) = await instantiateWithBase(library, table, view.kind, tierForLevel(view.level), entry);
    _pending.remove(id);
    // Gone, changed or the layer is disposed while it loaded: drop the result;
    // the next frame decides again.
    if (_disposed || _bWanted[id] != key) return;
    final root = Node();
    final color = _tone(_colors[id]!, view.dimmed);
    if (model == null) {
      root.add(_blockNode(color));
    } else {
      _tint(model, used?.ownerMaterial, color);
      final rig = used == null
          ? null
          : AnimationRig.attach(objectId: id, modelId: used.id, model: model);
      if (rig != null) {
        // Moving parts: this one is drawn as its own node.
        root.add(model);
        _bAnim[id] = rig;
      }
    }
    final y = TerrainHeight.at(tiles, view.x.toDouble(), view.y.toDouble());
    root.position = vm.Vector3(view.x.toDouble(), y, view.y.toDouble());
    if (model != null) {
      _bModels[id] = model;
      final box = _boxOf(model, root.position);
      if (box != null) {
        _bBoxes[id] = box;
        _roofs[Position(x: view.x, y: view.y)] = box.top;
      }
      _sightDirty = true;
    }
    if (model != null && root.children.isEmpty) {
      // Still model: its parts join the shared instanced meshes.
      _bBatched[id] = _batches.add(scene, id, model, root.position);
    }
    // The old node of this id (if its key changed) was removed before.
    scene.add(root);
    _bNodes[id] = root;
    _bKeys[id] = key;
  }

  /// The room the placed [model] takes at [at]. Its footprint is taken a little small: roofs and yards have gaps.
  static CoverBox? _boxOf(Node model, vm.Vector3 at) {
    final local = model.combinedLocalBounds;
    if (local == null) return null;
    final b = vm.Aabb3.copy(local)..transform(model.localTransform);
    final half = math.max(math.max(-b.min.x, b.max.x), math.max(-b.min.z, b.max.z)) * 0.85;
    return CoverBox(x: at.x, z: at.z, bottom: at.y + b.min.y, top: at.y + b.max.y, half: half);
  }

  double _stand(TileMap tiles, double x, double z) =>
      standHeight(x, z, _steps, (x, z) => TerrainHeight.at(tiles, x, z), parapets: _parapets);

  /// The place of an aircraft drawn at ([x], [z]) over the ground at [y]; it clears the roofs.
  double _airHeight(UnitView v, double x, double z, double y) =>
      overRoofs(x, z, y + airLift(modelled: _uModelled.contains(v.id)), _roofs);

  double _stepOf(UnitView u) => u.isAir || u.isNaval ? 0 : _steps[Position(x: u.x, y: u.y)] ?? 0;

  /// Where a unit is drawn around its place [p] (which includes its step): units sharing a tile stand apart.
  math.Point<double> _spot(UnitView v, math.Point<double> p) {
    final slot = _slots[v.id] ?? (0, 1);
    var off = spreadOffsets(slot.$2)[slot.$1];
    if (_stepOf(v) > 0) off = frontSpread(off);
    return math.Point(p.x + off.x, p.y + off.y);
  }

  /// Which buildings hide a unit the player sees, by where the units come to stand (looked up only after a change).
  void _findCovering(TileMap tiles) {
    final ids = <Position, String>{
      for (final e in _bBoxes.keys)
        if (_bViews[e] case final v?) Position(x: v.x, y: v.y): e,
    };
    final units = [
      for (final v in _uViews.values)
        // What is only remembered of an opponent does not count: see-through is for what is in sight.
        if (v.own || !v.dimmed)
          () {
            final step = _stepOf(v);
            final p = _spot(v, math.Point(v.x + step, v.y + step));
            var y = _stand(tiles, p.x, p.y);
            if (v.afloat && y < TerrainHeight.waterLevel) y = TerrainHeight.waterLevel;
            // (an aircraft model flies a good way above its place)
            if (v.isAir) y = _airHeight(v, p.x, p.y, y) + 0.3;
            return SightUnit(p.x, y, p.y, Position(x: v.x, y: v.y));
          }(),
    ];
    final covered = coveringBuildings(units, {for (final e in ids.entries) e.key: _bBoxes[e.value]!}, eye: _eye);
    _covering = {for (final p in covered) ids[p]!};
  }

  /// Takes the buildings that hide a unit a step toward see-through and the others back; true while one is on its way.
  bool _fadeBuildings(Scene scene, TileMap tiles, double time, bool calm) {
    if (_sightDirty) {
      _sightDirty = false;
      _findCovering(tiles);
    }
    final dt = calm ? BuildingFade.seconds : (time - _fadeTime).clamp(0.0, 0.2);
    _fadeTime = time;
    return _fades.advance(scene, _covering, dt);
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
    final view = _uViews[id]!;
    _tint(model, entry.ownerMaterial, _tone(_colors[id]!, !view.own && view.dimmed));
    if (view.own && view.dimmed) _ownerTint.conceal(model, naval: view.isNaval);
    final rig = AnimationRig.attach(objectId: id, modelId: entry.id, model: model);
    // A unit stands turned with the camera (it faces the player); buildings keep to the tile grid, as on the classic map.
    final turned = Node(localTransform: vm.Matrix4.rotationY(ViewGeometry.yaw))..add(model);
    if (rig != null) {
      _setShadows(model, _unitShadows);
      root.add(turned);
      _uAnim[id] = rig;
    } else {
      final scene = _scene;
      if (scene == null) return;
      _uBatched[id] = _batches.add(scene, id, turned, root.position, unit: true, unitShadows: _unitShadows);
    }
    _uModelled.add(id);
  }

  /// Whether units cast shadows: not when zoomed out, where a unit is a few pixels
  /// and each one would be drawn again (all its parts) into every shadow cascade.
  late bool _unitShadows = unitShadows;

  /// Camera distance beyond which units cast no shadow (back at 10 % less).
  static const double unitShadowDistance = 30;

  /// Whether units cast shadows at [cameraDistance], given the state [was].
  static bool unitShadowsAt(double cameraDistance, {required bool was}) =>
      cameraDistance <= (was ? unitShadowDistance * 1.1 : unitShadowDistance);

  void _updateUnitShadows(double cameraDistance, Iterable<Node> units) {
    final on = unitShadows && unitShadowsAt(cameraDistance, was: _unitShadows);
    if (on == _unitShadows) return;
    _unitShadows = on;
    for (final n in units) {
      _setShadows(n, on);
    }
    _batches.setUnitShadows(on);
  }

  static void _setShadows(Node node, bool on) {
    for (final n in node.meshNodes) {
      n.shadowCastingMode = on ? ShadowCastingMode.on : ShadowCastingMode.off;
    }
  }

  void _addTeamRing(Scene scene, String id, Color own) {
    final air = _uViews[id]!.isAir;
    final geometry = air
        ? _airRingGeometry ??= RingGeometry(innerRadius: 0.3, outerRadius: 0.33)
        : _teamRingGeometry ??= RingGeometry(innerRadius: teamRingInner, outerRadius: teamRingOuter);
    final material = _teamRingMaterials.putIfAbsent(
      own.toARGB32(),
      () => UnlitMaterial()..setBaseColor(Rgba.fromArgb32(teamRingColor(own).toARGB32())),
    );
    final ring = Node(mesh: Mesh(geometry, material))..shadowCastingMode = ShadowCastingMode.off;
    if (!air) {
      // A dark rim inside and outside, so that the ring stands out from any ground.
      _rimMaterial ??= UnlitMaterial()..setBaseColor(Rgba.fromArgb32(teamRimColor.toARGB32()));
      _rimGeometry ??= [
        RingGeometry(innerRadius: teamRingInner - teamRimWidth, outerRadius: teamRingInner),
        RingGeometry(innerRadius: teamRingOuter, outerRadius: teamRingOuter + teamRimWidth),
      ];
      for (final rim in _rimGeometry!) {
        // (a little lower than the band, so that where the rings of units on one tile overlap the bands lie on top)
        ring.add(Node(mesh: Mesh(rim, _rimMaterial!))
          ..shadowCastingMode = ShadowCastingMode.off
          ..position = vm.Vector3(0, -0.006, 0));
      }
    }
    if (ObjectsSelection.canSwimKind(_uViews[id]!.kind)) {
      _waveMaterial ??= UnlitMaterial()..setBaseColor(Rgba.fromArgb32(0xFFE8F6FF));
      final wave = Node(mesh: Mesh(_waveGeometry ??= RingGeometry(innerRadius: 0.32, outerRadius: 0.355), _waveMaterial!))
        ..shadowCastingMode = ShadowCastingMode.off
        ..visible = false;
      ring.add(wave);
      _waves[id] = wave;
    }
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
      final spot = _spot(v, p);
      final x = spot.x, z = spot.y;
      var y = v.isAir ? TerrainHeight.at(tiles, x, z) : _stand(tiles, x, z);
      final ground = y;
      if (v.afloat && y < TerrainHeight.waterLevel) y = TerrainHeight.waterLevel;
      if (v.isAir) y = _airHeight(v, x, z, y);
      _placeTeamRing(e.key, v, slot, p.x, p.y, x, ringBase(air: v.isAir, afloat: v.afloat, unitY: y, ground: ground), z, tiles);
      if (v.isSwimming) y -= swimSink;
      final last = _uLast[e.key];
      if (last != null && last.$1 == x && last.$2 == y && last.$3 == z) continue;
      _uLast[e.key] = (x, y, z);
      e.value.position = vm.Vector3(x, y, z);
      final parts = _uBatched[e.key];
      if (parts != null) _batches.move(parts, e.value.position);
    }
  }

  /// The owner's ring of a unit (see [teamRing]); [y] is what it lies on (see [ringBase]).
  void _placeTeamRing(String id, UnitView v, (int, int) slot, double cx, double cz, double x, double y, double z, TileMap tiles) {
    final ring = _teamRings[id];
    if (ring == null) return;
    _waves[id]?.visible = v.isSwimming;
    final at = teamRing(air: v.isAir, modelled: _uModelled.contains(id), slot: slot, naval: v.isNaval);
    ring.visible = at.visible;
    if (!at.visible) return;
    // (the formation on a building's tile is drawn together, and so is the ring around a crowd)
    ring.scale = vm.Vector3.all(!v.isAir && slot.$2 > 4 && _stepOf(v) > 0 ? at.scale * 0.65 : at.scale);
    // A crowd's one ring lies around the middle of the tile.
    ring.position = !v.isAir && slot.$2 > 4
        ? vm.Vector3(cx, crowdRingBase(afloat: v.afloat, ground: _stand(tiles, cx, cz)) + at.lift, cz)
        : vm.Vector3(x, y + at.lift, z);
  }

  void _placeRings(TileMap tiles, double time, String? unitId, String? buildingId) {
    final unit = _ringUnit, building = _ringBuilding;
    if (unit == null || building == null) return;
    final un = unitId == null ? null : _uNodes[unitId];
    if (un != null) {
      final p = un.position;
      unit.position = vm.Vector3(p.x, p.y + selectionLift(naval: _uViews[unitId]?.isNaval ?? false), p.z);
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
    _batches.clear(scene);
    _bBatched.clear();
    _uBatched.clear();
    _bNodes.clear();
    _uNodes.clear();
    _teamRings.clear();
    _waves.clear();
    _teamRingMaterials.clear();
    _teamRingGeometry = null;
    _airRingGeometry = null;
    _rimGeometry = null;
    _rimMaterial = null;
    _bAnim.clear();
    _uAnim.clear();
    _bKeys.clear();
    _uKeys.clear();
    _bModels.clear();
    _bBoxes.clear();
    _roofs.clear();
    _fades.clear();
    _covering = const {};
    _steps = const {};
    _parapets = const {};
    _eye = null;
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

