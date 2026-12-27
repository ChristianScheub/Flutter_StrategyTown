import 'dart:math' as math;
import 'dart:ui';

import 'package:game_core/game_core.dart';

import '../camera/iso_camera.dart';
import '../input/tap_resolver.dart';
import 'list_match.dart';
import 'scene_detail.dart';
import 'terrain_field.dart';
import 'air_bases_view.dart';
import 'troop_badge.dart';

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

  /// A unit in the water on its own ([SwimRules]): drawn with a waterline.
  final bool swimming;

  /// Area that reacts to a tap, in base pixels.
  final Rect hitBox;

  /// Drawing order: smaller first.
  final double order;

  /// For a wall: the walls and towers next to it that it joins.
  final List<WallLink> links;

  /// On the front figure of an owner's first troop on a tile: how many of
  /// the owner's units stand on the tile, and how many of them can still
  /// act (1 and 0 on every other figure).
  final int stackCount;
  final int stackReady;

  /// The model last played for it, kept by [ModelPainter] (not part of what
  /// the object is).
  Object? drawn;

  SceneObject({
    required this.kind,
    required this.id,
    required this.position,
    required this.own,
    this.unit,
    this.building,
    required this.ground,
    this.lift = 0,
    this.swimming = false,
    required this.hitBox,
    required this.order,
    this.links = const [],
    this.stackCount = 1,
    this.stackReady = 0,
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
        stackCount: stackCount,
        stackReady: stackReady,
      );
}

/// What [SceneLayout.layout] keeps from one state of the game to the next: the heights of the tiles and the object of each
/// building, for a game has thousands of them and few change in a round. What is made with a cache is the same as without.
class SceneCache {
  Object? _terrain;
  final Map<int, double> _heights = {};

  /// The buildings of the last layout (own, then enemy) and their objects, place by place.
  final List<List<Building>> _lists = [const [], const []];
  final List<List<SceneObject>> _objects = [const [], const []];

  /// The walls and towers of the last layout by their tile: what a wall next to them joins.
  Map<int, Building> _defences = const {};

  /// Empties the cache unless it was filled on the terrain [terrain], which must change with the kind of any tile.
  void _use(Object terrain) {
    if (terrain == _terrain) return;
    _terrain = terrain;
    _heights.clear();
    _lists.fillRange(0, 2, const []);
    _objects.fillRange(0, 2, const []);
    _defences = const {};
  }

  /// The tiles next to which the walls join something else than the last time: a wall or tower came, went or changed hands.
  Set<int> _changedAround(Map<int, Building> now) {
    final changed = <int>{};
    void around(Building b) {
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          changed.add(Position.hashKey(b.position.x + dx, b.position.y + dy));
        }
      }
    }

    var found = 0;
    for (final entry in now.entries) {
      final b = entry.value, was = _defences[entry.key];
      if (was != null) found++;
      // (the same owner and width of join: a wall that was hit joins as it did)
      if (was == null || (!identical(was, b) && (was.ownerID != b.ownerID || (was.type == BuildingType.wall) != (b.type == BuildingType.wall)))) {
        around(b);
      }
    }
    if (found != _defences.length) {
      for (final entry in _defences.entries) {
        if (!now.containsKey(entry.key)) around(entry.value);
      }
    }
    _defences = now;
    return changed;
  }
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

  /// Where the figures of a troop stand around its place: the front one,
  /// then two behind it. More units are shown by the count, not by figures.
  static const List<Offset> _formation = [Offset(0, 4), Offset(-6.5, -2), Offset(6.5, -2)];

  /// Where a lone troop stands on a building's tile, from the tile's centre
  /// in base pixels: about a third of a tile towards the front right corner.
  static const double buildingSideX = 14, buildingSideY = 8;

  /// The most figures a troop is drawn with.
  static int get troopFigures => _formation.length;

  /// Between the troops of one tile, and the most room they take together.
  static const double troopSpacing = 20, troopRow = 44;

  /// The height of the count drawn above a troop, in base pixels at zoom 1.
  static const double badgeHeight = TroopBadge.height;

  /// Everything of the lists that can show for [camera] (all of it if null).
  static List<SceneObject> build({
    required TerrainField field,
    required List<Unit> units,
    required List<Building> buildings,
    List<Unit> enemyUnits = const [],
    List<Building> enemyBuildings = const [],
    List<Position> mines = const [],
    IsoCamera? camera,
    String? selectedUnitId,
    Set<String> passengers = const {},
  }) =>
      visible(
          layout(
            field: field,
            units: units,
            buildings: buildings,
            enemyUnits: enemyUnits,
            enemyBuildings: enemyBuildings,
            mines: mines,
            selectedUnitId: selectedUnitId,
            passengers: passengers,
          ),
          camera);

  /// What of [layout] can show for [camera] (all of it if null), in drawing
  /// order. The same as laying out only what shows: an object's place does
  /// not depend on the tiles off the screen.
  ///
  /// With [detail] (a zoom), only what shows at that zoom (see [SceneDetail]; the ids in [keep] are shown whatever the zoom: the
  /// selected unit and building).
  static List<SceneObject> visible(List<SceneObject> all, IsoCamera? camera, {double? detail, Set<String> keep = const {}}) {
    // (the screen is worked out once, not for each of some thousand objects)
    final screen = camera?.visibleBase;
    final out = screen == null
        ? [...all]
        : [
            for (final o in all)
              if (IsoCamera.tileShowsIn(screen, o.position.x, o.position.y, maxZ: TerrainField.maxHeight, above: 80) &&
                  (detail == null || keep.contains(o.id) || SceneDetail.shows(o, detail)))
                o,
          ];
    out.sort((a, b) => a.order.compareTo(b.order));
    return out;
  }

  /// Everything of the lists, not yet in drawing order (see [visible]).
  static List<SceneObject> layout({
    required TerrainField field,
    required List<Unit> units,
    required List<Building> buildings,
    List<Unit> enemyUnits = const [],
    List<Building> enemyBuildings = const [],
    List<Position> mines = const [],
    String? selectedUnitId,
    Set<String> passengers = const {},
    SceneCache? cache,
    Object terrain = 0,
  }) {
    final out = <SceneObject>[];
    cache?._use(terrain);
    final heights = cache?._heights ?? <int, double>{};
    double h(Position p) => heights[Position.hashKey(p.x, p.y)] ??= field.standHeight(p.x, p.y);

    // Walls join the walls and towers of the same owner next to them.
    final defences = <int, Building>{
      for (final list in [buildings, enemyBuildings])
        for (final b in list)
          if (_joins(b.type)) Position.hashKey(b.position.x, b.position.y): b,
    };
    final changed = cache?._changedAround(defences);
    List<WallLink> linksOf(Building b) {
      final out = <WallLink>[];
      Building? at(int dx, int dy) => defences[Position.hashKey(b.position.x + dx, b.position.y + dy)];
      bool wallAt(int dx, int dy) {
        final n = at(dx, dy);
        return n != null && n.ownerID == b.ownerID;
      }

      for (final (dx, dy) in _around) {
        final n = at(dx, dy);
        if (n == null || n.ownerID != b.ownerID) continue;
        // Across a corner only if the two tiles beside it do not join already.
        if (dx != 0 && dy != 0 && (wallAt(dx, 0) || wallAt(0, dy))) continue;
        final rise = (h(n.position) - h(b.position)) * IsoProjection.heightPx * 0.5;
        out.add(WallLink(dx, dy, n.type == BuildingType.wall ? 0.5 : 0.72, rise));
      }
      return out;
    }

    for (final (side, list, own) in [(0, buildings, true), (1, enemyBuildings, false)]) {
      final match = cache == null ? null : ListMatch(cache._lists[side]);
      final made = <SceneObject>[];
      for (final b in list) {
        final at = match?.find(b) ?? -1;
        final kept = at < 0 ? null : cache!._objects[side][at];
        final wall = b.type == BuildingType.wall;
        // (a wall joins its neighbours, which may have changed though the wall has not)
        if (kept != null && (!wall || !changed!.contains(Position.hashKey(b.position.x, b.position.y)))) {
          out.add(kept);
          made.add(kept);
          continue;
        }
        final links = wall ? linksOf(b) : const <WallLink>[];
        final g = IsoProjection.toBase(b.position.x + 0.5, b.position.y + 0.5, h(b.position));
        final object = SceneObject(
          kind: SceneKind.building,
          id: b.id,
          position: b.position,
          own: own,
          building: b,
          ground: g,
          hitBox: Rect.fromLTRB(g.dx - buildingHalfWidth, g.dy - buildingHeight, g.dx + buildingHalfWidth, g.dy + 12),
          order: (b.position.x + b.position.y) * 10.0,
          links: links,
        );
        out.add(object);
        made.add(object);
      }
      // (a copy of the list: a caller may fill the same list anew)
      cache?._lists[side] = List.of(list);
      cache?._objects[side] = made;
    }
    for (final p in mines) {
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

    // The units of one owner and kind on a tile form a troop, drawn as at
    // most [troopFigures] figures in a small formation inside the tile; the
    // troops of a tile stand side by side (aircraft above them). However
    // many units there are, the tile stays readable and its neighbours stay
    // free. The selected unit is always one of the figures.
    final tiles = <Position, List<_Troop>>{};
    for (final (list, own) in [(units, true), (enemyUnits, false)]) {
      for (final u in list) {
        // Units on board are carried by their ship: not drawn, not counted.
        if (passengers.contains(u.id)) continue;
        final troops = tiles[u.position] ??= [];
        var troop = troops.where((t) => t.owner == u.ownerID && t.type == u.type).firstOrNull;
        if (troop == null) troops.add(troop = _Troop(u.ownerID, u.type, own, air: u.isAir, naval: u.isNaval));
        if (u.id == selectedUnitId) {
          troop.units.insert(0, u);
        } else {
          troop.units.add(u);
        }
      }
    }
    final buildingTiles = {for (final b in buildings) b.position, for (final b in enemyBuildings) b.position};
    final dams = {
      for (final list in [buildings, enemyBuildings])
        for (final b in list)
          if (b.type == BuildingType.dam) b.position,
    };
    for (final MapEntry(key: at, value: troops) in tiles.entries) {
      final base = IsoProjection.toBase(at.x + 0.5, at.y + 0.5, h(at));
      final ground = [for (final t in troops) if (!t.air) t];
      final air = [for (final t in troops) if (t.air) t];
      final n = ground.length;
      // Units on a building's tile stand in front of it: one troop off to
      // the front right corner, clear of the model (several side by side in
      // front), so they are easy to see and to tap.
      final g0 = !buildingTiles.contains(at)
          ? base
          : n == 1
              ? base.translate(buildingSideX, buildingSideY)
              : base.translate(0, 9);
      final spacing = n > 1 ? math.min(troopSpacing, troopRow / (n - 1)) : 0.0;
      final counted = <String>{};
      for (final troop in troops) {
        final gi = troop.air ? air.indexOf(troop) : ground.indexOf(troop);
        // Every other troop a little back when three or more share a tile;
        // aircraft to the side, above the ground troops, side by side too.
        final centre = troop.air
            ? base.translate(9 + gi * 16.0, -gi * 4.0)
            : g0.translate((gi - (n - 1) / 2) * spacing, n > 2 ? (gi.isOdd ? -3.0 : 3.0) : 0.0);
        // The count of all the owner's units here, on its first troop.
        var count = 1, ready = 0;
        if (counted.add(troop.owner)) {
          count = 0;
          for (final t in troops) {
            if (t.owner != troop.owner) continue;
            count += t.units.length;
            ready += t.units.where((u) => u.actionsLeft > 0).length;
          }
        }
        final shown = math.min(troop.units.length, _formation.length);
        // Ships are wider: their formation is spread further.
        final spread = troop.naval ? 2.2 : 1.0;
        for (var k = 0; k < shown; k++) {
          final u = troop.units[k];
          final g = shown > 1 ? centre + _formation[k] * spread : centre;
          final hw = troop.naval ? shipHalfWidth : unitHalfWidth;
          final ht = troop.naval ? shipHeight : unitHeight;
          final lift = troop.air ? airLift : 0.0;
          final carries = k == 0 && count > 1;
          out.add(SceneObject(
            kind: SceneKind.unit,
            id: u.id,
            position: at,
            own: troop.own,
            unit: u,
            ground: g,
            lift: lift,
            swimming: u.spec.amphibious && field.tileAt(at.x, at.y).type == TileType.water && !dams.contains(at),
            // The count above the front figure can be tapped too.
            hitBox: Rect.fromLTRB(g.dx - hw, g.dy - lift - ht - (carries ? badgeHeight + 4 : 0), g.dx + hw, g.dy - lift + 6),
            // The front figure over the two behind it; aircraft over all.
            order: (troop.air ? 1e9 : 0) + (at.x + at.y) * 10.0 + 5 + (k == 0 ? 0.01 : 0) + gi * 0.001,
            stackCount: k == 0 ? count : 1,
            stackReady: k == 0 ? ready : 0,
          ));
        }
      }
    }
    return out;
  }

  /// Where the number of aircraft of each base goes: the object of the airfield or carrier in [scene] and the point above
  /// it, in base pixels.
  static List<(AirBaseBadge, SceneObject, Offset)> airBadgeAnchors(List<SceneObject> scene, List<AirBaseBadge> bases) {
    if (bases.isEmpty) return const [];
    final at = {for (final b in bases) b.at: b};
    final out = <(AirBaseBadge, SceneObject, Offset)>[];
    for (final o in scene) {
      final badge = at[o.position];
      if (badge == null) continue;
      final Offset? home;
      if (o.building case final b? when b.type == BuildingType.airfield && b.ownerID == badge.lead.ownerID) {
        home = o.ground.translate(0, -buildingHeight * 0.75);
      } else if (o.unit case final u? when u.spec.hangar > 0 && u.ownerID == badge.lead.ownerID) {
        home = o.anchor.translate(0, -shipHeight - badgeHeight);
      } else {
        home = null;
      }
      if (home == null) continue;
      out.add((badge, o, home));
      at.remove(o.position);
    }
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

/// The ground units of one owner and kind on one tile.
class _Troop {
  final String owner;
  final UnitType type;
  final bool own;
  final bool air;
  final bool naval;
  final List<Unit> units = [];

  _Troop(this.owner, this.type, this.own, {required this.air, required this.naval});
}
