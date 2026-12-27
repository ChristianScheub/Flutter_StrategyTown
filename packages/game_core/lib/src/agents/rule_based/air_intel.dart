import 'dart:math' as math;

import '../../models/buildings/building.dart';
import '../../models/map/position.dart';
import '../../models/units/air_order.dart';
import '../../models/units/unit.dart';
import '../../models/units/unit_spec.dart';
import 'ai_view.dart';

/// What a computer player remembers of the enemy's aircraft (concept "Air force with home bases", 6.5, D-36): the ones
/// it saw or met in the last [memoryRounds] rounds and where they struck. A bomber that flies from out of sight is
/// gone again before the player's turn, so what is in sight then says little. All of it is read from the state the
/// player sees (the round's flights and the units), so a loaded game soon knows it again.
class AirIntel {
  static const int memoryRounds = 10;

  /// How near a place an enemy aircraft has to be in sight, and how near it one has to have struck, for a patrol there.
  static const int sightReach = 12, struckReach = 6;

  /// Per enemy and type of aircraft, how many were seen at least in each round (an aircraft flies once a round).
  final Map<(String, UnitType), Map<int, int>> _counts = {};

  /// The places enemy aircraft struck, with the last round they did.
  final Map<Position, int> _struck = {};

  /// Reads what [v] shows. Reading the same state again changes nothing.
  void note(AiView v) {
    final turn = v.turn;
    bool recent(int round) => turn - round < memoryRounds;
    final now = <((String, UnitType), int), int>{};
    void count(String owner, UnitType type, int round, int more) {
      if (UnitSpecs.of(type).expendable) return;
      final key = ((owner, type), round);
      now[key] = (now[key] ?? 0) + more;
    }

    for (final u in v.visibleEnemyUnits) {
      if (u.isAir) count(u.ownerID, u.type, turn, 1);
    }
    // Added to what the flights of this round show only as far as it is more (they may be the same aircraft).
    final sighted = {...now};
    now.clear();
    final met = <String>{};
    for (final f in v.state.events.airFlights) {
      if (!recent(f.round)) continue;
      if (v.opponents.contains(f.owner)) {
        count(f.owner, f.unitType, f.round, f.count);
        if (f.order == AirOrder.attack) _struck[f.to] = math.max(_struck[f.to] ?? 0, f.round);
      } else if (f.owner == v.me) {
        // Enemy fighters that intercepted a flight of mine.
        for (final hit in f.hits) {
          if (!v.opponents.contains(hit.shooterOwner) || !met.add('${f.round} ${hit.shooterId}')) continue;
          final type = UnitType.values.asNameMap()[hit.shooterType];
          if (type != null && UnitSpecs.of(type).domain == UnitDomain.air) count(hit.shooterOwner, type, f.round, 1);
        }
      }
    }
    for (final seen in [sighted, now]) {
      for (final MapEntry(key: (kind, round), value: n) in seen.entries) {
        final rounds = _counts[kind] ??= {};
        rounds[round] = math.max(rounds[round] ?? 0, n);
      }
    }
    for (final rounds in _counts.values) {
      rounds.removeWhere((round, _) => !recent(round));
    }
    _counts.removeWhere((_, rounds) => rounds.isEmpty);
    _struck.removeWhere((_, round) => !recent(round));
  }

  /// The enemy aircraft known of: of each enemy and type, the most seen in one round.
  int get aircraft => _counts.values.fold(0, (sum, rounds) => sum + rounds.values.reduce(math.max));

  /// Whether enemy aircraft were seen or met lately, or struck somewhere.
  bool get any => _counts.isNotEmpty || _struck.isNotEmpty;

  /// Whether there is an enemy air force to reckon with: aircraft seen lately, or an enemy airfield.
  bool airSeen(AiView v) =>
      any || v.visibleEnemyUnits.any((u) => u.isAir) || v.anyVisibleEnemyBuilding((b) => b.type == BuildingType.airfield);

  /// Flak towers against enemy aircraft: one per city up to three, more for a large air force (one per three aircraft).
  int flakTowersWanted(AiView v) => math.max(v.myCities.length.clamp(1, 3), math.min(8, (aircraft + 2) ~/ 3));

  /// SAM launchers against enemy aircraft: one, and one more per five of them.
  int get samLaunchersWanted => math.min(4, 1 + aircraft ~/ 5);

  /// How urgently [place] wants a patrol, the smaller the more, or null when nothing threatens it: enemy aircraft in
  /// sight near it first, then a place struck near it, then a known enemy airfield whose bombers reach it.
  int? threatTo(AiView v, Position place) {
    var best = sightReach + 1;
    for (final e in v.visibleEnemyUnits) {
      if (e.isAir && !e.spec.expendable) best = math.min(best, e.position.manhattanDistance(place));
    }
    if (best <= sightReach) return best;
    for (final at in _struck.keys) {
      best = math.min(best, at.manhattanDistance(place));
    }
    if (best <= struckReach) return 100 + best;
    final reach = UnitSpecs.of(UnitType.bomber).radius;
    var near = reach + 1;
    for (final b in v.enemyBuildings) {
      if (b.type == BuildingType.airfield) near = math.min(near, b.position.manhattanDistance(place));
    }
    return near <= reach ? 200 + near : null;
  }
}
