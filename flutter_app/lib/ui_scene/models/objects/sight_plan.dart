import 'dart:math' as math;

import 'package:game_core/game_core.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../../camera/view_geometry.dart';

/// Keeps units in sight around buildings (pure, no engine). A unit on a building's tile does not stand inside the model
/// but in front of it, toward the camera ([stepFor]); a building on another tile that would still hide a unit or its ring
/// turns see-through ([coveringBuildings]).

/// How far (tiles, along +x and along +y: straight down the screen) a unit on a building's tile steps forward: onto the
/// tile's front corner, where the models leave their yard open (stalls and houses stand closer to the middle).
const double buildingStep = 0.4;

/// How far above the ground under the building a unit there stands: models have a floor plate, and the ground may fall
/// away toward the corner.
const double buildingFloor = 0.03;

/// How high a wall piece with a unit on it is drawn: a low parapet, about a third of the wall, on which the unit
/// stands (it does not step forward, or a defender would seem to stand outside). The same for straight pieces and
/// towers, so that they join cleanly.
const double parapetHeight = 0.15;

/// [buildingStep] on the tile of a building of [kind]; 0 where there is none or it is a wall (a defender does not seem to
/// stand outside it).
double stepFor(String? kind) => kind == null || kind == BuildingType.wall.name ? 0 : buildingStep;

/// The step of the tiles that have one of [buildings].
Map<Position, double> unitSteps(Iterable<Building> buildings) => {
      for (final b in buildings)
        if (stepFor(b.type.name) > 0) b.position: buildingStep,
    };

/// The place of a unit among several on a building tile, from its place [o] on a free tile: the formation is drawn
/// together, mostly in depth, so that it stays on the tile's front corner and does not reach into the next tile.
math.Point<double> frontSpread(math.Point<double> o) {
  const r = math.sqrt1_2;
  final across = (o.x - o.y) * r * 0.5, depth = (o.x + o.y) * r * 0.25;
  return math.Point((across + depth) * r, (depth - across) * r);
}

/// The room a building takes, for [coveringBuildings]: a square column around its tile's centre.
class CoverBox {
  final double x, z, bottom, top, half;
  const CoverBox({required this.x, required this.z, required this.bottom, required this.top, required this.half});
}

/// A unit as [coveringBuildings] sees it: where it is drawn (world) and on which tile it is.
class SightUnit {
  final double x, y, z;
  final Position tile;
  const SightUnit(this.x, this.y, this.z, this.tile);
}

/// The height a unit drawn at ([x], [z]) stands at. Near the front corner of a building's tile (see [buildingStep])
/// that is the building's floor, where the ground there lies lower; on a tile of [parapets] it is the top of the lowered
/// wall. Both are blended by the distance, so that a unit walking there does not jump. [ground] is the height of the
/// terrain, [steps] the step of the tiles with a building.
double standHeight(double x, double z, Map<Position, double> steps, double Function(double x, double z) ground,
    {Set<Position> parapets = const {}}) {
  final here = ground(x, z);
  var height = here;
  // [near]: the distance up to which the unit is fully there; it has none of it half a tile further.
  void raise(bool Function(Position p) has, double toward, double near, double above) {
    final cx = (x - toward).round(), cz = (z - toward).round();
    for (var dx = -1; dx <= 1; dx++) {
      for (var dz = -1; dz <= 1; dz++) {
        final tx = cx + dx, tz = cz + dz;
        if (!has(Position(x: tx, y: tz))) continue;
        final ox = x - tx - toward, oz = z - tz - toward;
        final weight = ((near + 0.5 - math.sqrt(ox * ox + oz * oz)) / 0.5).clamp(0.0, 1.0);
        if (weight == 0) continue;
        final floor = math.max(here, ground(tx.toDouble(), tz.toDouble())) + above;
        height = math.max(height, here + (floor - here) * weight);
      }
    }
  }

  if (steps.isNotEmpty) raise(steps.containsKey, buildingStep, 0.15, buildingFloor);
  if (parapets.isNotEmpty) raise(parapets.contains, 0, 0.3, parapetHeight);
  return height;
}

/// The height an aircraft's place is raised to at ([x], [z]) to clear the roofs ([roofs]: the top of the building on a
/// tile), at least [over] (its height over open ground); blended toward the next tiles, so that it rises and sinks as
/// it flies.
double overRoofs(double x, double z, double over, Map<Position, double> roofs) {
  var at = over;
  for (var dx = -1; dx <= 1; dx++) {
    for (var dz = -1; dz <= 1; dz++) {
      final tx = x.round() + dx, tz = z.round() + dz;
      final top = roofs[Position(x: tx, y: tz)];
      if (top == null) continue;
      final ox = x - tx, oz = z - tz;
      final weight = ((1 - math.sqrt(ox * ox + oz * oz)) / 0.6).clamp(0.0, 1.0);
      at = math.max(at, over + (top - 0.2 - over) * weight);
    }
  }
  return at;
}

/// The buildings that hide a unit or its ring: those between it and the camera. The building on a unit's own tile never
/// counts for that unit (the unit stands in front of it). [boxes] is by the building's tile; [eye] is where the camera
/// is (toward the screen's edges its look differs much from the one at the middle).
Set<Position> coveringBuildings(Iterable<SightUnit> units, Map<Position, CoverBox> boxes, {vm.Vector3? eye}) {
  final out = <Position>{};
  for (final u in units) {
    // The camera stands toward +x and +y: only buildings on that side can be in the way.
    for (var dx = -2; dx <= 3; dx++) {
      for (var dy = -2; dy <= 3; dy++) {
        if ((dx == 0 && dy == 0) || dx + dy < 0) continue;
        final p = Position(x: u.tile.x + dx, y: u.tile.y + dy);
        final box = boxes[p];
        if (box == null || out.contains(p)) continue;
        var hidden = 0;
        for (final s in _samples) {
          final x = u.x + s.$1, y = u.y + s.$2, z = u.z + s.$3;
          final toCamera = eye == null ? -ViewGeometry.forward : (eye - vm.Vector3(x, y, z)).normalized();
          if (_blocked(x, y, z, toCamera, box)) hidden++;
        }
        if (hidden >= 2) out.add(p);
      }
    }
  }
  return out;
}

/// Points of a unit that should be seen: ring (middle, both sides, front) and figure.
const List<(double, double, double)> _samples = [
  (0, 0.03, 0),
  (0.16, 0.03, -0.16),
  (-0.16, 0.03, 0.16),
  (0.16, 0.03, 0.16),
  (0, 0.18, 0),
  (0, 0.32, 0),
];

/// Whether the line from the point to the camera goes through [box].
bool _blocked(double x, double y, double z, vm.Vector3 toCamera, CoverBox box) {
  var near = 0.0, far = double.infinity;
  bool slab(double from, double step, double low, double high) {
    final a = (low - from) / step, b = (high - from) / step;
    near = math.max(near, math.min(a, b));
    far = math.min(far, math.max(a, b));
    return near <= far;
  }

  return slab(x, toCamera.x, box.x - box.half, box.x + box.half) &&
      slab(y, toCamera.y, box.bottom, box.top) &&
      slab(z, toCamera.z, box.z - box.half, box.z + box.half);
}

/// The tiles with a unit on the ground that the player sees: the wall piece on such a tile is lowered to a parapet.
/// An opponent's unit counts only in sight.
Set<Position> wallUnitTiles({
  required Iterable<Unit> units,
  required Iterable<Unit> enemyUnits,
  bool Function(Position p)? inSight,
  bool Function(Position p)? explored,
}) {
  bool seen(Position p) => inSight != null ? inSight(p) : explored == null || explored(p);
  return {
    for (final u in units)
      if (!u.isAir) u.position,
    for (final u in enemyUnits)
      if (!u.isAir && seen(u.position)) u.position,
  };
}
