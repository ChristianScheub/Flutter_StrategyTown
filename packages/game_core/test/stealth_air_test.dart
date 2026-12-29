import 'package:game_core/game_core.dart';
import 'package:test/test.dart';
import 'package:game_core/testing/stealth_rules.dart' show foe, make, me, pos, world;

void main() {
  test('the six new types survive a save with their domains and stats', () {
    for (final t in UnitType.values.skip(UnitType.stealthFighter.index).take(6)) {
      final unit = make(t, 3, 0, me);
      expect(UnitFactory.fromJson(unit.toJson()).toJson(), unit.toJson(), reason: t.name);
    }
    expect(UnitSpecs.of(UnitType.stealthFighter).radius, 16);
    expect(UnitSpecs.of(UnitType.stealthBomber).radius, 18);
    final radar = make(UnitType.mobileRadar, 0, 0, me);
    expect(radar.defenseValue, 2);
    expect(radar.isCombatUnit, isFalse);
    expect(radar.isNaval, isFalse);
    expect(make(UnitType.awacs, 0, 0, me).isAir, isTrue);
  });

  test('one trainer and one technology per stage 5 unit', () {
    for (final (type, trainer, tech) in [
      (UnitType.stealthFighter, BuildingType.airfield, 'stealth_technology'),
      (UnitType.stealthBomber, BuildingType.airfield, 'stealth_technology'),
      (UnitType.specialForces, BuildingType.barracks, 'special_forces'),
      (UnitType.nuclearSubmarine, BuildingType.harbour, 'nuclear_propulsion'),
      (UnitType.awacs, BuildingType.airfield, 'aesa_radar'),
      (UnitType.mobileRadar, BuildingType.barracks, 'radar'),
    ]) {
      final trainers = <BuildingType>[];
      for (final b in BuildingType.values) {
        final building = Building.create(b, const Position(x: 0, y: 0), ownerID: me);
        if (building is UnitTrainer && (building as UnitTrainer).canTrainUnit(type)) trainers.add(b);
      }
      expect(trainers, [trainer], reason: type.name);
      expect(TechTree.standard.technologies.where((t) => t.unlocksUnits.contains(type)).single.id, tech);
    }
  });

  test('detector bases and research bonuses apply before subtracting the signature', () {
    void boundary(Object detector, UnitType target, Set<String> techs, int range) {
      var s = world(units: [if (detector is Unit) detector], buildings: [if (detector is Building) detector], done: {me: techs});
      // An aircraft finds only on patrol.
      if (detector is Unit && AirBases.isBased(detector)) {
        s = s.copyWith(patrols: [Patrol(unitId: detector.id, ownerId: me, centre: detector.position)]);
      }
      bool sees(int x) => StealthRules.detectedAt(s, {me}, pos(x, 0), UnitSpecs.of(target).stealth!, owner: foe);
      expect(sees(range), isTrue, reason: '$target $techs at $range');
      expect(sees(range + 1), isFalse, reason: '$target $techs past $range');
    }

    for (final d in [
      Building.create(BuildingType.flakTower, pos(0, 0), ownerID: me),
      Building.create(BuildingType.airfield, pos(0, 0), ownerID: me),
    ]) {
      boundary(d, UnitType.stealthFighter, {}, 2);
      boundary(d, UnitType.stealthFighter, {'radar'}, 3);
      boundary(d, UnitType.stealthFighter, {'radar', 'aesa_radar'}, 6);
    }
    // The mobile radar finds them from farther (D-42: base 7).
    final radar = make(UnitType.mobileRadar, 0, 0, me);
    boundary(radar, UnitType.stealthFighter, {}, 4);
    boundary(radar, UnitType.stealthFighter, {'radar'}, 5);
    boundary(radar, UnitType.stealthFighter, {'radar', 'aesa_radar'}, 8);
    boundary(make(UnitType.awacs, 0, 0, me), UnitType.stealthBomber, {}, 5);
    boundary(make(UnitType.awacs, 0, 0, me), UnitType.stealthBomber, {'radar', 'aesa_radar'}, 9);
    final city = Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: me);
    boundary(city, UnitType.specialForces, {}, 2);
    boundary(city, UnitType.specialForces, {'counter_intelligence'}, 4);
    boundary(make(UnitType.destroyer, 0, 0, me), UnitType.nuclearSubmarine, {'sonar', 'sonar_networks'}, 6);
  });

  test('special forces sabotage damages an enemy building only at war', () {
    final squad = make(UnitType.specialForces, 0, 0, 'player');
    final farm = Building.create(BuildingType.farm, pos(1, 0), ownerID: 'ai_player');
    final s = world(units: [squad], buildings: [farm]).copyWith(playerManager: PlayerManager.withDefaultPlayersAndAI());
    ActionResult strike(GameState state) => CombatRules.attack(state, 'player', squad.id, farm.position);
    expect(strike(s).ok, isFalse);
    final hit = strike(s.withEveryoneAtWar());
    expect(hit.ok, isTrue, reason: hit.error.toString());
    expect(squad.spec.buildingDamage, 3);
    expect(squad.spec.captures, isFalse);
    expect(hit.state.buildings.firstOrNull?.currentHealth ?? 0, lessThan(farm.currentHealth));
  });
}
