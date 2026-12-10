import 'dart:ui';

import 'package:game_core/game_core.dart';

import '../camera/iso_camera.dart';
import '../input/tap_resolver.dart';
import 'terrain_field.dart';

enum SceneKind { building, unit, mine }

/// A wall joins a neighbour: towards tile (+dx, +dy), [reach] tiles long
/// (to the shared edge, or further into a tower), ending [rise] base
/// pixels higher than it starts.
class WallLink {
  final int dx, dy;
  final double reach;
  final double rise;

  const WallLink(this.dx, this.dy, this.reach, this.rise);
}

/// One thing standing on the map, placed in base pixels.
class SceneObject {
  final SceneKind kind;
  final String id;
  final Position position;

  /// Belongs to the player whose turn it is.
  final bool own;
  final Unit? unit;
  final Building? building;

  /// Point on the ground (height included) where it stands.
  final Offset ground;

  /// Pixels it floats above [ground] (aircraft).
  final double lift;

  /// Area that reacts to a tap, in base pixels.
  final Rect hitBox;

  /// Drawing order: smaller first.
  final double order;

  /// For a wall: the walls and towers next to it that it joins.
  final List<WallLink> links;

  const SceneObject({
    required this.kind,
    required this.id,
    required this.position,
    required this.own,
    this.unit,
    this.building,
    required this.ground,
    this.lift = 0,
    required this.hitBox,
    required this.order,
    this.links = const [],
  });

  bool get isAir => unit?.isAir ?? false;

  /// Where the model is drawn from (on the ground, or in the air).
  Offset get anchor => ground.translate(0, -lift);

  /// The same object drawn [by] further and [lift] higher (for animations).
  SceneObject moved(Offset by, {double lift = 0}) => SceneObject(
        kind: kind,
        id: id,
        position: position,
        own: own,
        unit: unit,
        building: building,
        ground: ground + by,
        lift: this.lift + lift,
        hitBox: hitBox.shift(by).translate(0, -lift),
        order: order,
        links: links,
      );
}

/// Places units, buildings and mines on the terrain. Pure: the same input
/// gives the same scene.
class SceneLayout {
  SceneLayout._();

  /// Size of the models, in base pixels (half width, height).
  static const double buildingHalfWidth = 26, buildingHeight = 46;
  static const double unitHalfWidth = 11, unitHeight = 26;
  static const double shipHalfWidth = 17, shipHeight = 24;
  static const double airLift = 26;

  /// Everything of the lists that can show for [camera] (all of it if null).
  static List<SceneObject> build({
    required TerrainField field,
    required List<Unit> units,
    required List<Building> buildings,
    List<Unit> enemyUnits = const [],
    List<Building> enemyBuildings = const [],
    List<Position> mines = const [],
    IsoCamera? camera,
  }) {
    bool shows(Position p) => camera == null || camera.tileMayShow(p.x, p.y, maxZ: TerrainField.maxHeight, above: 80);
    final out = <SceneObject>[];
    final heights = <Position, double>{};
    double h(Position p) => heights[p] ??= field.standHeight(p.x, p.y);

    // Walls join the walls and towers of the same owner next to them.
    final defences = <Position, Building>{
      for (final list in [buildings, enemyBuildings])
        for (final b in list)
          if (_joins(b.type)) b.position: b,
    };
    List<WallLink> linksOf(Building b) {
      final out = <WallLink>[];
      bool wallAt(int dx, int dy) {
        final n = defences[Position(x: b.position.x + dx, y: b.position.y + dy)];
        return n != null && n.ownerID == b.ownerID;
      }

      for (final (dx, dy) in _around) {
        final n = defences[Position(x: b.position.x + dx, y: b.position.y + dy)];
        if (n == null || n.ownerID != b.ownerID) continue;
        // Across a corner only if the two tiles beside it do not join already.
        if (dx != 0 && dy != 0 && (wallAt(dx, 0) || wallAt(0, dy))) continue;
        final rise = (h(n.position) - h(b.position)) * IsoProjection.heightPx * 0.5;
        out.add(WallLink(dx, dy, n.type == BuildingType.wall ? 0.5 : 0.72, rise));
      }
      return out;
    }

    for (final (list, own) in [(buildings, true), (enemyBuildings, false)]) {
      for (final b in list) {
        if (!shows(b.position)) continue;
        final g = IsoProjection.toBase(b.position.x + 0.5, b.position.y + 0.5, h(b.position));
        out.add(SceneObject(
          kind: SceneKind.building,
          id: b.id,
          position: b.position,
          own: own,
          building: b,
          ground: g,
          hitBox: Rect.fromLTRB(g.dx - buildingHalfWidth, g.dy - buildingHeight, g.dx + buildingHalfWidth, g.dy + 12),
          order: (b.position.x + b.position.y) * 10.0,
          links: b.type == BuildingType.wall ? linksOf(b) : const [],
        ));
      }
    }
    for (final p in mines) {
      if (!shows(p)) continue;
      final g = IsoProjection.toBase(p.x + 0.5, p.y + 0.5, 0);
      out.add(SceneObject(
        kind: SceneKind.mine,
        id: 'mine:${p.x},${p.y}',
        position: p,
        own: true,
        ground: g,
        hitBox: Rect.zero,
        order: (p.x + p.y) * 10.0 + 1,
      ));
    }

    // Ground units sharing a tile stand side by side.
    final ground = <Position, int>{};
    final crowd = <Position, int>{};
    for (final u in [...units, ...enemyUnits]) {
      if (!u.isAir) crowd[u.position] = (crowd[u.position] ?? 0) + 1;
    }
    final buildingTiles = {for (final b in buildings) b.position, for (final b in enemyBuildings) b.position};
    for (final (list, own) in [(units, true), (enemyUnits, false)]) {
      for (final u in list) {
        if (!shows(u.position)) continue;
        final air = u.isAir;
        var g = IsoProjection.toBase(u.position.x + 0.5, u.position.y + 0.5, h(u.position));
        final onBuilding = buildingTiles.contains(u.position);
        if (!air) {
          final n = crowd[u.position] ?? 1;
          final i = ground[u.position] = (ground[u.position] ?? -1) + 1;
          if (n > 1) g = g.translate((i - (n - 1) / 2) * 13, 0);
          // A unit in front of the building on its tile.
          if (onBuilding) g = g.translate(0, 9);
        } else {
          g = g.translate(9, 0);
        }
        final naval = u.isNaval;
        final hw = naval ? shipHalfWidth : unitHalfWidth;
        final ht = naval ? shipHeight : unitHeight;
        final lift = air ? airLift : 0.0;
        out.add(SceneObject(
          kind: SceneKind.unit,
          id: u.id,
          position: u.position,
          own: own,
          unit: u,
          ground: g,
          lift: lift,
          hitBox: Rect.fromLTRB(g.dx - hw, g.dy - lift - ht, g.dx + hw, g.dy - lift + 6),
          order: air ? 1e9 + (u.position.x + u.position.y) * 10.0 : (u.position.x + u.position.y) * 10.0 + 5,
        ));
      }
    }
    out.sort((a, b) => a.order.compareTo(b.order));
    return out;
  }

  /// The front-most object whose model is drawn at [base], if any.
  static bool _joins(BuildingType t) =>
      t == BuildingType.wall ||
      t == BuildingType.defensiveTower ||
      t == BuildingType.flakTower ||
      t == BuildingType.fortress ||
      t == BuildingType.cityCenter;

  static const _around = [(1, 0), (0, 1), (-1, 0), (0, -1), (1, 1), (-1, 1), (-1, -1), (1, -1)];

  static PickedObject? hit(List<SceneObject> scene, Offset base) {
    for (var i = scene.length - 1; i >= 0; i--) {
      final o = scene[i];
      if (o.kind == SceneKind.mine || !o.hitBox.contains(base)) continue;
      final kind = switch ((o.kind, o.own)) {
        (SceneKind.unit, true) => PickedKind.ownUnit,
        (SceneKind.unit, false) => PickedKind.enemyUnit,
        (SceneKind.building, true) => PickedKind.ownBuilding,
        _ => PickedKind.enemyBuilding,
      };
      return PickedObject(kind, o.id, o.position);
    }
    return null;
  }
}
