import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

void main() {
  group('buildings', () {
    test('every building has its facts', () {
      for (final type in BuildingType.values) {
        final facts = CodexBuildings.of(type);
        expect(facts.cost, baseBuildingCosts[type], reason: type.name);
        expect(facts.maxLevel, maxBuildingLevels[type], reason: type.name);
        expect(facts.levels.isEmpty, maxBuildingLevels[type] == 1, reason: type.name);
        for (final row in facts.levels) {
          expect(row.stats[LevelStat.health], greaterThan(0), reason: type.name);
          expect(row.upgradeCost.isEmpty, row.level == 1, reason: type.name);
        }
      }
    });

    test('the builder is the unit that can build it', () {
      const at = Position(x: 0, y: 0);
      // Open land, a field for the farm, a wood for the lumber camp, stone for the mine.
      const tiles = [
        Tile(position: at, type: TileType.grass),
        Tile(position: at, type: TileType.grass, resourceType: ResourceType.food),
        Tile(position: at, type: TileType.forest),
        Tile(position: at, type: TileType.grass, resourceType: ResourceType.stone),
      ];
      for (final type in BuildingType.values) {
        // The settler founds cities; the dam is built from the shore (EngineeringRules).
        if (type == BuildingType.cityCenter || type == BuildingType.dam) continue;
        final builder = CodexBuildings.builderOf(type);
        if (builder == null) {
          expect(BuildRules.unitBuildableTypes, isNot(contains(type)), reason: type.name);
          continue;
        }
        final unit = UnitFactory.createUnit(builder, at, ownerID: 'h') as BuilderUnit;
        expect(tiles.any((t) => unit.canBuild(type, t)), isTrue, reason: type.name);
      }
    });

    test('the knight of the barracks comes at level 3', () {
      final trains = {for (final t in CodexBuildings.trainedIn(BuildingType.barracks)) t.unit: t.fromLevel};
      expect(trains[UnitType.knight], 3);
      expect(trains[UnitType.archer], 1);
      expect(CodexBuildings.trainedIn(BuildingType.farm), isEmpty);
    });

    test('the levels show what the rules give', () {
      final barracks = CodexBuildings.statsAt(BuildingType.barracks, 10);
      expect(barracks[LevelStat.trainingDiscount], (Barracks.maxTrainingDiscount * 100).round());
      final farm = CodexBuildings.statsAt(BuildingType.farm, 5);
      expect(farm[LevelStat.food], greaterThan(CodexBuildings.statsAt(BuildingType.farm, 1)[LevelStat.food]!));
      expect(CodexBuildings.statsAt(BuildingType.housing, 3)[LevelStat.people], 3 * CityArea.peoplePerHousingLevel);
      expect(CodexBuildings.statsAt(BuildingType.defensiveTower, 8)[LevelStat.shots], 2);
      final flak = CodexBuildings.statsAt(BuildingType.flakTower, 15);
      expect(flak[LevelStat.shots], AirDefence.shotsOfLevel(15));
      expect(flak[LevelStat.range], AirDefence.rangeOfLevel(15));
      expect(flak[LevelStat.attack], AirDefence.attackOfLevel(15));
      expect(CodexBuildings.statsAt(BuildingType.airfield, 1)[LevelStat.seats], 0, reason: 'no line at level 1');
      expect(CodexBuildings.statsAt(BuildingType.airfield, 3)[LevelStat.seats], 2, reason: 'seats beyond those of level 1');
    });

    test('limits', () {
      expect(CodexBuildings.of(BuildingType.library).playerLimit, 3);
      expect(CodexBuildings.of(BuildingType.arena).playerLimit, 1);
      expect(CodexBuildings.of(BuildingType.farm).playerLimit, isNull);
    });
  });

  group('research', () {
    test('needs and leads to mirror each other', () {
      for (final tech in TechTree.standard.technologies) {
        final facts = CodexTechs.of(tech);
        expect(facts.needs.map((t) => t.id), tech.requires, reason: tech.id);
        for (final next in facts.leadsTo) {
          expect(next.requires, contains(tech.id), reason: next.id);
        }
        expect(facts.turns, EraRules.turnsOf(tech));
        expect(facts.cost, EraRules.costOf(tech));
      }
    });

    test('unlocks and key technologies', () {
      final tree = TechTree.standard;
      expect(CodexTechs.of(tree.byId('sawmilling')!).buildings, [BuildingType.sawmill]);
      expect(CodexTechs.of(tree.byId('bronze_weapons')!).opensEra, 2);
      expect(CodexTechs.of(tree.byId('archery')!).opensEra, isNull);
    });
  });

  group('scenarios', () {
    test('every side has its cities and places', () {
      for (final scenario in ScenarioCatalog.all) {
        final start = scenario.start as SiteStart;
        final layer = Maps.layerOf(start.regions);
        final sides = CodexScenarios.factionsOf(start, layer);
        expect(sides.length, start.factionsOn(layer).length);
        for (final side in sides) {
          expect(side.cities, 1 + start.citiesBesideCapital(side.faction, layer), reason: side.faction.id);
          expect(side.sites, isNotEmpty, reason: side.faction.id);
          expect(side.sites.length, lessThanOrEqualTo(side.cities));
        }
      }
    });
  });
}
