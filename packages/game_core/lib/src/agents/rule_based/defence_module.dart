import '../../models/buildings/building.dart';
import '../../models/map/position.dart';
import '../../models/resource/resource.dart';
import '../../models/units/unit.dart';
import '../../models/units/unit_abilities.dart';
import '../../rules/path_finder.dart';
import '../../rules/research_rules.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'ai_plan.dart';
import 'ai_profile.dart';
import 'ai_threat.dart';
import 'ai_view.dart';
import 'build_helper.dart';
import 'map_scan.dart';

/// Protects what matters (Medium): every city gets a tower of its own, and
/// the cities that are most exposed to a rival get more. An architect that the
/// research side does not need builds them, on the side of the city that faces
/// the enemy.
class DefenceModule {
  final AgentSession s;
  final AiMemory mem;
  final AiPlan plan;

  DefenceModule(this.s, this.mem, this.plan);

  static const _keep = {
    ResourceType.wood: 150,
    ResourceType.stone: 120,
    ResourceType.iron: 60,
    ResourceType.food: 100,
  };

  /// Towers a city should have within 4 tiles: one, two when a rival is near
  /// and the AI feels watched, three when it is under threat.
  int _wanted(AiView v, Building city) {
    var n = 1;
    if (plan.posture != Posture.calm && v.citySafety(city) < 24) n = 2;
    if (plan.posture == Posture.defensive && v.citySafety(city) < 14) n = 3;
    // A turtle (cautious dials) wants one more.
    if (mem.knobs.caution > 0.4) n++;
    // Improved logic: with full stores a tower costs next to nothing, so the
    // cities near a rival get [richFrontTowers] (captured ones are lost
    // again otherwise).
    if (_holdCities && v.amount(ResourceType.food) >= richFood) {
      final front = v.citySafety(city) - 2.0 * _towersNear(v, city) < frontDistance;
      final want = front ? richFrontTowers : 1;
      n = n < want ? want : n;
    }
    return n;
  }

  bool get _holdCities => plan.advanced && AiExperiment.on('holdCities');

  /// Food in store from which a frontier city gets more towers.
  static const int richFood = 1000000;

  /// Towers a city near a rival gets with full stores.
  static const int richFrontTowers = 4;

  /// A city this close to an enemy city, barracks or fighter is at the front.
  static const double frontDistance = 20;

  int _towersNear(AiView v, Building city) => v.myBuildings
      .where((b) => b.type == BuildingType.defensiveTower && b.position.manhattanDistance(city.position) <= 4)
      .length;

  void run() {
    if (!plan.economyGate || s.state.turn < 30) return;
    final v = AiView(s.state, s.playerId);
    if (!ResearchRules.canBuild(s.state, s.playerId, BuildingType.defensiveTower)) return;
    final cost = ResearchRules.buildCost(s.state, s.playerId, BuildingType.defensiveTower);
    if (plan.next && AiExperiment.on('holdOut') && _holdOut(v, cost)) return;
    if (!cost.entries.every((e) => v.amount(e.key) - e.value >= (_keep[e.key] ?? 0))) return;
    if (plan.advanced && AiExperiment.on('libraryTower') && _towerAtLibrary(v)) return;
    if (plan.advanced && AiExperiment.on('libraryWalls') && _wallsAtLibrary(v)) return;
    if (plan.advanced && AiExperiment.on('ecoTowers') && _towerAtRichWork(v)) return;
    // The city that lacks a tower most, the most exposed first.
    final lacking = [
      for (final c in v.myCities)
        if (_towersNear(v, c) < _wanted(v, c)) c,
    ]..sort((a, b) => v.citySafety(a).compareTo(v.citySafety(b)));
    if (lacking.isEmpty) return;
    final architect = v.unitsOf(UnitType.architect).where((a) => a.canAct && !mem.homeBusy.contains(a.id)).firstOrNull;
    if (architect == null) return;
    if (v.visibleEnemyUnits.any((u) =>
        u.isCombatUnit && u.position.manhattanDistance(architect.position) <= 6)) {
      return;
    }
    final city = lacking.first;
    final scan = MapScan(s.state);
    // A tile 2 to 3 tiles from the city, on the side of the nearest rival.
    final owner = plan.targetOwner;
    final from = owner == null ? null : v.attackTargetOf(owner, city.position);
    final tiles = <Position>[];
    for (var d = 2; d <= 3; d++) {
      for (final p in scan.ring(city.position, d)) {
        if (scan.tile(p).canBuildOn && !v.underTowerFire(p)) tiles.add(p);
      }
    }
    if (tiles.isEmpty) return;
    if (from != null) {
      tiles.sort((a, b) => a.manhattanDistance(from).compareTo(b.manhattanDistance(from)));
    }
    final site = tiles.first;
    mem.homeBusy.add(architect.id);
    BuildHelper.goAndBuild(s, architect, BuildingType.defensiveTower, site);
  }

  /// Next logic ('holdOut'): a city with enemy fighters close by gets towers at
  /// once. The usual builder waits while enemies are within six tiles, so a
  /// city under attack got none; a tower goes up in one go and fires every
  /// round. Every free architect that can reach a free tile next to a
  /// threatened city (out of enemy tower fire) builds one there, up to
  /// [holdOutTowers] per city. True if any was built.
  bool _holdOut(AiView v, Map<ResourceType, int> cost) {
    final enemies = v.visibleEnemyUnits.where((u) => u.isCombatUnit).toList();
    if (enemies.isEmpty) return false;
    final threatened = [
      for (final c in v.myCities)
        if (enemies.any((u) => u.position.manhattanDistance(c.position) <= holdOutRadius) &&
            _towersNear(v, c) < holdOutTowers)
          c,
    ];
    if (threatened.isEmpty) return false;
    var built = false;
    for (final architect in v.unitsOf(UnitType.architect)) {
      final a = s.state.units.where((u) => u.id == architect.id).firstOrNull;
      if (a == null || !a.canAct || mem.homeBusy.contains(a.id) || a is! BuilderUnit) continue;
      if (!v.canAfford(cost)) break;
      final reach = a.actionsLeft - (a as BuilderUnit).getBuildActionCost(BuildingType.defensiveTower);
      if (reach < 0) continue;
      final now = AiView(s.state, s.playerId);
      final scan = MapScan(s.state);
      Position? site;
      var best = 1 << 30;
      for (final c in threatened) {
        if (_towersNear(now, c) >= holdOutTowers) continue;
        if (c.position.manhattanDistance(a.position) > reach + 3) continue;
        for (var d = 1; d <= 3; d++) {
          for (final p in scan.ring(c.position, d)) {
            if (!scan.tile(p).canBuildOn || now.underTowerFire(p)) continue;
            final steps = p.manhattanDistance(a.position);
            if (steps > reach) continue;
            final score = steps * 4 + d;
            if (score < best) {
              best = score;
              site = p;
            }
          }
        }
      }
      if (site == null) continue;
      if (site != a.position) {
        final route = PathFinder.path(s.state, a, site);
        if (route == null || route.length > reach) continue;
        if (!s.move(a.id, site)) continue;
      }
      if (s.build(a.id, BuildingType.defensiveTower)) {
        mem.homeBusy.add(a.id);
        built = true;
      }
    }
    return built;
  }

  /// Enemy fighters this close to a city make the next logic raise towers there.
  static const int holdOutRadius = 6;

  /// Towers within four tiles of a threatened city the next logic builds up to.
  static const int holdOutTowers = 4;

  /// Towers the improved Medium keeps right next to its library: losing the
  /// library loses all research, and a tower is cheap and fires every round.
  static const libraryTowers = 2;

  /// Builds a tower next to the library when it has fewer than
  /// [libraryTowers]. True if an architect was sent.
  bool _towerAtLibrary(AiView v) {
    final library = v.myBuildings.where((b) => b.type == BuildingType.library).firstOrNull;
    if (library == null) return false;
    final have = v.myBuildings
        .where((b) => b.type == BuildingType.defensiveTower && b.position.manhattanDistance(library.position) <= 2)
        .length;
    if (have >= libraryTowers) return false;
    final architect = v.unitsOf(UnitType.architect).where((a) => a.canAct && !mem.homeBusy.contains(a.id)).firstOrNull;
    if (architect == null) return false;
    final scan = MapScan(s.state);
    final sites = [
      for (var d = AiExperiment.on('libraryWalls') ? 2 : 1; d <= 2; d++)
        for (final p in scan.ring(library.position, d))
          if (scan.tile(p).canBuildOn) p,
    ]..sort((a, b) => a.manhattanDistance(architect.position).compareTo(b.manhattanDistance(architect.position)));
    if (sites.isEmpty) return false;
    mem.homeBusy.add(architect.id);
    BuildHelper.goAndBuild(s, architect, BuildingType.defensiveTower, sites.first);
    return true;
  }

  /// Walls on the four tiles next to the library (once its towers stand): a
  /// fighter must break through before it can walk in and take it, under the
  /// towers' fire. Cheaper than a garrison. True if an architect was sent.
  bool _wallsAtLibrary(AiView v) {
    final library = v.myBuildings.where((b) => b.type == BuildingType.library).firstOrNull;
    if (library == null) return false;
    final cost = ResearchRules.buildCost(s.state, s.playerId, BuildingType.wall);
    if (!cost.entries.every((e) => v.amount(e.key) - e.value >= (_keep[e.key] ?? 0))) return false;
    final architect = v.unitsOf(UnitType.architect).where((a) => a.canAct && !mem.homeBusy.contains(a.id)).firstOrNull;
    if (architect == null) return false;
    final scan = MapScan(s.state);
    final free = [
      for (final p in scan.ring(library.position, 1))
        if (scan.tile(p).canBuildOn && !s.state.units.any((u) => u.position == p && u.id != architect.id)) p,
    ];
    if (free.isEmpty) return false;
    free.sort((a, b) => a.manhattanDistance(architect.position).compareTo(b.manhattanDistance(architect.position)));
    mem.homeBusy.add(architect.id);
    BuildHelper.goAndBuild(s, architect, BuildingType.wall, free.first);
    return true;
  }

  /// A farm, lumber camp or mine at this level is worth a tower of its own.
  static const richWorkLevel = 8;

  /// Improved logic: a high-level farm, lumber camp or mine yields as much as
  /// several small ones, and an enemy fighter that walks in takes it over. So
  /// each one gets a tower within two tiles (towers grow with the surplus).
  /// The most valuable unguarded one first. True if an architect was sent.
  bool _towerAtRichWork(AiView v) {
    const works = {BuildingType.farm, BuildingType.lumberCamp, BuildingType.mine};
    final towers = v.myBuildings.where((b) => b.type == BuildingType.defensiveTower).toList();
    final unguarded = [
      for (final b in v.myBuildings)
        if (works.contains(b.type) &&
            b.level >= richWorkLevel &&
            !towers.any((t) => t.position.manhattanDistance(b.position) <= 3))
          b,
    ]..sort((a, b) => b.level.compareTo(a.level));
    if (unguarded.isEmpty) return false;
    final architect = v.unitsOf(UnitType.architect).where((a) => a.canAct && !mem.homeBusy.contains(a.id)).firstOrNull;
    if (architect == null) return false;
    final work = unguarded.first;
    final scan = MapScan(s.state);
    final sites = [
      for (var d = 1; d <= 2; d++)
        for (final p in scan.ring(work.position, d))
          if (scan.tile(p).canBuildOn) p,
    ]..sort((a, b) => a.manhattanDistance(architect.position).compareTo(b.manhattanDistance(architect.position)));
    if (sites.isEmpty) return false;
    mem.homeBusy.add(architect.id);
    BuildHelper.goAndBuild(s, architect, BuildingType.defensiveTower, sites.first);
    return true;
  }
}
