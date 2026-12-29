import 'dart:math' as math;

import '../../models/combat/combat_system.dart';
import '../../models/map/position.dart';
import '../../models/same_sort.dart';
import '../../models/units/unit.dart';
import '../../models/units/unit_spec.dart';
import '../../rules/air/air_bases.dart';
import '../../rules/air/air_flight.dart';
import '../../rules/path_finder.dart';
import '../../rules/movement_rules.dart';
import '../../models/map/tile.dart';
import '../agent_session.dart';
import 'ai_plan.dart';
import 'ai_view.dart';
import 'unit_places.dart';

/// The AI's aircraft carriers (concept "Air force with home bases", 6.5): each is brought up behind its own ships where
/// that leaves the target within reach of its aircraft, else only as far as they need, out of tower fire and away from enemy ships. It does not charge with the
/// fleet; what comes into the reach of its guns it shoots at.
class CarrierModule {
  final AgentSession s;
  final AiPlan plan;

  CarrierModule(this.s, this.plan);

  /// How far behind its nearest ship a carrier stays, and how near an enemy ship makes a tile unsafe.
  static const int behindFleet = 2, shipReach = 4;

  /// Whether this module moves the carriers: else they are ships like the others.
  static bool commands(AiPlan plan) => plan.wantsResearch && !plan.defendOnly;

  void run() {
    if (!commands(plan)) return;
    final carriers = [for (final u in AiView(s.state, s.playerId).myUnits) if (u.spec.hangar > 0) u.id];
    for (final id in carriers) {
      _bringUp(id);
      _fire(id);
    }
  }

  void _bringUp(String id) {
    final carrier = UnitPlaces.find(s.state.units, id);
    if (carrier == null || !carrier.canMove) return;
    final v = AiView(s.state, s.playerId);
    final owner = plan.targetOwner;
    final goal = owner == null ? null : v.attackTargetOf(owner, carrier.position);
    if (goal == null) return;
    final radius = _radiusAboard(carrier);
    int? fleet;
    for (final ship in v.navy) {
      if (ship.spec.hangar > 0) continue;
      final d = ship.position.manhattanDistance(goal);
      fleet = fleet == null ? d : math.min(fleet, d);
    }
    // As far back as the aircraft allow without ships; with them just behind the foremost.
    final wanted = fleet == null ? radius - 1 : (fleet + behindFleet).clamp(radius ~/ 2, radius - 1);
    final ships = [for (final e in v.visibleEnemyUnits) if (e.isNaval && e.isCombatUnit) e.position];
    bool safe(Position p) => !v.inTowerRange(p) && !ships.any((e) => e.manhattanDistance(p) <= shipReach);
    // Smaller is better: safe first, then within reach, then near the wanted distance.
    int rank(Position p) {
      final d = p.manhattanDistance(goal);
      return (safe(p) ? 0 : 1 << 20) + (d > radius ? 1 << 10 : 0) + (d - wanted).abs();
    }

    // Out of reach: along the way by sea first, round any land. (Ranked by the straight distance alone it would step
    // back behind a headland every other round.)
    if (carrier.position.manhattanDistance(goal) > radius) {
      final step = _onTheWay(carrier, goal, wanted);
      if (step != null && step != carrier.position && safe(step) && s.move(id, step)) return;
    }
    final reach = PathFinder.reachable(s.state, carrier, carrier.actionsLeft);
    final better = [
      for (final MapEntry(key: p, value: cost) in reach.entries)
        if (rank(p) < rank(carrier.position)) (rank(p), cost, p),
    ]..sortSame((a, b) => a.$1 != b.$1
        ? a.$1.compareTo(b.$1)
        : a.$2 != b.$2
            ? a.$2.compareTo(b.$2)
            : a.$3.x != b.$3.x
                ? a.$3.x.compareTo(b.$3.x)
                : a.$3.y.compareTo(b.$3.y));
    for (final (_, _, p) in better) {
      if (s.move(id, p)) return;
    }
  }

  /// This turn's leg of the way by sea to a tile [distance] from [goal] (which lies on land as a rule, so there is no
  /// way to the goal itself): the nearest such tile there is a way to. Null if there is none.
  Position? _onTheWay(Unit carrier, Position goal, int distance) {
    final sea = [
      for (var dx = -distance; dx <= distance; dx++)
        for (final dy in {distance - dx.abs(), dx.abs() - distance})
          if (s.state.map.getTile(Position(x: goal.x + dx, y: goal.y + dy)).type == TileType.water)
            Position(x: goal.x + dx, y: goal.y + dy),
    ]..sortSame((a, b) {
        final near = a.manhattanDistance(carrier.position).compareTo(b.manhattanDistance(carrier.position));
        if (near != 0) return near;
        return a.x != b.x ? a.x.compareTo(b.x) : a.y.compareTo(b.y);
      });
    // (A few are tried: a search without a way is the dear one.)
    for (final p in sea.take(6)) {
      final route = PathFinder.path(s.state, carrier, p);
      if (route != null && route.isNotEmpty) return MovementRules.legEnd(s.state, carrier, route);
    }
    return null;
  }

  /// The radius of the armed aircraft aboard [carrier] that reaches least far; a bomber's while it has none.
  int _radiusAboard(Unit carrier) {
    int? least;
    for (final a in AirBases.aircraftAt(s.state, s.playerId, carrier.position)) {
      if (!a.isCombatUnit) continue;
      final radius = AirFlight.radiusOf(s.state, a);
      least = least == null ? radius : math.min(least, radius);
    }
    return least ?? UnitSpecs.of(UnitType.bomber).radius;
  }

  void _fire(String id) {
    final carrier = UnitPlaces.find(s.state.units, id);
    if (carrier == null || !carrier.canAct) return;
    final range = carrier.combatCapability?.attackRange ?? 0;
    for (final e in AiView(s.state, s.playerId).visibleEnemyUnits) {
      if (e.position.manhattanDistance(carrier.position) > range || !CombatSystem.canHit(carrier, e)) continue;
      if (s.attack(id, e.position)) return;
    }
  }
}
