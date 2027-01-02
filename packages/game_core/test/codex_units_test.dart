import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// The view-models of the encyclopedia's unit pages.
void main() {
  UnitProfile of(UnitType type) => UnitProfile.of(type);
  List<UnitAbility> notes(UnitType type) => [for (final n in of(type).notes) n.ability];

  test('every unit is trained somewhere, for a price', () {
    for (final type in UnitCatalog.units) {
      expect(of(type).trainers, isNotEmpty, reason: type.name);
      for (final t in of(type).trainers) {
        expect(t.cost, isNotEmpty, reason: type.name);
      }
    }
  });

  test('the fighting values are those of the unit made by the factory', () {
    for (final type in [UnitType.knight, UnitType.archer, UnitType.soldierTroop, UnitType.commander]) {
      final combat = UnitFactory.createUnit(type, const Position(x: 0, y: 0), ownerID: '').combatCapability!;
      expect(of(type).attack, combat.attackValue, reason: type.name);
      expect(of(type).defence, combat.defenseValue, reason: type.name);
      expect(of(type).health, combat.maxHealth, reason: type.name);
    }
    expect(of(UnitType.settler).attack, isNull);
    expect(of(UnitType.settler).health, greaterThan(0));
  });

  test('a price is the one the building asks', () {
    final architect = of(UnitType.architect).trainers.single;
    expect(architect.building, BuildingType.cityCenter);
    expect(architect.cost, CityCenter.create(const Position(x: 0, y: 0), ownerID: '').getTrainingCost(UnitType.architect));

    final knight = of(UnitType.knight).trainers;
    expect(knight.map((t) => t.building), containsAll([BuildingType.barracks, BuildingType.fortress]));
    final barracks = knight.firstWhere((t) => t.building == BuildingType.barracks);
    expect(barracks.level, 3);
    expect(barracks.cost,
        Barracks(id: '', position: const Position(x: 0, y: 0), level: 3, ownerID: '').getTrainingCost(UnitType.knight));
  });

  test('the upgrade line runs from the oldest to the newest', () {
    const line = [UnitType.galley, UnitType.warship, UnitType.galleon];
    for (final type in line) {
      expect(of(type).upgradeLine, line, reason: type.name);
    }
    expect(of(UnitType.cannon).successor, UnitType.howitzer);
    expect(of(UnitType.cannon).upgradeCost, UnitUpgradeRules.price(UnitType.cannon, UnitType.howitzer));
    expect(of(UnitType.settler).upgradeLine, [UnitType.settler]);
  });

  test('where several types become one the line starts there, and each of them shows its own way', () {
    const line = [UnitType.cannon, UnitType.howitzer, UnitType.selfPropelledGun];
    for (final type in line) {
      expect(of(type).upgradeLine, line, reason: type.name);
    }
    expect(of(UnitType.cannon).predecessors, unorderedEquals([UnitType.catapult, UnitType.ram]));
    expect(of(UnitType.catapult).upgradeLine, [UnitType.catapult, ...line]);
    expect(of(UnitType.ram).upgradeLine, [UnitType.ram, ...line]);
    expect(of(UnitType.musketeer).predecessors, unorderedEquals([
      UnitType.soldierTroop, UnitType.archer, UnitType.legionary, UnitType.pikeman, UnitType.mercenary,
    ]));
    expect(of(UnitType.selfPropelledGun).upgradeCost, isEmpty);
  });

  test('matchups follow the counter table and the domain factors', () {
    final sam = of(UnitType.samLauncher);
    expect(sam.strongAgainst.where((m) => m.domain == UnitDomain.air).single.factor, 2.5);
    expect(sam.weakAgainst.where((m) => m.domain == UnitDomain.land).single.factor, 0.5);
    for (final type in UnitCatalog.units) {
      final spec = UnitSpecs.of(type);
      // The factors are those of the fight, type and domain together.
      for (final m in [...of(type).strongAgainst, ...of(type).weakAgainst]) {
        if (m.role != null) expect(m.factor, CounterTable.matchup(spec, UnitSpecs.of(m.example!)), reason: type.name);
      }
      for (final m in of(type).counteredBy) {
        expect(m.factor, greaterThan(1), reason: type.name);
        for (final from in m.only) {
          expect(m.factor, CounterTable.matchup(UnitSpecs.of(from), spec), reason: type.name);
        }
      }
    }
    expect(of(UnitType.settler).strongAgainst, isEmpty);
  });

  test('what a unit can do is noted', () {
    expect(notes(UnitType.settler), [UnitAbility.foundsCity]);
    expect(notes(UnitType.cannon), [UnitAbility.wrecksBuildings, UnitAbility.cannotCapture]);
    expect(notes(UnitType.soldierTroop), [UnitAbility.capturesBuildings]);
    expect(notes(UnitType.archer), [UnitAbility.cannotCapture]);
    expect(notes(UnitType.nuclearWarhead),
        containsAll([UnitAbility.nuclearBlast, UnitAbility.needsManhattanProject, UnitAbility.usedUp]));
    expect(notes(UnitType.submarine), contains(UnitAbility.hidden));
    expect(notes(UnitType.destroyer), contains(UnitAbility.detectsSubmarines));
    expect(of(UnitType.scoutPlane).sight, greaterThan(Vision.sight));
    expect(of(UnitType.architect).builds, contains(BuildingType.wall));
    expect(of(UnitType.miner).gathers.keys, containsAll([ResourceType.stone, ResourceType.iron]));
  });
}
