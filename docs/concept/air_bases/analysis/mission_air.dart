// How many aircraft the 30 modern-era campaign missions start with, and where they stand (ConceptAirBases, 2.1).
// Copy into packages/game_scenarios/test/ and run there: dart run test/mission_air.dart
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:game_world/game_world.dart';
// ignore: implementation_imports
import 'package:game_scenarios/src/campaign/sketch.dart';

void main() {
  final dist = <int>[];
  var missions = 0, withAir = 0, offBase = 0, aircraft = 0, away = 0;
  for (final m in [...ww1Missions, ...ww2Missions, ...modernMissions]) {
    missions++;
    Campaign.install();
    final p = m.start as PlacedStart;
    Maps.register(p.mapId, SketchWorld(p.rows));
    final s = ScenarioStart.build(m.resolve(const GameSetup()), worldSeed: 1).state;
    final air = s.units.where((u) => u.isAir && !u.spec.expendable).toList();
    if (air.isEmpty) continue;
    withAir++;
    var bad = 0, noBase = 0;
    for (final u in air) {
      aircraft++;
      final bases = [
        for (final b in s.buildings) if (b.type == BuildingType.airfield && b.ownerID == u.ownerID) b.position,
        for (final c in s.units) if (c.spec.hangar > 0 && c.ownerID == u.ownerID) c.position,
      ];
      if (bases.isEmpty) noBase++;
      if (!bases.contains(u.position)) bad++;
      if (bases.isNotEmpty) { final d = bases.map((p) => p.manhattanDistance(u.position)).reduce((a, b) => a < b ? a : b); dist.add(d); if (d > u.spec.fuel) print("  far: ${m.id} ${u.type.name} $d > ${u.spec.fuel}"); }
    }
    // Room with D-29: 8 seats on a level-1 airfield, one more per level, 5 on a carrier.
    for (final owner in {for (final u in air) u.ownerID}) {
      final n = air.where((u) => u.ownerID == owner).length;
      final room = s.buildings
              .where((b) => b.type == BuildingType.airfield && b.ownerID == owner)
              .fold<int>(0, (sum, b) => sum + 7 + b.level) +
          5 * s.units.where((c) => c.spec.hangar > 0 && c.ownerID == owner).length;
      if (n > room) print('  too many: ${m.id} $owner has $n aircraft for $room seats');
    }
    away += bad;
    if (bad > 0) offBase++;
    print('${m.id}: ${air.length} aircraft, $bad not standing on an own base, $noBase whose owner has no base');
  }
  print('missions $missions, with aircraft at start $withAir, aircraft $aircraft, not on a base $away (in $offBase missions)');
  dist.sort();
  print("distance to nearest base: median ${dist[dist.length ~/ 2]}, max ${dist.last}");
}
