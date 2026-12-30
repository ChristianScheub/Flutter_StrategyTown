import 'dart:math' as math;

import 'package:game_core/game_core.dart';

import '../../ui3d/input/tap_resolver.dart' show PickedKind, PickedObject;
import '../camera/view_geometry.dart';
import '../models/objects/sight_plan.dart';

/// A thing on the map a tap can land on, as a vertical cylinder standing on the
/// ground (a coarse stand-in for the model's shape).
class PickCandidate {
  final PickedKind kind;
  final String id;
  final Position position;

  /// Height of the cylinder above [lift] and its radius, in tiles.
  final double height;
  final double radius;

  /// How far above the ground it floats (aircraft).
  final double lift;

  /// How far from its tile's centre it stands, along x and y (a unit in front of a building).
  final double step;

  const PickCandidate(this.kind, this.id, this.position,
      {this.height = 1.2, this.radius = 0.4, this.lift = 0, this.step = 0});
}

/// Finds the model a ray hits. Pure; the sizes are the placeholders' sizes and
/// change with the models (see [PickSizes]).
class ObjectPicker {
  ObjectPicker._();

  /// The nearest candidate the [ray] passes through, or null. [groundAt] is the
  /// height of the ground under a candidate.
  static PickedObject? pick(MapRay ray, Iterable<PickCandidate> candidates, double Function(double x, double z) groundAt) {
    PickCandidate? best;
    var bestT = double.infinity;
    for (final c in candidates) {
      final t = _hit(ray, c, groundAt(c.position.x + c.step, c.position.y + c.step));
      if (t != null && t < bestT) {
        bestT = t;
        best = c;
      }
    }
    return best == null ? null : PickedObject(best.kind, best.id, best.position);
  }

  /// The ray parameter where it enters the cylinder, or null.
  static double? _hit(MapRay ray, PickCandidate c, double ground) {
    final cx = c.position.x + c.step, cz = c.position.y + c.step;
    final ox = ray.origin.x - cx, oz = ray.origin.z - cz;
    final dx = ray.direction.x, dz = ray.direction.z;
    final a = dx * dx + dz * dz;
    final bottom = ground + c.lift, top = bottom + c.height;
    if (a < 1e-12) return null;
    final b = 2 * (ox * dx + oz * dz);
    final k = ox * ox + oz * oz - c.radius * c.radius;
    final disc = b * b - 4 * a * k;
    if (disc < 0) return null;
    final s = math.sqrt(disc);
    final t0 = (-b - s) / (2 * a), t1 = (-b + s) / (2 * a);
    // The side wall (the nearer crossing) or the top cap.
    for (final t in [t0, t1]) {
      if (t < 0) continue;
      final y = ray.origin.y + ray.direction.y * t;
      if (y >= bottom && y <= top) return t;
    }
    // Looking from above: the ray enters through the top cap.
    final tt = ray.tAtHeight(top);
    if (tt != null) {
      final p = ray.at(tt);
      final ddx = p.x - cx, ddz = p.z - cz;
      if (ddx * ddx + ddz * ddz <= c.radius * c.radius) return tt;
    }
    return null;
  }
}

/// Sizes of the pick cylinders per kind (tiles).
class PickSizes {
  PickSizes._();
  static const double buildingHeight = 1.6, buildingRadius = 0.7;
  static const double unitHeight = 0.9, unitRadius = 0.35;
  static const double airLift = 1.5;

  /// The drawn figure of a unit, tighter than [unitHeight] and [unitRadius]: a tap on it is a tap on the unit.
  static const double figureHeight = 0.5, figureRadius = 0.24;
}

/// The candidates of the game: own and enemy buildings and units. An enemy
/// thing is pickable only where [inSight] says it is seen.
List<PickCandidate> pickCandidates({
  required List<Unit> units,
  required List<Building> buildings,
  List<Unit> enemyUnits = const [],
  List<Building> enemyBuildings = const [],
  bool Function(Position p)? inSight,
  Set<String> passengers = const {},
}) {
  bool seen(Position p) => inSight == null || inSight(p);
  // Units on a building's tile stand in front of it (not aircraft and ships).
  final steps = unitSteps([...buildings, ...enemyBuildings]);
  double stepOf(Unit u) => u.isAir || u.isNaval ? 0 : steps[u.position] ?? 0;
  return [
    for (final b in buildings)
      PickCandidate(PickedKind.ownBuilding, b.id, b.position,
          height: PickSizes.buildingHeight, radius: PickSizes.buildingRadius),
    for (final b in enemyBuildings)
      if (seen(b.position))
        PickCandidate(PickedKind.enemyBuilding, b.id, b.position,
            height: PickSizes.buildingHeight, radius: PickSizes.buildingRadius),
    for (final u in units)
      // (a unit on board is not drawn: the tap reaches its carrier)
      if (!passengers.contains(u.id))
        PickCandidate(PickedKind.ownUnit, u.id, u.position,
            height: PickSizes.unitHeight, radius: PickSizes.unitRadius, lift: u.isAir ? PickSizes.airLift : 0, step: stepOf(u)),
    for (final u in enemyUnits)
      if (seen(u.position) && !passengers.contains(u.id))
        PickCandidate(PickedKind.enemyUnit, u.id, u.position,
            height: PickSizes.unitHeight, radius: PickSizes.unitRadius, lift: u.isAir ? PickSizes.airLift : 0, step: stepOf(u)),
  ];
}


/// The units of [candidates] on the ground as tight as they are drawn. Aircraft are left out: their pick column reaches
/// far above the model and must not take the taps meant for the ground behind it.
List<PickCandidate> figureCandidates(Iterable<PickCandidate> candidates) => [
      for (final c in candidates)
        if ((c.kind == PickedKind.ownUnit || c.kind == PickedKind.enemyUnit) && c.lift == 0)
          PickCandidate(c.kind, c.id, c.position,
              height: PickSizes.figureHeight, radius: PickSizes.figureRadius, lift: c.lift, step: c.step),
    ];

/// [candidates] with the units lifted onto the floor of a building or the parapet they stand on (see [standHeight]).
List<PickCandidate> onFloors(
    List<PickCandidate> candidates, Map<Position, double> steps, double Function(double x, double z) ground,
    {Set<Position> parapets = const {}}) {
  return [
    for (final c in candidates)
      if ((c.step == 0 && !parapets.contains(c.position)) || c.lift != 0 || c.kind == PickedKind.ownBuilding || c.kind == PickedKind.enemyBuilding)
        c
      else
        PickCandidate(c.kind, c.id, c.position,
            height: c.height,
            radius: c.radius,
            step: c.step,
            lift: standHeight(c.position.x + c.step, c.position.y + c.step, steps, ground, parapets: parapets) -
                ground(c.position.x + c.step, c.position.y + c.step)),
  ];
}
