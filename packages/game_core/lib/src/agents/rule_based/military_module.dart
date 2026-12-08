import '../../models/buildings/building.dart';
import '../../models/buildings/wall.dart';
import '../../models/map/position.dart';
import '../../models/units/unit.dart';
import '../../rules/path_finder.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'ai_plan.dart';
import 'ai_view.dart';
import 'front_builder.dart';
import 'map_scan.dart';

/// Army, commanders (barracks) and architects (towers): defend, attack or
/// hold depending on the phase.
class MilitaryModule {
  final AgentSession s;
  final AiMemory mem;
  final AiPlan plan;

  MilitaryModule(this.s, this.mem, this.plan);

  void run() {
    FrontBuilder(s, plan).run();
    final view = AiView(s.state, s.playerId);
    // Commanders defend too when the city is under threat.
    final ids = [
      ...view.army,
      if (plan.phase == AiPhase.defend) ...view.unitsOf(UnitType.commander),
    ].map((u) => u.id).toList();
    switch (plan.phase) {
      case AiPhase.defend:
        for (final id in ids) {
          _defend(id);
        }
      case AiPhase.attack:
      case AiPhase.found: // no city left: use the army to win one back
        for (final id in ids) {
          _attack(id);
        }
      default:
        for (final id in ids) {
          _hold(id);
        }
    }
  }

  /// The wall to break open this turn (null if no wall is in the way). Found
  /// once per turn: of the enemy walls near the target, the one whose removal
  /// leaves the shortest way in.
  Building? _breach;
  bool _breachComputed = false;

  Building? _breachWall(AiView v, Unit probe, Position target) {
    if (_breachComputed) return _breach;
    _breachComputed = true;
    final world = s.state;
    if (PathFinder.path(world, probe, target, maxNodes: 8000) != null) return null;
    final walls = world.buildings
        .where((b) => b is Wall && b.ownerID != s.playerId)
        .where((b) => b.position.manhattanDistance(target) <= 14)
        .toList()
      ..sort((a, b) => a.position.manhattanDistance(probe.position)
          .compareTo(b.position.manhattanDistance(probe.position)));
    Building? best;
    var bestLen = 1 << 30;
    for (final w in walls.take(16)) {
      final without = world.copyWith(
          buildings: world.buildings.where((b) => b.id != w.id).toList());
      final route = PathFinder.path(without, probe, target, maxNodes: 8000);
      if (route != null && route.length < bestLen) {
        bestLen = route.length;
        best = w;
      }
    }
    return _breach = best;
  }

  Unit? _unit(String id) => s.state.units.where((u) => u.id == id).firstOrNull;

  void _stayNearCity(Unit unit, AiView v) {
    final city = v.nearestCity(unit.position);
    if (city == null) return;
    if (unit.position.manhattanDistance(city.position) > 3) {
      final step = MapScan(s.state).stepToward(unit, city.position);
      if (step != null) s.move(unit.id, step);
    }
  }

  // ---- army behaviour --------------------------------------------------------

  void _defend(String id) {
    var unit = _unit(id);
    if (unit == null || !unit.canAct) return;
    final v = AiView(s.state, s.playerId);
    if (_retreatIfWeak(unit, v)) return;
    final threats = v.threatsNear();
    if (_engage(unit, threats, const [])) return;
    // Standing opposite a weaker army: shoot at whatever is in reach.
    final others = v.visibleEnemyUnits.where((u) => u.isCombatUnit).toList();
    if (others.isNotEmpty &&
        v.armyStrength > 1.3 * others.fold(0.0, (a, u) => a + AiView.strengthOf(u)) &&
        _engage(unit, others, const [])) {
      return;
    }
    if (threats.isNotEmpty) {
      final step = MapScan(s.state).stepToward(unit, threats.first.position, reserve: 0);
      if (step != null) s.move(unit.id, step);
    }
  }

  /// Map queries for an advance: with a small army the tiles within reach of
  /// enemy towers are off limits.
  MapScan _advanceScan(AiView v) => plan.avoidTowers
      ? MapScan(s.state, danger: v.inTowerRange)
      : MapScan(s.state);

  /// Moves [unit] to the nearest tile outside the reach of enemy towers if it
  /// stands inside it. Returns true if it moved.
  bool _leaveTowerRange(Unit unit, AiView v) {
    if (!v.inTowerRange(unit.position)) return false;
    final reach = PathFinder.reachable(s.state, unit, unit.actionsLeft);
    Position? best;
    var bestD = 1 << 30;
    reach.forEach((p, cost) {
      if (cost == 0 || v.inTowerRange(p)) return;
      final d = p.manhattanDistance(unit.position);
      if (d < bestD) {
        bestD = d;
        best = p;
      }
    });
    if (best == null) return false;
    return s.move(unit.id, best!);
  }

  void _attack(String id) {
    final unit = _unit(id);
    if (unit == null || !unit.canAct) return;
    final v = AiView(s.state, s.playerId);
    if (_retreatIfWeak(unit, v)) return;
    final scan = _advanceScan(v);
    // Already inside tower reach with too small an army: pull back first.
    if (plan.avoidTowers && _leaveTowerRange(unit, v)) return;
    final owner = plan.targetOwner;
    final target = owner == null ? null : v.attackTargetOf(owner, unit.position);
    // With a wall in the way the whole army works on one breach instead of
    // chipping at random walls.
    final breach = target == null ? null : _breachWall(v, unit, target);
    final buildings = breach == null
        ? v.enemyBuildings
        : [...v.enemyBuildings.where((b) => b is! Wall), breach];
    if (_engage(unit, v.enemyUnits, buildings, scan: scan)) return;
    final goal = breach?.position ?? target;
    if (goal != null) {
      // A building is taken by walking in (or by melee), so head for the
      // building itself; only units are fought from a distance.
      final onlyBuilding = !v.enemyUnits.any((u) => u.position == goal);
      final range = (onlyBuilding && breach == null)
          ? 0
          : (unit.combatCapability?.attackRange ?? 1);
      final step = scan.stepToAttack(unit, goal, range);
      if (step != null) s.move(unit.id, step);
    }
  }

  void _hold(String id) {
    final unit = _unit(id);
    if (unit == null || !unit.canAct) return;
    final v = AiView(s.state, s.playerId);
    // Only fight enemy units that wandered into my territory.
    if (plan.avoidTowers && _leaveTowerRange(unit, v)) return;
    final intruders = v.threatsNear(radius: 6);
    if (_engage(unit, intruders, const [])) return;
    _stayNearCity(unit, v);
  }

  bool _retreatIfWeak(Unit unit, AiView v) {
    final cap = unit.combatCapability;
    if (cap == null || cap.currentHealth > cap.maxHealth * 0.35) return false;
    final city = v.nearestCity(unit.position);
    if (city == null) return false;
    final step = MapScan(s.state).stepToward(unit, city.position);
    if (step != null) s.move(unit.id, step);
    return true;
  }

  /// Attack the best target this unit can reach this turn. Returns true if it
  /// attacked.
  bool _engage(Unit unit, List<Unit> enemyUnits, List<Building> enemyBuildings,
      {MapScan? scan}) {
    final cap = unit.combatCapability;
    if (cap == null) return false;
    scan ??= MapScan(s.state);
    final reach = unit.actionsLeft - 1 + cap.attackRange;

    Position? bestTarget;
    var bestScore = -1e9;
    for (final e in enemyUnits) {
      final d = unit.position.manhattanDistance(e.position);
      if (d > reach) continue;
      var score = 10.0 - (e.combatCapability?.currentHealth ?? 0) / 10;
      if (e.combatCapability == null) score += 5;
      score -= d * 0.1;
      if (score > bestScore) {
        bestScore = score;
        bestTarget = e.position;
      }
    }
    final ranged = cap.attackRange > 1;
    for (final b in enemyBuildings) {
      if (ranged && b is! Wall) continue; // archers cannot capture
      final d = unit.position.manhattanDistance(b.position);
      if (d > reach) continue;
      var score = b.type == BuildingType.cityCenter ? 8.0 : (b is Wall ? 1.0 : 4.0);
      score -= d * 0.1;
      if (score > bestScore) {
        bestScore = score;
        bestTarget = b.position;
      }
    }
    if (bestTarget == null) return false;

    final stand = scan.tileToAttackFrom(unit, bestTarget, cap.attackRange);
    if (stand == null) return false;
    if (stand != unit.position && !s.move(unit.id, stand)) return false;
    return s.attack(unit.id, bestTarget);
  }
}
