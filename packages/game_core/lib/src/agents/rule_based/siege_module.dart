import 'dart:math';

import '../../models/buildings/building.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/units/unit.dart';
import '../../models/units/unit_abilities.dart';
import '../../rules/path_finder.dart';
import '../../rules/research_rules.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'ai_plan.dart';
import 'ai_view.dart';
import 'build_helper.dart';
import 'map_scan.dart';

/// Next logic: siege towers. Late in a game the towers around a city are so
/// high that an army cannot walk up to them. A tower does not only shoot at
/// units: with none in reach it shoots barracks and towers, and a tower of the
/// same level destroys another with one shot. New towers can be raised to the
/// level of the old ones in a single turn once the stores are big. So an
/// architect follows the campaign and builds a tower within reach of the
/// enemy towers, where enough of the army stands to take the enemy's shots
/// (towers shoot at units first), and the tower is raised above the enemy
/// towers it reaches.
class SiegeModule {
  final AgentSession s;
  final AiMemory mem;
  final AiPlan plan;

  SiegeModule(this.s, this.mem, this.plan);

  /// Siege towers this close to one target at most.
  static const maxTowers = 3;

  /// Levels a siege tower is raised above the enemy towers it reaches.
  static const levelMargin = 3;

  /// The share of each store one upgrade of a siege tower may cost.
  static const double pumpShare = 0.1;

  /// Own fighters within an enemy tower's reach beyond its shots, so that a
  /// new tower is not shot down in the round it is built.
  static const shieldMargin = 2;

  Unit? _unit(String id) => GameState.unitById(s.state.units, id);

  bool get _active => plan.phase == AiPhase.attack && plan.campaignTarget != null;

  /// Before the army moves: picks the architect for the siege (the front
  /// builder leaves it alone). One architect always stays at home.
  void claim() {
    if (!_active) {
      mem.siegeArchitect = null;
      return;
    }
    final v = AiView(s.state, s.playerId);
    final architects = v.unitsOf(UnitType.architect);
    if (mem.siegeArchitect == null || !architects.any((a) => a.id == mem.siegeArchitect)) {
      mem.siegeArchitect = null;
      if (architects.length < 2) return;
      final target = plan.campaignTarget!;
      final sorted = [...architects]
        ..sort((a, b) => a.position.manhattanDistance(target).compareTo(b.position.manhattanDistance(target)));
      mem.siegeArchitect = sorted.first.id;
    }
    mem.homeBusy.add(mem.siegeArchitect!);
  }

  /// After the army has moved.
  void run() {
    _raise(AiView(s.state, s.playerId));
    if (!_active) return;
    final id = mem.siegeArchitect;
    if (id == null) return;
    final unit = _unit(id);
    if (unit == null || !unit.canAct) return;
    final v = AiView(s.state, s.playerId);
    final target = plan.campaignTarget!;
    final towers = [
      for (final t in v.knownEnemyTowers)
        if (t.position.manhattanDistance(target) <= 12) t,
    ];
    final range = AiView.towerRange + ResearchRules.towerRangeBonus(s.state, s.playerId);
    final mine = [
      for (final b in v.myBuildings)
        if (b.type == BuildingType.defensiveTower && towers.any((t) => t.position.manhattanDistance(b.position) <= range)) b,
    ];
    if (towers.isNotEmpty && mine.length < maxTowers &&
        plan.canSpend(v, baseBuildingCosts[BuildingType.defensiveTower]!)) {
      final site = _site(v, unit, towers, range, buildNow: true);
      if (site != null && BuildHelper.goAndBuild(s, unit, BuildingType.defensiveTower, site)) {
        _raise(AiView(s.state, s.playerId));
        return;
      }
      // Building takes all its actions: it walks onto a site now and builds
      // there next turn.
      final next = _site(v, unit, towers, range, buildNow: false);
      if (next != null && next != unit.position && s.move(unit.id, next)) return;
    }
    _follow(v, unit, target);
  }

  /// A tile the architect reaches (and builds on this turn, with [buildNow]), within [range] of
  /// enemy towers, where each enemy tower that reaches it has more of my
  /// fighters in its reach than it has shots. The most enemy towers in reach
  /// first, then the nearest to the architect.
  Position? _site(AiView v, Unit unit, List<Building> towers, int range, {required bool buildNow}) {
    if (unit is! BuilderUnit) return null;
    final steps = unit.actionsLeft -
        (buildNow ? (unit as BuilderUnit).getBuildActionCost(BuildingType.defensiveTower) : 0);
    if (steps < 0) return null;
    final reach = PathFinder.reachable(s.state, unit, steps).keys.toList()..add(unit.position);
    final fighters = [
      for (final u in v.army)
        if (!u.isAir && !u.isNaval) u.position,
    ];
    final sheltered = <String, bool>{};
    bool shelter(Building t) => sheltered[t.id] ??= fighters
            .where((p) => p.manhattanDistance(t.position) <= v.towerRangeOf(t))
            .length >=
        _shots(t) + shieldMargin;
    Position? best;
    var bestScore = -1.0;
    for (final p in reach) {
      final tile = s.state.map.getTile(p);
      if (!tile.canBuildOn || tile.hasBuilding) continue;
      if (s.state.units.any((u) => u.position == p && u.id != unit.id)) continue;
      final covered = towers.where((t) => t.position.manhattanDistance(p) <= range).length;
      if (covered == 0) continue;
      final threats = towers.where((t) => t.position.manhattanDistance(p) <= v.towerRangeOf(t));
      if (!threats.every(shelter)) continue;
      final score = covered * 10.0 - p.manhattanDistance(unit.position);
      if (score > bestScore) {
        bestScore = score;
        best = p;
      }
    }
    return best;
  }

  static int _shots(Building t) => 1 + (t.level - 1) ~/ 7;

  /// The architect keeps with the army: toward the campaign city, but only as
  /// far as the army has come, and not into tower reach on its own.
  void _follow(AiView v, Unit unit, Position target) {
    final front = v.army.where((u) => !u.isAir && !u.isNaval).map((u) => u.position).toList();
    if (front.isEmpty) return;
    front.sort((a, b) => a.manhattanDistance(target).compareTo(b.manhattanDistance(target)));
    // Behind the leading tenth of the army.
    final goal = front[min(front.length - 1, front.length ~/ 10)];
    if (unit.position.manhattanDistance(goal) <= 2) return;
    final step = MapScan(s.state).stepToward(unit, goal, reserve: 0);
    if (step == null || step == unit.position) return;
    if (v.inTowerRange(step) && !v.inTowerRange(unit.position)) return;
    s.move(unit.id, step);
  }

  /// Raises my towers that reach enemy towers to [levelMargin] above the
  /// highest of those, each upgrade costing at most [pumpShare] of the stores.
  void _raise(AiView v) {
    final range = AiView.towerRange + ResearchRules.towerRangeBonus(s.state, s.playerId);
    final enemy = v.knownEnemyTowers;
    if (enemy.isEmpty) return;
    for (final b in v.myBuildings) {
      if (b.type != BuildingType.defensiveTower) continue;
      final faced = enemy.where((t) => t.position.manhattanDistance(b.position) <= range);
      if (faced.isEmpty) continue;
      final wanted = faced.map((t) => t.level).reduce(max) + levelMargin;
      for (var guard = 0; guard < 400; guard++) {
        final current = s.state.buildings.where((x) => x.id == b.id).firstOrNull;
        if (current == null || current.level >= wanted) break;
        final cost = ResearchRules.upgradeCost(s.state, s.playerId, current);
        final stores = AiView(s.state, s.playerId);
        if (!cost.entries.every((e) => e.value <= pumpShare * stores.amount(e.key))) break;
        if (!s.upgrade(current.id)) break;
      }
    }
  }
}
