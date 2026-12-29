import 'package:game_core/src/models/buildings/building.dart';
import 'package:game_core/src/models/game/game_state.dart';
import 'package:game_core/src/models/research/technology.dart';
import 'package:game_core/src/models/resource/resource.dart';
import 'package:game_core/src/models/units/unit.dart';
import 'package:game_core/src/rules/era_rules.dart';
import 'package:game_core/src/rules/unit_strength.dart';
import 'package:game_core/src/rules/upkeep_rules.dart';

import '../models/resource/resources_collection.dart';
import '../models/same_sort.dart';

/// The five parts of the score, in the order the game shows them.
enum ScoreCategory { economy, military, cities, buildings, research }

/// The place of each value in [values] (best = highest first): players
/// with the same value share a place (1, 2, 2, 4).
List<int> placesOf(List<int> values) => [
      for (final v in values) 1 + values.where((o) => o > v).length,
    ];

/// What a building is for, as the statistics group them.
enum BuildingGroup { production, military, civic }

/// How the statistics group a building type.
BuildingGroup buildingGroupOf(BuildingType type) => switch (type) {
      BuildingType.farm ||
      BuildingType.mine ||
      BuildingType.lumberCamp ||
      BuildingType.sawmill ||
      BuildingType.mill ||
      BuildingType.masonsLodge ||
      BuildingType.warehouse =>
        BuildingGroup.production,
      BuildingType.barracks ||
      BuildingType.defensiveTower ||
      BuildingType.fortress ||
      BuildingType.wall ||
      BuildingType.airfield ||
      BuildingType.flakTower =>
        BuildingGroup.military,
      _ => BuildingGroup.civic,
    };

/// One player as it stands now: cities, buildings, units, economy, research
/// and its score. Worked out from the state alone (plus the kill counters
/// and the glory a player keeps), so it is always up to date.
class PlayerStats {
  final String playerId;
  final int cities;

  /// Buildings besides the city centers, by type.
  final Map<BuildingType, int> buildingsByType;

  /// Average level of all buildings besides the city centers (0 with none).
  final double averageLevel;
  final Map<UnitType, int> unitsByType;
  final int civilians;
  final int militaryUnits;

  /// Combat strength of the army (the measure the AI uses).
  final int armyStrength;

  /// What the farms, camps and mines bring in per round, before upkeep.
  final Map<ResourceType, int> production;

  /// Food the units eat per round.
  final int upkeep;
  final Map<ResourceType, int> stock;
  final int technologies;
  final int era;
  final int kills;
  final int losses;

  /// Points per category; [total] is their sum.
  final Map<ScoreCategory, int> score;

  const PlayerStats({
    required this.playerId,
    required this.cities,
    required this.buildingsByType,
    required this.averageLevel,
    required this.unitsByType,
    required this.civilians,
    required this.militaryUnits,
    required this.armyStrength,
    required this.production,
    required this.upkeep,
    required this.stock,
    required this.technologies,
    required this.era,
    required this.kills,
    required this.losses,
    required this.score,
  });

  int get total => score.values.fold(0, (a, b) => a + b);
  int get buildings => buildingsByType.values.fold(0, (a, b) => a + b);
  int get units => civilians + militaryUnits;

  int buildingsIn(BuildingGroup group) => buildingsByType.entries
      .where((e) => buildingGroupOf(e.key) == group)
      .fold(0, (a, e) => a + e.value);

  /// What [type]'s stock changes by per round (food after upkeep).
  int net(ResourceType type) => (production[type] ?? 0) - (type == ResourceType.food ? upkeep : 0);

  /// All production per round, summed over the resources.
  int get totalProduction => production.values.fold(0, (a, b) => a + b);
}

/// Statistics and the score of every player.
///
/// The score is a snapshot of what a player has now, in five parts:
///  * economy: net income per round, (wood + stone + net food + 2 x iron) / 5
///  * military: army strength / 10, plus glory (kills and captures)
///  * cities: 100 per city and 20 per level a city has above the first
///  * buildings: 3 per level of every other building (walls and towers 1)
///  * research: 15 per technology and 50 per era reached after the first
/// A city that is lost takes its points with it.
abstract final class StatsService {
  static const int pointsPerCity = 100;
  static const int pointsPerCityLevel = 20;
  static const int pointsPerBuildingLevel = 3;
  static const int pointsPerDefenceLevel = 1;
  static const int pointsPerTechnology = 15;
  static const int pointsPerEra = 50;

  static final Expando<Map<String, PlayerStats>> _kept = Expando();

  /// The statistics of [playerId] in [state] (kept per state).
  static PlayerStats of(GameState state, String playerId) {
    final kept = _kept[state] ??= {};
    return kept[playerId] ??= _compute(state, playerId, state.buildings, state.units);
  }

  /// [of] for every player of [playerIds], in their order. Buildings and units
  /// are grouped by owner once (each group in the order of the list, so every
  /// sum is added up as [of] does), instead of being gone through per player.
  static List<PlayerStats> ofEach(GameState state, List<String> playerIds) {
    final kept = _kept[state] ??= {};
    if (playerIds.every(kept.containsKey)) return [for (final id in playerIds) kept[id]!];
    final buildings = <String, List<Building>>{};
    for (final b in state.buildings) {
      (buildings[b.ownerID] ??= []).add(b);
    }
    final units = <String, List<Unit>>{};
    for (final u in state.units) {
      (units[u.ownerID] ??= []).add(u);
    }
    return [
      for (final id in playerIds)
        kept[id] ??= _compute(state, id, buildings[id] ?? const [], units[id] ?? const []),
    ];
  }

  /// [to] is [from] but for what no statistic reads (the history of rounds): what is counted for one holds for the
  /// other, so the screen does not count every country again after the end of a round.
  static void carryOver(GameState from, GameState to) => _kept[to] = _kept[from];

  /// Every player still in the game, best score first (ties: by id, so the
  /// order is stable).
  static List<PlayerStats> ranking(GameState state) {
    final all = [
      for (final id in state.playerManager.playerIds)
        if (!state.isEliminated(id)) of(state, id),
    ];
    all.sortSame((a, b) {
      final byTotal = b.total.compareTo(a.total);
      return byTotal != 0 ? byTotal : a.playerId.compareTo(b.playerId);
    });
    return all;
  }

  /// [ownBuildings] and [ownUnits] hold every building and unit of [id] in the
  /// order of the game's lists (they may hold others).
  static PlayerStats _compute(GameState state, String id, List<Building> ownBuildings, List<Unit> ownUnits) {
    var cities = 0;
    var cityLevels = 0;
    final byType = <BuildingType, int>{};
    var levels = 0;
    var buildingPoints = 0;
    for (final b in ownBuildings) {
      if (b.ownerID != id) continue;
      if (b.type == BuildingType.cityCenter) {
        cities++;
        cityLevels += b.level - 1;
        continue;
      }
      byType[b.type] = (byType[b.type] ?? 0) + 1;
      levels += b.level;
      final defence = b.type == BuildingType.wall ||
          b.type == BuildingType.defensiveTower ||
          b.type == BuildingType.flakTower;
      buildingPoints += b.level * (defence ? pointsPerDefenceLevel : pointsPerBuildingLevel);
    }
    final buildingCount = byType.values.fold(0, (a, b) => a + b);

    final unitsByType = <UnitType, int>{};
    var civilians = 0;
    var military = 0;
    var strength = 0.0;
    for (final u in ownUnits) {
      if (u.ownerID != id || u.type == UnitType.virtualTower) continue;
      unitsByType[u.type] = (unitsByType[u.type] ?? 0) + 1;
      if (u.isCombatUnit && u.type != UnitType.commander) {
        military++;
        strength += UnitStrength.strengthOf(u);
      } else {
        civilians++;
      }
    }

    final current = state.getPlayerResources(id);
    // Counted into an empty store: a full one takes nothing more, yet the
    // buildings still produce.
    final made = state.collectResourcesForPlayer(id, ResourcesCollection.empty());
    final production = {for (final r in ResourceType.values) r: made.getAmount(r)};
    final stock = {for (final r in ResourceType.values) r: current.getAmount(r)};
    final upkeep = UpkeepRules.upkeepAmong(state, id, ownUnits);

    final technologies = state.researchOf(id).completed.length;
    final era = EraRules.eraOf(state, id);
    final player = state.playerManager.getPlayer(id);

    final income = (production[ResourceType.wood] ?? 0) +
        (production[ResourceType.stone] ?? 0) +
        2 * (production[ResourceType.iron] ?? 0) +
        (production[ResourceType.food] ?? 0) -
        upkeep;
    final score = {
      ScoreCategory.economy: income > 0 ? income ~/ 5 : 0,
      ScoreCategory.military: strength ~/ 10 + (player?.glory ?? 0),
      ScoreCategory.cities: cities * pointsPerCity + cityLevels * pointsPerCityLevel,
      ScoreCategory.buildings: buildingPoints,
      ScoreCategory.research: technologies * pointsPerTechnology + (era - 1) * pointsPerEra,
    };
    return PlayerStats(
      playerId: id,
      cities: cities,
      buildingsByType: byType,
      averageLevel: buildingCount == 0 ? 0 : levels / buildingCount,
      unitsByType: unitsByType,
      civilians: civilians,
      militaryUnits: military,
      armyStrength: strength.round(),
      production: production,
      upkeep: upkeep,
      stock: stock,
      technologies: technologies,
      era: era,
      kills: player?.kills ?? 0,
      losses: player?.losses ?? 0,
      score: score,
    );
  }

  /// The highest era of the technology tree (see EraRules).
  static final int maxEra =
      TechTree.standard.technologies.fold(1, (m, t) => t.era > m ? t.era : m);
}
