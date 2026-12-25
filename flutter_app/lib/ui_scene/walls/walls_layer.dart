import 'dart:math' as math;

import 'package:flutter/semantics.dart' show SemanticsBinding;
import 'package:flutter_scene/scene.dart';
import 'package:game_core/game_core.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../../ui3d/render/scene_painter.dart' show OwnerColors;
import '../models/instance_batches.dart';
import '../models/model_library.dart';
import '../models/model_manifest.dart';
import '../models/objects/sight_plan.dart';
import '../models/objects/objects_plan.dart' show reconcile;
import '../models/objects_layer.dart' show ModelLookup, instantiateWithBase;
import '../models/owner_tint.dart';
import '../scene_layer.dart';
import '../terrain/terrain_height.dart';
import 'wall_lowering.dart';
import 'walls_plan.dart';

/// The city walls of the realistic map: for each wall tile the pieces its
/// neighbours ask for (straight segment, post, arms, end cap), turned in steps
/// of 90 degrees and standing on the terrain. The pure decisions are in
/// `walls_plan.dart`; the models come from the [ModelLibrary] through the model
/// table (kinds `wall`, `wallArm`, `wallPost`, `wallEnd`).
class WallsLayer implements SceneLayer, AnimatedLayer {
  final ModelLibrary library;
  final ModelLookup table;

  /// How many wall tiles may be loading at once, and how many may be started in
  /// one frame.
  final int maxPending;
  final int perFrame;

  WallsLayer({required this.library, required this.table, this.maxPending = 6, this.perFrame = 6});

  Scene? _scene;
  bool _disposed = false;

  // What is shown (id -> key, node) and what is wanted.
  final Map<String, String> _keys = {};
  final Map<String, Node> _nodes = {};

  // Wall pieces are still models: they are drawn through shared instanced meshes.
  final InstanceBatches _batches = InstanceBatches();
  final Map<String, List<BatchedPart>> _batched = {};

  // The wall piece under a unit the player sees is lowered to a parapet (see [parapetHeight]). Its pieces leave the
  // shared meshes while it is; [_models] keeps them with how each is placed.
  final Map<String, _Built> _models = {};
  final WallLowering _lowering = WallLowering();
  Set<String> _manned = const {};
  double _lastTime = 0;
  bool _animating = false;

  @override
  bool get animating => _animating;

  /// Number of drawn parts of all wall pieces now in the scene (for the readout).
  int get partCount => _batches.drawCalls + _nodes.values.fold(0, (n, node) => n + node.meshNodes.fold(0, (m, x) => m + (x.mesh?.primitives.length ?? 0)));
  final Set<String> _pending = {};
  Map<String, WallTile> _tiles = {};
  Map<String, String> _wanted = {};
  Map<String, math.Point<int>> _pos = {};
  Map<String, Rgba> _colors = {};
  final Map<String, ModelEntry?> _lookups = {};

  Object? _lastMap;
  Position? _lastCenter;
  double _lastRadius = -1;

  final OwnerTint _ownerTint = OwnerTint();
  CuboidGeometry? _block;
  PhysicallyBasedMaterial? _blockMaterial;

  @override
  String get name => 'walls';

  @override
  Future<void> attach(Scene scene) async {
    _scene = scene;
  }

  @override
  void update(SceneFrame frame) {
    final scene = _scene;
    if (scene == null || _disposed) return;
    final map = frame.input.map;
    if (!identical(map, _lastMap) || frame.center != _lastCenter || frame.viewRadius != _lastRadius) {
      _lastMap = map;
      _lastCenter = frame.center;
      _lastRadius = frame.viewRadius;
      _select(frame);
    }
    final r = reconcile(
      current: _keys,
      wanted: _wanted,
      positions: _pos,
      center: math.Point(frame.center.x, frame.center.y),
      budget: math.min(perFrame, maxPending - _pending.length),
      pending: _pending,
    );
    for (final id in r.remove) {
      _keys.remove(id);
      _models.remove(id);
      _lowering.forget(id);
      _batches.remove(scene, _batched.remove(id));
      final n = _nodes.remove(id);
      if (n != null) scene.remove(n);
    }
    for (final id in r.create) {
      _create(scene, map.map, id);
    }
    // "Reduce motion": no lowering over time.
    final calm = frame.still || SemanticsBinding.instance.disableAnimations;
    final dt = calm ? WallLowering.seconds : (frame.time - _lastTime).clamp(0.0, 0.2);
    _lastTime = frame.time;
    final moved = _lowering.advance(_manned, _models.keys, dt);
    for (final id in moved) {
      _draw(scene, id);
    }
    _animating = moved.isNotEmpty;
  }

  /// Draws the wall of [id] as high as [_lowering] has it: at full height in the shared meshes, else as its own nodes.
  void _draw(Scene scene, String id) {
    final built = _models[id], node = _nodes[id];
    if (built == null || node == null) return;
    final height = _lowering.scaleOf(id, built.top);
    for (final (piece, shape, rise, lift) in built.pieces) {
      piece.localTransform = pieceTransform(shape, rise: rise, lift: lift, height: height);
    }
    final parts = _batched.remove(id);
    if (parts != null) {
      _batches.remove(scene, parts);
      node.add(built.root);
    }
    if (height == 1) {
      node.remove(built.root);
      _batched[id] = _batches.add(scene, id, built.root, node.position);
    }
  }

  void _select(SceneFrame frame) {
    final map = frame.input.map;
    final tiles = WallPlan.select(
      buildings: map.buildings,
      enemyBuildings: map.enemyBuildings ?? const [],
      center: frame.center,
      radius: frame.viewRadius,
      inSight: map.inSight,
      explored: map.explored == null ? null : (p) => map.explored!.shows(p),
      eraOf: map.eras.styleOf,
    );
    final owners = OwnerColors.of({
      for (final b in map.enemyBuildings ?? const <Building>[]) b.ownerID,
    });
    _tiles = {for (final t in tiles) t.id: t};
    _colors = {};
    _wanted = {};
    for (final t in tiles) {
      final color = OwnerTint.tone(owners.of(t.ownerId, own: t.own), t.dimmed);
      _colors[t.id] = color;
      _wanted[t.id] = '${t.mask}|${t.towers}|${t.era}|${color.toArgb32()}|${t.dimmed}';
    }
    _pos = {for (final t in tiles) t.id: math.Point(t.x, t.y)};
    final manned = wallUnitTiles(
      units: map.units,
      enemyUnits: map.enemyUnits ?? const [],
      inSight: map.inSight,
      explored: map.explored == null ? null : (p) => map.explored!.shows(p),
    );
    _manned = {
      for (final t in tiles)
        if (manned.contains(Position(x: t.x, y: t.y))) t.id,
    };
  }

  ModelEntry? _entry(WallPieceKind kind, int? era) =>
      _lookups.putIfAbsent('${kind.modelKind}#$era', () => table.lookup(kind.modelKind, era: era, tier: 1));

  Future<void> _create(Scene scene, TileMap tiles, String id) async {
    final tile = _tiles[id];
    final key = _wanted[id];
    if (tile == null || key == null) return;
    _pending.add(id);
    final root = Node();
    final color = _colors[id]!;
    final pieces = <(Node, WallPiece, double, double)>[];
    var top = 0.0;
    double ground(num x, num z) => TerrainHeight.at(tiles, x.toDouble(), z.toDouble());
    final here = ground(tile.x, tile.y);
    for (final (piece, rise, lift) in _fit(tile, ground, here)) {
      final (model, used) = await instantiateWithBase(library, table, piece.kind.modelKind, 1, _entry(piece.kind, tile.era));
      if (model == null) continue;
      _ownerTint.apply(model, used?.ownerMaterial, color);
      final bounds = model.combinedLocalBounds;
      if (bounds != null) top = math.max(top, (vm.Aabb3.copy(bounds)..transform(model.localTransform)).max.y);
      final placed = Node(localTransform: pieceTransform(piece, rise: rise, lift: lift))..add(model);
      root.add(placed);
      pieces.add((placed, piece, rise, lift));
    }
    _pending.remove(id);
    // Gone, changed or disposed while it loaded: drop the result; the next
    // frame decides again.
    if (_disposed || _wanted[id] != key) return;
    final y = TerrainHeight.at(tiles, tile.x.toDouble(), tile.y.toDouble());
    final position = vm.Vector3(tile.x.toDouble(), y, tile.y.toDouble());
    final Node shown;
    if (pieces.isNotEmpty) {
      // The pieces (with their turns) join the shared instanced meshes; the node
      // that stays only marks the place.
      _batched[id] = _batches.add(scene, id, root, position);
      _models[id] = _Built(root, pieces, top);
      shown = Node();
    } else {
      shown = root..add(_blockNode(color));
    }
    shown.position = position;
    scene.add(shown);
    _nodes[id] = shown;
    _keys[id] = key;
  }

  /// The pieces of [tile] with how much each climbs towards its far end and how
  /// far it is raised, so that two walls meet at the same height on a slope.
  List<(WallPiece, double, double)> _fit(WallTile tile, double Function(num x, num z) ground, double here) {
    double endOf(int quarter, {bool diagonal = false, double reach = WallPiece.half}) {
      final i = quarter + (diagonal ? 4 : 0);
      final (dx, dy) = WallPlan.sides[i];
      final distance = diagonal ? math.sqrt2 : 1.0;
      return (ground(tile.x + dx, tile.y + dy) - here) * math.min(reach / distance, 1.0);
    }

    final out = <(WallPiece, double, double)>[];
    for (final p in WallPlan.piecesFor(tile.mask, towers: tile.towers)) {
      switch (p.kind) {
        case WallPieceKind.arm:
          out.add((p, endOf(p.quarterTurns, diagonal: p.diagonal, reach: p.reach), 0));
        case WallPieceKind.straight:
          final a = endOf(p.quarterTurns), b = endOf(p.quarterTurns + 2);
          out.add((p, a - b, (a + b) / 2));
        case WallPieceKind.end:
          final rise = endOf(p.quarterTurns);
          if (rise.abs() < 0.03) {
            out.add((p, 0, 0));
          } else {
            out.add((const WallPiece(WallPieceKind.post), 0, 0));
            out.add((WallPiece(WallPieceKind.arm, p.quarterTurns), rise, 0));
          }
        case WallPieceKind.post:
        case WallPieceKind.gate:
          out.add((p, 0, 0));
      }
    }
    return out;
  }

  /// Where a piece sits on its tile: turned, stretched to its reach, sheared to
  /// climb [rise] over its length (walls stay upright) and raised by [lift]. [height] squeezes it from its foot, the
  /// slope stays.
  static vm.Matrix4 pieceTransform(WallPiece piece, {double rise = 0, double lift = 0, double height = 1}) {
    final stretch = piece.reach / WallPiece.half;
    final length = piece.kind == WallPieceKind.straight ? 1.0 : piece.reach;
    final shear = vm.Matrix4.identity()
      ..setEntry(1, 0, rise / length)
      ..setEntry(1, 3, lift);
    return vm.Matrix4.rotationY(piece.angle) * shear * vm.Matrix4.diagonal3Values(stretch, height, 1);
  }

  /// A grey block for a wall whose models did not load.
  Node _blockNode(Rgba color) {
    _block ??= CuboidGeometry(vm.Vector3(1, 0.4, 0.26));
    _blockMaterial ??= PhysicallyBasedMaterial()
      ..roughnessFactor = 0.9
      ..metallicFactor = 0
      ..setBaseColor(const Rgba(0.55, 0.55, 0.55));
    return Node(mesh: Mesh(_block!, _blockMaterial!))..position = vm.Vector3(0, 0.2, 0);
  }

  @override
  void dispose() {
    _disposed = true;
    final scene = _scene;
    if (scene != null) {
      for (final n in _nodes.values) {
        scene.remove(n);
      }
    }
    _batches.clear(scene);
    _batched.clear();
    _nodes.clear();
    _models.clear();
    _lowering.clear();
    _manned = const {};
    _keys.clear();
    _pending.clear();
    _lookups.clear();
    _ownerTint.clear();
    _tiles = {};
    _wanted = {};
    _pos = {};
    _colors = {};
    _block = null;
    _blockMaterial = null;
    _scene = null;
  }
}

/// The pieces of one wall tile: the node that holds them, each with its shape and slope, and how high the models stand.
class _Built {
  final Node root;
  final List<(Node, WallPiece, double, double)> pieces;
  final double top;
  const _Built(this.root, this.pieces, this.top);
}
