import 'dart:math';

import '../../models/buildings/building.dart';
import '../../models/buildings/defensive_tower.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/units/unit.dart';
import '../../models/units/unit_abilities.dart';
import '../../rules/path_finder.dart';
import '../../rules/research_rules.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'ai_plan.dart';
import 'ai_profile.dart';
import 'ai_view.dart';
import 'build_helper.dart';
import 'map_scan.dart';

/// Improved logic: siege towers. Late in a game the towers around a city are so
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

  bool get _active => plan.targetOwner != null;

  /// Enemy towers with more of my fighters in their reach than they have
  /// shots: where my army stands at the enemy's towers in strength.
  List<Building> _shelteredTowers(AiView v) {
    final fighters = [
      for (final u in v.army)
        if (!u.isAir && !u.isNaval) u.position,
    ];
    if (fighters.isEmpty) return const [];
    return [
      for (final t in v.knownEnemyTowers)
        if (fighters.where((p) => p.manhattanDistance(t.position) <= v.towerRangeOf(t)).length >=
            _shots(t) + shieldMargin)
          t,
    ];
  }

  /// Where the siege goes: the sheltered enemy towers, else the fighter of
  /// mine nearest to an enemy tower.
  Position? _front(AiView v, List<Building> sheltered, {Position? from}) {
    if (sheltered.isNotEmpty) {
      if (from == null) return sheltered.first.position;
      return sheltered
          .map((t) => t.position)
          .reduce((a, b) => a.manhattanDistance(from) <= b.manhattanDistance(from) ? a : b);
    }
    final towers = v.knownEnemyTowers;
    Position? best;
    var bestD = 1 << 30;
    for (final u in v.army) {
      if (u.isAir || u.isNaval) continue;
      for (final t in towers) {
        final d = u.position.manhattanDistance(t.position);
        if (d < bestD) {
          bestD = d;
          best = u.position;
        }
      }
    }
    return best;
  }

  /// Improved logic ('siegeCrew'): two architects and more towers per siege.
  bool get _crew => plan.advanced && AiExperiment.on('siegeCrew');

  int get _maxTowers => _crew ? (_more ? maxTowersMore : maxTowersCrew) : maxTowers;

  /// Improved logic ('siegeMore'): a bigger crew still.
  bool get _more => _crew && AiExperiment.on('siegeMore');

  /// Siege towers this close to one target at most with the bigger crew.
  static const maxTowersMore = 8;

  /// Siege towers this close to one target at most with a crew of two.
  static const maxTowersCrew = 5;

  /// Before the army moves: picks the architects for the siege (the front
  /// builder leaves them alone), those nearest the front. One architect
  /// always stays at home.
  void claim() {
    mem.siegeArchitects.clear();
    if (!_active) return;
    final v = AiView(s.state, s.playerId);
    final architects = v.unitsOf(UnitType.architect);
    final count = min(_crew ? (_more ? 3 : 2) : 1, architects.length - 1);
    if (count <= 0) return;
    // Every turn those nearest to a place of siege (they move, the front too).
    final sheltered = _shelteredTowers(v);
    int distance(Unit a) => (_front(v, sheltered, from: a.position) ?? a.position).manhattanDistance(a.position);
    final sorted = [...architects]..sort((a, b) => distance(a).compareTo(distance(b)));
    if (_front(v, sheltered, from: sorted.first.position) == null) return;
    for (final a in sorted.take(count)) {
      mem.siegeArchitects.add(a.id);
      mem.homeBusy.add(a.id);
    }
  }

  /// After the army has moved.
  void run() {
    _raise(AiView(s.state, s.playerId));
    if (!_active) return;
    for (final id in mem.siegeArchitects) {
      _work(id);
    }
  }

  void _work(String id) {
    final unit = _unit(id);
    if (unit == null || !unit.canAct) return;
    final v = AiView(s.state, s.playerId);
    final towers = _shelteredTowers(v);
    final range = AiView.towerRange + ResearchRules.towerRangeBonus(s.state, s.playerId);
    final mine = [
      for (final b in v.myBuildings)
        if (b.type == BuildingType.defensiveTower && towers.any((t) => t.position.manhattanDistance(b.position) <= range)) b,
    ];
    if (towers.isNotEmpty && mine.length < _maxTowers &&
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
    final front = _front(v, towers, from: unit.position);
    if (front != null) _follow(v, unit, front);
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

  /// The architect walks to the front, but not into tower reach on its own.
  void _follow(AiView v, Unit unit, Position goal) {
    if (unit.position.manhattanDistance(goal) <= 2) return;
    final step = MapScan(s.state).stepToward(unit, goal, reserve: 0);
    if (step == null || step == unit.position) return;
    if (v.inTowerRange(step) && !v.inTowerRange(unit.position) && _shelteredTowers(v).isEmpty) return;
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
      final top = faced.map((t) => t.level).reduce(max);
      final wanted = _margin ? _survivingLevel(b, faced, v, top) : top + levelMargin;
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

  /// Next logic ('siegeMargin'): a tower gains 30 % attack per level but only
  /// 20 % health, so high towers kill towers far above their own level (a
  /// level 40 tower one shot up to level 56, a level 60 tower up to 87). Three
  /// levels above the enemy is then no margin at all: the tower is raised until
  /// it outlives a whole round of fire from every enemy tower that reaches it.
  bool get _margin => plan.next && AiExperiment.on('siegeMargin');

  /// The most levels above the highest faced tower a tower is raised to.
  static const maxMargin = 60;

  int _survivingLevel(Building b, Iterable<Building> faced, AiView v, int top) {
    var fire = 0.0;
    for (final t in faced) {
      if (t is! DefensiveTower) continue;
      if (t.position.manhattanDistance(b.position) > v.towerRangeOf(t)) continue;
      fire += t.attackValue.toDouble() * t.shots;
    }
    if (b is! DefensiveTower) return top + levelMargin;
    var tower = b;
    while (tower.level < top + maxMargin && tower.currentHealth.toDouble() <= fire) {
      tower = tower.upgrade();
    }
    return max(tower.level, top + levelMargin);
  }
}
