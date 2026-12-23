import '../../commands/game_command.dart';
import '../../models/buildings/building.dart';
import '../../models/resource/resource.dart';
import '../../rules/build_rules.dart';
import '../../rules/economy_rules.dart';
import '../../rules/research_rules.dart';
import '../../rules/upgrade_payback.dart';
import '../agent_session.dart';
import 'ai_plan.dart';
import 'ai_profile.dart';
import 'ai_threat.dart';
import 'ai_view.dart';

/// Upgrades for a player that plays strategically (Medium): every producing
/// building is judged by how fast its upgrade pays back, and upgraded as far as
/// that is a good deal, far beyond level 3 (from level 7 on an upgrade pays
/// itself back in 2 rounds, from level 10 in 5). Towers, barracks and fortresses
/// are upgraded when the situation asks for it, and damaged walls are repaired.
class UpgradeModule {
  final AgentSession s;
  final AiPlan plan;

  UpgradeModule(this.s, this.plan);

  /// What a unit of each resource is worth when weighing cost against gain.
  static const _worth = {
    ResourceType.food: 1.0,
    ResourceType.wood: 1.0,
    ResourceType.stone: 1.4,
    ResourceType.iron: 2.5,
  };

  /// What stays in the store after an upgrade (soldiers and the next round need it).
  static const _keep = {
    ResourceType.wood: 120,
    ResourceType.stone: 80,
    ResourceType.iron: 40,
    ResourceType.food: 100,
  };

  /// Upgrades per round at most.
  static const _perTurn = 8;

  /// An upgrade must pay back within this many rounds (early levels are dearer).
  static final _maxPayback = EconomyRules.defaultMaxPayback.toDouble();

  static double _value(Map<ResourceType, int> m) {
    var sum = 0.0;
    for (final e in m.entries) {
      sum = sum + e.value * (_worth[e.key] ?? 1.0);
    }
    return sum;
  }

  /// Where my buildings stood in the list at the first look-up by id: an upgrade replaces a building in its place, so
  /// the place holds for the whole turn (a building found elsewhere is looked for one by one).
  Map<String, int>? _places;

  /// The building of the state with [id] (ids are unique within a list), or null.
  Building? _buildingById(String id) {
    final buildings = s.state.buildings;
    final places = _places ??= {
      for (var i = 0; i < buildings.length; i++)
        if (buildings[i].ownerID == s.playerId) buildings[i].id: i,
    };
    // A building stays at its place or moves down when others before it are gone (ids are unique): looked for from the
    // known place downwards first, then above it.
    var at = places[id] ?? buildings.length - 1;
    if (at >= buildings.length) at = buildings.length - 1;
    for (var i = at; i >= 0; i--) {
      if (buildings[i].id == id) {
        places[id] = i;
        return buildings[i];
      }
    }
    for (var i = at + 1; i < buildings.length; i++) {
      if (buildings[i].id == id) {
        places[id] = i;
        return buildings[i];
      }
    }
    return null;
  }

  void run() {
    _economy();
    if (plan.playsToWin && AiExperiment.on('holdCities')) _catchUp();
    if (plan.playsToWin && AiExperiment.on('richTowers')) _richTowers();
    _defence();
    _repairWalls();
  }

  // ---- economy -------------------------------------------------------------------

  void _economy() {
    final v = AiView(s.state, s.playerId);
    final realPayback = AiExperiment.trial(s.playerId, 'upgrade');
    final candidates = <(double, Building)>[];
    // The value of each upgrade cost is summed as [_value] of
    // [ResearchRules.upgradeCost] does, without building the map.
    final discount = ResearchRules.upgradeDiscount(s.state, s.playerId);
    for (final b in v.myBuildings) {
      final gain = b.yieldGainOfNextUpgrade();
      if (gain.isEmpty || b.atMaxLevel) continue;
      var cost = 0.0;
      for (final e in b.getUpgradeCost().entries) {
        cost = cost + (e.value * (1 - discount)).round() * (_worth[e.key] ?? 1.0);
      }
      var payback = cost / _value(gain).clamp(1, double.infinity);
      // On trial: farms, mines and lumber camps by the yield they really add
      // (the gain above counts the stored yield again and again and
      // overstates it 2.5 to 9 times), the way the upgrade panel shows it.
      if (realPayback && UpgradePayback.pays(b)) {
        payback = UpgradePayback.of(s.state, s.playerId, b)?.rounds ?? double.infinity;
      }
      if (payback <= _maxPayback) candidates.add((payback, b));
    }
    candidates.sort((a, b) => a.$1.compareTo(b.$1));
    var done = 0;
    for (final (payback, b) in candidates) {
      if (done >= _perTurn) break;
      final fresh = AiView(s.state, s.playerId);
      final current = _buildingById(b.id);
      if (current == null) continue;
      final cost = ResearchRules.upgradeCost(s.state, s.playerId, current);
      final leaves = cost.entries.every((e) => fresh.amount(e.key) - e.value >= (_keep[e.key] ?? 0));
      if (!leaves) continue;
      // A quick payback is worth more than the soldier it costs; slow ones wait for the barracks.
      if (payback > 6 && !plan.canSpend(fresh, cost)) continue;
      if (s.upgrade(current.id)) done++;
    }
  }

  // ---- defence ---------------------------------------------------------------------------

  void _defence() {
    final v = AiView(s.state, s.playerId);
    final wary = plan.posture != Posture.calm || v.visibleEnemyUnits.any((u) => u.isCombatUnit);
    if (!wary) return;
    final candidates = v.myBuildings
        .where((b) =>
            (b.type == BuildingType.defensiveTower ||
                b.type == BuildingType.fortress ||
                b.type == BuildingType.barracks) &&
            b.level < (plan.posture == Posture.defensive ? 8 : 5))
        .toList()
      ..sort((a, b) => a.level.compareTo(b.level));
    var done = 0;
    for (final b in candidates) {
      if (done >= 2) break;
      final fresh = AiView(s.state, s.playerId);
      final cost = ResearchRules.upgradeCost(s.state, s.playerId, b);
      // Towers are bought with a good margin: soldiers and the economy come first.
      final leaves = cost.entries.every((e) => fresh.amount(e.key) - 2 * e.value >= (_keep[e.key] ?? 0));
      if (leaves && plan.canSpend(fresh, cost) && s.upgrade(b.id)) done++;
    }
  }

  /// Improved logic: a tower gains about 30% damage per level (and a second
  /// and third shot at levels 8 and 15) while its price grows by a quarter, so
  /// once the stores are full the surplus goes into towers (and walls) without
  /// the usual level cap: those next to the library first, then those of the
  /// cities nearest a rival. Only what costs less than [richShare] of the stores.
  void _richTowers() {
    var v = AiView(s.state, s.playerId);
    final library = v.myBuildings.where((b) => b.type == BuildingType.library).firstOrNull;
    // Walls gain a fifth of their health per level for 15% more cost: the
    // ring around the library and the walls of exposed cities grow with them.
    final walls = AiExperiment.on('richWalls');
    final towers = v.myBuildings
        .where((b) =>
            b.type == BuildingType.defensiveTower ||
            b.type == BuildingType.fortress ||
            (walls && b.type == BuildingType.wall))
        .toList();
    if (towers.isEmpty) return;
    // Each tower's rank once, not at every comparison of the sort.
    final ranks = Map<Building, double>.identity();
    double rankOf(Building t) {
      if (library != null && t.position.manhattanDistance(library.position) <= 2) return -1000.0 + t.level;
      final city = v.nearestCity(t.position);
      return (city == null ? 50 : v.citySafety(city)).toDouble() + t.level;
    }

    double rank(Building t) => ranks[t] ??= rankOf(t);
    towers.sort((a, b) => rank(a).compareTo(rank(b)));
    var done = 0;
    for (final t in towers) {
      if (done >= _richPerTurn) break;
      final current = _buildingById(t.id);
      if (current == null) continue;
      final cost = ResearchRules.upgradeCost(s.state, s.playerId, current);
      if (!cost.entries.every((e) => e.value <= richShare * v.amount(e.key))) continue;
      if (s.upgrade(current.id)) {
        done++;
        v = AiView(s.state, s.playerId);
      }
    }
  }

  /// Improved logic: a new tower (one in a captured city, or just built) is raised
  /// at once to [catchUpGap] below the middle level of my towers; level by
  /// level it would stand weak for many rounds. Each upgrade costs at most
  /// [catchUpShare] of the stores.
  void _catchUp() {
    var v = AiView(s.state, s.playerId);
    final towers = v.myBuildings.where((b) => b.type == BuildingType.defensiveTower).toList();
    if (towers.length < 3) return;
    final levels = towers.map((t) => t.level).toList()..sort();
    final wanted = levels[levels.length ~/ 2] - catchUpGap;
    final low = towers.where((t) => t.level < wanted).toList()..sort((a, b) => a.level.compareTo(b.level));
    var raised = 0;
    for (final t in low) {
      if (raised >= catchUpPerTurn) break;
      raised++;
      for (var guard = 0; guard < 300; guard++) {
        final current = _buildingById(t.id);
        if (current == null || current.level >= wanted) break;
        final cost = ResearchRules.upgradeCost(s.state, s.playerId, current);
        if (!cost.entries.every((e) => e.value <= catchUpShare * v.amount(e.key))) break;
        if (!s.upgrade(current.id)) break;
        v = AiView(s.state, s.playerId);
      }
    }
  }

  static const int catchUpGap = 3;
  static const int catchUpPerTurn = 3;
  static const double catchUpShare = 0.05;

  /// The share of each store a tower upgrade may cost to count as surplus.
  static const double richShare = 0.01;
  static const int _richPerTurn = 8;

  /// Repairs damaged walls, towers, barracks and fortresses (a tenth of their
  /// health a round each, twelve at most), the most damaged first, while the
  /// stores allow (a tower under siege is repaired a tenth a round).
  void _repairWalls() {
    var repaired = 0;
    final damaged = [
      for (final b in AiView(s.state, s.playerId).myBuildings)
        if (_repaired.contains(b.type) && b.currentHealth < b.maxHealth * 0.9) b,
    ]..sort((a, b) => (a.currentHealth / a.maxHealth).compareTo(b.currentHealth / b.maxHealth));
    for (final b in damaged) {
      if (repaired >= 12) break;
      final cost = BuildRules.repairStep(b).$2;
      final v = AiView(s.state, s.playerId);
      if (!cost.entries.every((e) => v.amount(e.key) - e.value >= (_keep[e.key] ?? 0))) continue;
      if (s.issue(RepairWall(s.playerId, b.id)).ok) repaired++;
    }
  }

  static const _repaired = {
    BuildingType.wall,
    BuildingType.defensiveTower,
    BuildingType.barracks,
    BuildingType.fortress,
    BuildingType.flakTower,
  };
}
