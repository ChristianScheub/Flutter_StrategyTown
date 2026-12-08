import '../../models/buildings/building.dart';
import '../../models/buildings/wall.dart';
import '../../models/combat/combat_system.dart';
import '../../models/map/position.dart';
import '../../models/units/unit.dart';
import '../../rules/path_finder.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'ai_plan.dart';
import 'ai_view.dart';
import 'front_builder.dart';
import 'map_scan.dart';
import 'rule_based_agent.dart';

/// Army, commanders (barracks) and architects (towers): defend, attack or
/// hold depending on the phase.
class MilitaryModule {
  final AgentSession s;
  final AiMemory mem;
  final AiPlan plan;

  MilitaryModule(this.s, this.mem, this.plan);

  void run() {
    RuleBasedAgent.timed('m.front', () => FrontBuilder(s, plan, skip: mem.homeBusy).run());
    final view = _view();
    // Commanders defend too when the city is under threat.
    final ids = [
      ...view.army,
      ...view.navy,
      if (plan.phase == AiPhase.defend) ...view.unitsOf(UnitType.commander),
    ].map((u) => u.id).where((id) => !mem.drafted.contains(id)).toList();
    switch (plan.phase) {
      case AiPhase.defend:
        for (final id in ids) {
          RuleBasedAgent.timed('m._defend', () => _defend(id));
        }
      case AiPhase.attack:
      case AiPhase.found: // no city left: use the army to win one back
        for (final id in ids) {
          RuleBasedAgent.timed('m._attack', () => _attack(id));
        }
      default:
        for (final id in ids) {
          RuleBasedAgent.timed('m._hold', () => _hold(id));
        }
    }
  }

  /// A view is worked out from the state alone, so the last one is used
  /// again as long as no command has changed the state since.
  AiView? _lastView;

  AiView _view() {
    final last = _lastView;
    if (last != null && identical(last.state, s.state)) return last;
    return _lastView = AiView(s.state, s.playerId);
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
    final v = _view();
    if (_retreatIfWeak(unit, v)) return;
    final threats = RuleBasedAgent.timed('m.d.threats', () => v.threatsNear()).where((e) => CombatSystem.canHit(unit, e)).toList();
    if (RuleBasedAgent.timed('m.d.engage', () => _engage(unit, threats, const []))) return;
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
    final v = _view();
    if (_retreatIfWeak(unit, v)) return;
    final scan = _advanceScan(v);
    RuleBasedAgent.timed('m.a.view', () => v.enemyBuildings.length + v.enemyUnits.length);
    // Already inside tower reach with too small an army: pull back first.
    if (plan.avoidTowers && _leaveTowerRange(unit, v)) return;
    final owner = plan.targetOwner;
    final target = RuleBasedAgent.timed('m.a.target', () => owner == null ? null : v.attackTargetOf(owner, unit.position));
    // With a wall in the way the whole army works on one breach instead of
    // chipping at random walls.
    final breach = plan.breachId == null
        ? null
        : v.enemyBuildings.where((b) => b.id == plan.breachId).firstOrNull;
    final buildings = breach == null
        ? v.enemyBuildings
        : [...v.enemyBuildings.where((b) => b is! Wall), breach];
    if (RuleBasedAgent.timed('m.a.engage', () => _engage(unit, v.enemyUnits, buildings, scan: scan))) return;
    final goal = breach?.position ?? target;
    if (goal != null) {
      // A building is taken by walking in (or by melee), so head for the
      // building itself; only units are fought from a distance.
      final onlyBuilding = !v.enemyUnits.any((u) => u.position == goal);
      final range = (onlyBuilding && breach == null)
          ? 0
          : (unit.combatCapability?.attackRange ?? 1);
      final step = RuleBasedAgent.timed('m.a.stepToAttack', () => scan.stepToAttack(unit, goal, range));
      if (step != null) RuleBasedAgent.timed('m.a.move', () => s.move(unit.id, step));
    }
  }

  void _hold(String id) {
    final unit = _unit(id);
    if (unit == null || !unit.canAct) return;
    final v = _view();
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
      if (!CombatSystem.canHit(unit, e)) continue; // e.g. aircraft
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
      if (ranged && !unit.isSiege && b is! Wall) continue; // archers cannot capture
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
