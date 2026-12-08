import '../../models/buildings/building.dart';
import '../../models/buildings/wall.dart';
import '../../models/map/position.dart';
import '../../models/units/unit.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'ai_plan.dart';
import 'ai_view.dart';
import 'build_helper.dart';
import 'map_scan.dart';

/// Army, commanders (barracks) and architects (towers): defend, attack or
/// hold depending on the phase.
class MilitaryModule {
  final AgentSession s;
  final AiMemory mem;
  final AiPlan plan;

  MilitaryModule(this.s, this.mem, this.plan);

  void run() {
    _buildDefences();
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

  Unit? _unit(String id) => s.state.units.where((u) => u.id == id).firstOrNull;

  // ---- builders: barracks and towers ---------------------------------------

  void _buildDefences() {
    final v = AiView(s.state, s.playerId);
    if (v.myCities.isEmpty) return;
    final wantsArmy = plan.phase != AiPhase.grow && plan.phase != AiPhase.found || v.turn >= 15;
    final wantBarracks = wantsArmy ? 1 + v.myCities.length ~/ 2 : 0;

    for (final c in v.unitsOf(UnitType.commander)) {
      final unit = _unit(c.id);
      if (unit == null || !unit.canAct) continue;
      // The barracks itself may use the reserve that other spending leaves untouched.
      if (v.buildingCount(BuildingType.barracks) < wantBarracks &&
          v.canAfford(baseBuildingCosts[BuildingType.barracks]!)) {
        _buildNearCity(unit, BuildingType.barracks, v);
      } else {
        _stayNearCity(unit, v);
      }
    }

    final wantTowers = plan.phase == AiPhase.defend
        ? 2
        : (v.turn >= 30 ? v.myCities.length : 0);
    for (final a in v.unitsOf(UnitType.architect)) {
      final unit = _unit(a.id);
      if (unit == null || !unit.canAct) continue;
      if (v.buildingCount(BuildingType.defensiveTower) < wantTowers &&
          plan.canSpend(v, baseBuildingCosts[BuildingType.defensiveTower]!)) {
        _buildNearCity(unit, BuildingType.defensiveTower, v);
      } else {
        _stayNearCity(unit, v);
      }
    }
  }

  void _buildNearCity(Unit unit, BuildingType type, AiView v) {
    final scan = MapScan(s.state);
    final city = v.nearestCity(unit.position);
    if (city == null) return;
    final site = scan.nearestReachable(
        unit,
        city.position,
        6,
        (t) => t.canBuildOn && !scan.hostileUnitAt(t.position, s.playerId),
        minRadius: 2);
    if (site != null) BuildHelper.goAndBuild(s, unit, type, site);
  }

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
    if (threats.isNotEmpty) {
      final step = MapScan(s.state).stepToward(unit, threats.first.position, reserve: 0);
      if (step != null) s.move(unit.id, step);
    }
  }

  void _attack(String id) {
    final unit = _unit(id);
    if (unit == null || !unit.canAct) return;
    final v = AiView(s.state, s.playerId);
    if (_retreatIfWeak(unit, v)) return;
    if (_engage(unit, v.enemyUnits, v.enemyBuildings)) return;
    final target = _targetCity(unit, v, plan.targetOwner);
    if (target != null) {
      final step = MapScan(s.state).stepToward(unit, target.position);
      if (step != null) s.move(unit.id, step);
    }
  }

  void _hold(String id) {
    final unit = _unit(id);
    if (unit == null || !unit.canAct) return;
    final v = AiView(s.state, s.playerId);
    // Only fight enemy units that wandered into my territory.
    final intruders = v.threatsNear(radius: 6);
    if (_engage(unit, intruders, const [])) return;
    _stayNearCity(unit, v);
  }

  Building? _targetCity(Unit unit, AiView v, String? owner) {
    Building? best;
    var bestD = 1 << 30;
    final cities = owner == null ? v.enemyCities : v.citiesOf(owner);
    for (final c in cities) {
      final d = c.position.manhattanDistance(unit.position);
      if (d < bestD) {
        bestD = d;
        best = c;
      }
    }
    return best;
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
  bool _engage(Unit unit, List<Unit> enemyUnits, List<Building> enemyBuildings) {
    final cap = unit.combatCapability;
    if (cap == null) return false;
    final scan = MapScan(s.state);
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
    for (final b in enemyBuildings) {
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
