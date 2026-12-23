/// What the building, research and scenario pages of the encyclopedia show.
/// Small values, read from the rules: no number is typed in here again.
library;

import 'package:game_world/game_world.dart' show RegionLayer, RegionSite;

import '../../rules/air_rules.dart';
import '../../rules/build_rules.dart';
import '../../rules/city_area.dart';
import '../../rules/era_rules.dart';
import '../../rules/garrison_rules.dart';
import '../../rules/research_rules.dart';
import '../../rules/territory_source.dart';
import '../../scenario/faction.dart';
import '../../scenario/scenario.dart';
import '../buildings/barracks.dart';
import '../buildings/building.dart';
import '../buildings/building_abilities.dart';
import '../buildings/defensive_tower.dart';
import '../buildings/flak_tower.dart';
import '../buildings/harbour.dart';
import '../map/position.dart';
import '../research/technology.dart';
import '../resource/resource.dart';
import '../units/unit.dart';

/// Where a building may stand.
enum BuildingSite { cityTile, outsideCity, anyLand, coast, shallows }

/// One number that a level of a building changes.
enum LevelStat {
  food,
  wood,
  stone,
  iron,
  health,
  attack,
  shots,
  garrisonDefence,
  garrisonRoom,

  /// Percent off the price of the units trained here.
  trainingDiscount,

  /// Percent more yield of the buildings it serves.
  yieldBonus,
  people,
  fuelRange,
  cityRadius,
  peopleNeeded,
  claimRadius,
}

/// The numbers of one level.
class LevelRow {
  final int level;
  final Map<LevelStat, int> stats;

  /// What the upgrade from the level before costs (empty at level 1).
  final Map<ResourceType, int> upgradeCost;

  const LevelRow(this.level, this.stats, this.upgradeCost);
}

/// A unit a building trains, from a level of the building on.
typedef Trainee = ({UnitType unit, int fromLevel});

/// Everything the page of one building shows beyond its texts.
class BuildingFacts {
  final BuildingType type;
  final Map<ResourceType, int> cost;

  /// The highest level (null: no limit).
  final int? maxLevel;

  /// How many a player may have (null: no limit).
  final int? playerLimit;
  final BuildingSite site;

  /// The unit that builds it (null: no unit can).
  final UnitType? builder;

  /// The technology it needs (null: none).
  final String? needsTech;
  final List<Trainee> trains;

  /// Empty when the building cannot be upgraded.
  final List<LevelRow> levels;

  const BuildingFacts({
    required this.type,
    required this.cost,
    required this.maxLevel,
    required this.playerLimit,
    required this.site,
    required this.builder,
    required this.needsTech,
    required this.trains,
    required this.levels,
  });
}

abstract final class CodexBuildings {
  static BuildingFacts of(BuildingType type) => BuildingFacts(
        type: type,
        cost: baseBuildingCosts[type] ?? const {},
        maxLevel: maxBuildingLevels[type],
        playerLimit: _playerLimit(type),
        site: siteOf(type),
        builder: builderOf(type),
        needsTech: buildingRequiresTech[type],
        trains: trainedIn(type),
        levels: levelsOf(type),
      );

  static int? _playerLimit(BuildingType type) =>
      landmarkTypes.contains(type) ? 1 : BuildRules.maxPerPlayer[type];

  static BuildingSite siteOf(BuildingType type) {
    if (type == BuildingType.harbour) return BuildingSite.coast;
    if (type == BuildingType.dam) return BuildingSite.shallows;
    if (CityArea.cityOnly.contains(type)) return BuildingSite.cityTile;
    if (CityArea.outsideOnly.contains(type)) return BuildingSite.outsideCity;
    return BuildingSite.anyLand;
  }

  static UnitType? builderOf(BuildingType type) => switch (type) {
        BuildingType.cityCenter => UnitType.settler,
        // The dam is built from the shore (EngineeringRules.buildOnWater).
        BuildingType.dam => UnitType.architect,
        _ when !BuildRules.unitBuildableTypes.contains(type) => null,
        BuildingType.farm => UnitType.farmer,
        BuildingType.lumberCamp => UnitType.lumberjack,
        BuildingType.mine => UnitType.miner,
        BuildingType.barracks => UnitType.commander,
        _ => UnitType.architect,
      };

  /// What the building trains, in the order it offers it.
  static List<Trainee> trainedIn(BuildingType type) {
    final building = _at(type, 1);
    if (building is! UnitTrainer) return const [];
    final first = (building as UnitTrainer).trainableUnits;
    final top = _at(type, maxBuildingLevels[type] ?? 1);
    return [
      for (final unit in (top as UnitTrainer).trainableUnits)
        (unit: unit, fromLevel: first.contains(unit) ? 1 : _levelFor(type, unit)),
    ];
  }

  static int _levelFor(BuildingType type, UnitType unit) {
    var level = 2;
    while (!(_at(type, level) as UnitTrainer).canTrainUnit(unit)) {
      level++;
    }
    return level;
  }

  static Building _at(BuildingType type, int level) {
    var b = Building.create(type, const Position(x: 0, y: 0), ownerID: '');
    while (b.level < level) {
      b = b.upgrade();
    }
    return b;
  }

  /// The levels worth showing: all of a short ladder, else a few steps.
  static List<int> shownLevels(BuildingType type) => switch (type) {
        BuildingType.cityCenter => const [1, 3, 5, CityArea.capitalLevel],
        // A second and a third shot come at levels 8 and 15.
        BuildingType.defensiveTower || BuildingType.fortress => const [1, 5, 8, 15],
        _ => switch (maxBuildingLevels[type]) {
            null => const [1, 2, 5, 10],
            final max when max <= 3 => [for (var l = 1; l <= max; l++) l],
            final max => [1, 3, 5, max],
          },
      };

  static List<LevelRow> levelsOf(BuildingType type) {
    if (maxBuildingLevels[type] == 1) return const [];
    return [
      for (final level in shownLevels(type))
        LevelRow(level, statsAt(type, level), level == 1 ? const {} : _at(type, level - 1).getUpgradeCost()),
    ];
  }

  static Map<LevelStat, int> statsAt(BuildingType type, int level) {
    final b = _at(type, level);
    final (garrisonDefence, garrisonRoom) = GarrisonRules.of(b);
    final claim = TerritorySource.claimOf(b).$2;
    final stats = <LevelStat, int>{};
    for (final e in b.getProduction().entries) {
      stats[switch (e.key) {
        ResourceType.food => LevelStat.food,
        ResourceType.wood => LevelStat.wood,
        ResourceType.stone => LevelStat.stone,
        ResourceType.iron => LevelStat.iron,
      }] = e.value;
    }
    switch (type) {
      case BuildingType.cityCenter:
        final base = _at(type, 1) as UnitTrainer;
        final full = base.getTrainingCost(UnitType.settler)[ResourceType.food]!;
        final now = (b as UnitTrainer).getTrainingCost(UnitType.settler)[ResourceType.food]!;
        stats[LevelStat.cityRadius] = CityArea.radiusFor(level);
        stats[LevelStat.peopleNeeded] = CityArea.peopleNeededFor(level);
        stats[LevelStat.trainingDiscount] = (100 * (full - now) / full).round();
      case BuildingType.barracks:
        stats[LevelStat.trainingDiscount] = ((b as Barracks).trainingDiscount * 100).round();
      case BuildingType.harbour:
        stats[LevelStat.trainingDiscount] = ((b as Harbour).boatDiscount * 100).round();
      case BuildingType.airfield:
        stats[LevelStat.fuelRange] = AirRules.fuelBonus(b);
      case BuildingType.defensiveTower || BuildingType.fortress:
        // A fortress fires like a tower of its level.
        final tower = _at(BuildingType.defensiveTower, level) as DefensiveTower;
        stats[LevelStat.attack] = tower.attackValue;
        stats[LevelStat.shots] = tower.shots;
      case BuildingType.flakTower:
        stats[LevelStat.attack] = (b as FlakTower).attackValue;
      case BuildingType.mill || BuildingType.sawmill || BuildingType.masonsLodge:
        final share = ResearchRules.bonusPerBuilding + ResearchRules.bonusPerLevel * (level - 1);
        stats[LevelStat.yieldBonus] = (share * 100).round();
      case BuildingType.housing:
        stats[LevelStat.people] = CityArea.peoplePerHousingLevel * level;
      default:
        break;
    }
    if (garrisonDefence > 0) stats[LevelStat.garrisonDefence] = garrisonDefence;
    if (type == BuildingType.barracks) stats[LevelStat.garrisonRoom] = garrisonRoom;
    if (type != BuildingType.cityCenter && claim > 0) stats[LevelStat.claimRadius] = claim;
    stats[LevelStat.health] = b.maxHealth;
    return stats;
  }
}

/// Everything the page of one technology shows beyond its texts.
class TechFacts {
  final Technology tech;
  final Map<ResourceType, int> cost;

  /// Rounds a university needs, before anything that shortens it.
  final int turns;
  final List<Technology> needs, leadsTo;
  final List<UnitType> units;
  final List<BuildingType> buildings;

  /// The era this key technology opens (null: not a key).
  final int? opensEra;

  const TechFacts({
    required this.tech,
    required this.cost,
    required this.turns,
    required this.needs,
    required this.leadsTo,
    required this.units,
    required this.buildings,
    required this.opensEra,
  });
}

abstract final class CodexTechs {
  static TechFacts of(Technology tech) {
    final tree = TechTree.standard;
    return TechFacts(
      tech: tech,
      cost: tech.cost,
      turns: tech.turns,
      needs: [for (final id in tech.requires) if (tree.byId(id) case final t?) t],
      leadsTo: [for (final t in tree.technologies) if (t.requires.contains(tech.id)) t],
      units: tech.unlocksUnits,
      buildings: [for (final e in buildingRequiresTech.entries) if (e.value == tech.id) e.key],
      opensEra: EraRules.keyTechs[tech.era] == tech.id ? tech.era + 1 : null,
    );
  }
}

/// One side of a scenario as it starts.
class FactionStart {
  final Faction faction;

  /// Cities at the start, the capital included.
  final int cities;

  /// The places of its cities on the map, the capital first. A start may move a city that cannot stand exactly there.
  final List<RegionSite> sites;

  const FactionStart(this.faction, this.cities, this.sites);
}

abstract final class CodexScenarios {
  /// The sides of [start] on [layer], in the order of the scenario.
  static List<FactionStart> factionsOf(SiteStart start, RegionLayer layer) => [
        for (final f in start.factionsOn(layer))
          () {
            final cities = 1 + start.citiesBesideCapital(f, layer);
            final sites = [
              for (final id in f.regions)
                if (layer.indexOf(id) >= 0) ...layer.regions[layer.indexOf(id)].sites,
            ];
            return FactionStart(f, cities, sites.take(cities).toList());
          }(),
      ];

  /// The era the factions start in that have none of their own.
  static int startEra(Scenario scenario) => scenario.profile.era ?? 1;
}
