import 'dart:math' as math;

import 'package:game_core/game_core.dart';

import '../../terrain/terrain_height.dart';

/// Pure logic of the objects layer (no engine): which buildings and units are
/// shown, which are created or removed, how units glide and spread. Everything
/// here is plain Dart so it can be tested without the GPU.

/// A building as the layer needs it.
class BuildingView {
  final String id;

  /// `building.type.name`, the kind the model table is asked for.
  final String kind;
  final int level;
  final int x;
  final int y;
  final String ownerId;
  final bool own;

  /// An opponent's building known only from afar (remembered): drawn darker.
  final bool dimmed;

  /// The era the building is drawn in (see `BuildingEras`); null: unknown, the base model.
  final int? era;

  const BuildingView({
    required this.id,
    required this.kind,
    required this.level,
    required this.x,
    required this.y,
    required this.ownerId,
    required this.own,
    this.dimmed = false,
    this.era,
  });
}

/// A unit as the layer needs it.
class UnitView {
  final String id;
  final String kind;
  final int x;
  final int y;
  final String ownerId;
  final bool own;
  final bool dimmed;
  final bool isAir;
  final bool isNaval;

  /// In the water on its own ([SwimRules]): drawn like a swimmer.
  final bool isSwimming;

  const UnitView({
    required this.id,
    required this.kind,
    required this.x,
    required this.y,
    required this.ownerId,
    required this.own,
    this.dimmed = false,
    this.isAir = false,
    this.isNaval = false,
    this.isSwimming = false,
  });

  /// Stands on the water surface, not on the ground below it.
  bool get afloat => isNaval || isSwimming;
}

/// The model tier of a building level: 1 for levels 1-3, 2 for 4-7, 3 for 8+.
int tierForLevel(int level) => level >= 8 ? 3 : (level >= 4 ? 2 : 1);

/// The objects the map shows now. Same rules as the classic map: own things and
/// every known opponent thing are shown; an opponent thing outside the player's
/// sight is drawn dimmed (remembered). Units on board a ship or a transport
/// plane ([select]'s `passengers`) are not shown. Only what lies within [radius] tiles of
/// [center] is kept.
class ObjectsSelection {
  final List<BuildingView> buildings;
  final List<UnitView> units;
  const ObjectsSelection(this.buildings, this.units);

  static ObjectsSelection select({
    required Iterable<Building> buildings,
    required Iterable<Building> enemyBuildings,
    required Iterable<Unit> units,
    Set<String> concealed = const {},
    Set<String> passengers = const {},
    required Iterable<Unit> enemyUnits,
    required Position center,
    required double radius,
    bool Function(Position p)? inSight,
    bool Function(Position p)? explored,
    int Function(Building b)? eraOf,
    bool Function(Unit u)? swimming,
  }) {
    final r2 = radius * radius;
    bool near(Position p) {
      final dx = (p.x - center.x).toDouble(), dy = (p.y - center.y).toDouble();
      return dx * dx + dy * dy <= r2;
    }

    // Same test as the classic map: with fog of war the player's sight, else
    // what has been explored; with neither nothing is dimmed.
    bool unseen(Position p) {
      if (inSight != null) return !inSight(p);
      if (explored != null) return !explored(p);
      return false;
    }

    final bs = <BuildingView>[];
    for (final b in buildings) {
      if (!near(b.position)) continue;
      bs.add(_building(b, own: true, dimmed: false, era: eraOf?.call(b)));
    }
    for (final b in enemyBuildings) {
      if (!near(b.position)) continue;
      bs.add(_building(b, own: false, dimmed: unseen(b.position), era: eraOf?.call(b)));
    }
    final us = <UnitView>[];
    for (final u in units) {
      if (passengers.contains(u.id) || !near(u.position)) continue;
      us.add(_unit(u, own: true, dimmed: concealed.contains(u.id), swimming: swimming?.call(u) ?? false));
    }
    for (final u in enemyUnits) {
      if (passengers.contains(u.id) || !near(u.position)) continue;
      us.add(_unit(u, own: false, dimmed: unseen(u.position), swimming: swimming?.call(u) ?? false));
    }
    return ObjectsSelection(bs, us);
  }

  /// Whether units of the kind [UnitView.kind] can swim at all.
  static bool canSwimKind(String kind) => UnitSpecs.of(UnitType.values.byName(kind)).amphibious;

  static BuildingView _building(Building b, {required bool own, required bool dimmed, int? era}) => BuildingView(
        id: b.id,
        kind: b.type.name,
        level: b.level,
        x: b.position.x,
        y: b.position.y,
        ownerId: b.ownerID,
        own: own,
        dimmed: dimmed,
        era: era,
      );

  static UnitView _unit(Unit u, {required bool own, required bool dimmed, required bool swimming}) => UnitView(
        id: u.id,
        kind: u.type.name,
        x: u.position.x,
        y: u.position.y,
        ownerId: u.ownerID,
        own: own,
        dimmed: dimmed,
        isAir: u.isAir,
        isNaval: u.isNaval,
        isSwimming: swimming,
      );
}

/// What to do to make the shown objects match the wanted ones.
class Reconcile<K> {
  /// Keys to take down (gone, or their model changed).
  final List<K> remove;

  /// Keys to create now, nearest first, at most the budget.
  final List<K> create;
  const Reconcile(this.remove, this.create);
}

/// Compares what exists ([current]: key to model) with what is [wanted] and
/// says what to remove and what to create. A key whose model differs is removed
/// and created again. At most [budget] creations are returned per call, nearest
/// to [center] first, so a frame never builds many objects. [pending] holds keys
/// whose creation is already running; they are not started twice.
Reconcile<String> reconcile({
  required Map<String, String> current,
  required Map<String, String> wanted,
  required Map<String, math.Point<int>> positions,
  required math.Point<int> center,
  required int budget,
  Set<String> pending = const {},
}) {
  final remove = <String>[];
  for (final e in current.entries) {
    if (wanted[e.key] != e.value) remove.add(e.key);
  }
  final missing = <String>[
    for (final k in wanted.keys)
      if ((current[k] != wanted[k]) && !pending.contains(k)) k,
  ];
  int d(String k) {
    final p = positions[k];
    if (p == null) return 0;
    final dx = p.x - center.x, dy = p.y - center.y;
    return dx * dx + dy * dy;
  }

  missing.sort((a, b) => d(a).compareTo(d(b)));
  return Reconcile(remove, missing.take(math.max(0, budget)).toList());
}

/// Smooth glide of units between tiles.
class UnitMotion {
  /// Seconds a unit takes to glide to a new tile.
  static const double glideSeconds = 0.35;

  final Map<String, _Glide> _units = {};

  /// Tells where a unit is; call every frame with the frame time. A new unit
  /// stands where it is; a unit whose tile changed glides from where it was
  /// drawn to the new tile. [step] is how far it stands from the tile's centre
  /// along x and y (in front of a building); a change of it glides as well.
  void observe(String id, int tileX, int tileY, double time, [double step = 0]) {
    final x = tileX + step, y = tileY + step;
    final g = _units[id];
    if (g == null) {
      _units[id] = _Glide(x, y, x, y, double.negativeInfinity);
      return;
    }
    if (g.toX == x && g.toY == y) return;
    final from = _pos(g, time);
    g
      ..fromX = from.x
      ..fromY = from.y
      ..toX = x
      ..toY = y
      ..start = time;
  }

  /// The drawn position of a unit at [time] (tile coordinates, fractional).
  math.Point<double> position(String id, double time) {
    final g = _units[id];
    if (g == null) return const math.Point(0, 0);
    return _pos(g, time);
  }

  /// Whether any unit is still gliding to a new tile at [time].
  bool anyGliding(double time) {
    for (final g in _units.values) {
      if (time - g.start < glideSeconds) return true;
    }
    return false;
  }

  bool isGliding(String id, double time) {
    final g = _units[id];
    return g != null && time - g.start < glideSeconds;
  }

  /// Every unit stands on its tile (for a map that stands still).
  void settle() {
    for (final g in _units.values) {
      g.start = double.negativeInfinity;
    }
  }

  /// Forget units that are no longer shown.
  void retain(Set<String> ids) => _units.removeWhere((k, _) => !ids.contains(k));

  static math.Point<double> _pos(_Glide g, double time) {
    final t = ((time - g.start) / glideSeconds).clamp(0.0, 1.0);
    final e = t * t * (3 - 2 * t); // smoothstep: eases in and out
    return math.Point(g.fromX + (g.toX - g.fromX) * e, g.fromY + (g.toY - g.fromY) * e);
  }
}

class _Glide {
  double fromX, fromY;
  double toX, toY;
  double start;
  _Glide(this.fromX, this.fromY, this.toX, this.toY, this.start);
}

/// Offsets (in tiles) that spread [count] units on one tile so they do not
/// overlap: one stands in the middle, several on a small circle.
List<math.Point<double>> spreadOffsets(int count, {double radius = 0.2}) {
  if (count <= 1) return const [math.Point(0, 0)];
  // Few units stand in a small circle, more of them in ranks and files like a
  // formation, always inside the tile (half a tile is 0.5).
  if (count <= 4) {
    return [
      for (var i = 0; i < count; i++)
        math.Point(
          math.cos(2 * math.pi * i / count + 0.6) * radius,
          math.sin(2 * math.pi * i / count + 0.6) * radius,
        ),
    ];
  }
  final cols = math.sqrt(count * 1.3).ceil();
  final rows = (count / cols).ceil();
  final step = math.min(0.2, 0.8 / math.max(cols, rows));
  return [
    for (var i = 0; i < count; i++)
      math.Point(
        ((i % cols) - (cols - 1) / 2) * step,
        ((i ~/ cols) - (rows - 1) / 2) * step,
      ),
  ];
}

/// Radius (in tiles) of a ring that surrounds the formation of [count] units from
/// [spreadOffsets], with a margin of one unit.
double crowdRadius(int count) {
  var r = 0.0;
  for (final o in spreadOffsets(count)) {
    r = math.max(r, math.sqrt(o.x * o.x + o.y * o.y));
  }
  return r + 0.12;
}

/// For each unit its index among the units on the same tile and how many are
/// there (ordered by id so the arrangement is stable).
Map<String, (int, int)> stackSlots(Iterable<UnitView> units) {
  final byTile = <(int, int), List<String>>{};
  for (final u in units) {
    byTile.putIfAbsent((u.x, u.y), () => []).add(u.id);
  }
  final out = <String, (int, int)>{};
  for (final ids in byTile.values) {
    ids.sort();
    for (var i = 0; i < ids.length; i++) {
      out[ids[i]] = (i, ids.length);
    }
  }
  return out;
}

/// Where the owner's ring of a unit lies: how high above the unit's own place and how big (1: one unit's ring).
///
/// An aircraft has its own thinner, wider ring, which flies with it just under its body: it is not taken for the ring of
/// a ground unit on the same tile. A ground unit's ring lies on the ground; of a crowd (more than four) only the first
/// unit has one, around the whole formation ([air] rings stay one each, smaller).
///
/// A ship's ([naval]) lies on the water, over the highest wave ([shipRingLift]).
({bool visible, double lift, double scale}) teamRing(
    {required bool air, required bool modelled, required (int, int) slot, bool naval = false}) {
  final crowd = slot.$2 > 4;
  if (air) {
    // The aircraft models fly from about 0.3 above their place; the placeholder's place is already up in the air.
    return (visible: true, lift: modelled ? 0.28 : 0.05, scale: crowd ? 0.6 : 1);
  }
  return (visible: !crowd || slot.$1 == 0, lift: naval ? shipRingLift : 0.02, scale: crowd ? crowdRadius(slot.$2) / teamRingMid : 1);
}

/// How high above the water the ring of a ship lies: the waves of the water reach 0.05 above the water level, and a
/// ring under a crest looks grey there.
const double shipRingLift = 0.06;

/// How high above its unit's place the selection ring lies; a ship's over its owner's ring.
double selectionLift({required bool naval}) => naval ? shipRingLift + 0.01 : 0.03;

/// The height the owner's ring of a unit is measured from: what floats or flies has it where it is drawn ([unitY]),
/// the others on the [ground] under them.
double ringBase({required bool air, required bool afloat, required double unitY, required double ground}) =>
    air || afloat ? unitY : ground;

/// The same for the one ring of a crowd, in the middle of its tile: on the water where the crowd floats.
double crowdRingBase({required bool afloat, required double ground}) =>
    afloat ? math.max(ground, TerrainHeight.waterLevel) : ground;

/// What a crowd's radius is divided by to size its one ring (tiles): chosen so that the ring with its rim (outer radius
/// 0.305) ends where the thin ring ended before, inside the selection ring for the usual crowds.
const double teamRingMid = 0.268;
