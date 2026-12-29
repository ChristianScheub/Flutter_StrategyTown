import 'package:game_core/game_core.dart';
import 'package:test/test.dart';
import 'package:game_core/testing/air.dart' show pos, world;

Unit u(UnitType type, int x, int y) =>
    UnitFactory.createUnit(type, pos(x, y), ownerID: 'player');
Building airfield(int x, int y) =>
    Building.create(BuildingType.airfield, pos(x, y), ownerID: 'player');

void main() {
  test(
      'a transport plane loads and unloads ordinary troops only on an own runway',
      () {
    final plane = u(UnitType.transportPlane, 0, 0);
    final soldier = u(UnitType.soldierTroop, -1, 0);
    var s = world(units: [plane, soldier]);
    expect(NavalRules.embark(s, 'player', soldier.id, plane.id).error,
        ActionError.noRunway);
    s = world(
        units: [plane, soldier], buildings: [airfield(0, 0)]);
    final loaded = NavalRules.embark(s, 'player', soldier.id, plane.id);
    expect(loaded.ok, isTrue);
    expect(
        NavalRules.disembark(loaded.state.copyWith(buildings: [airfield(0, 1)]), 'player', soldier.id, pos(0, 1)).error,
        ActionError.noRunway);
    final landed =
        NavalRules.disembark(loaded.state, 'player', soldier.id, pos(0, 1));
    expect(landed.ok, isTrue);
  });

  test('a plane is left only on its runway; a helicopter needs none', () {
    final plane = u(UnitType.transportPlane, 0, 0);
    final para = u(UnitType.paratrooper, -1, 0);
    var s = world(units: [plane, para]);
    expect(NavalRules.embark(s, 'player', para.id, plane.id).error, ActionError.noRunway);
    final aboard = NavalRules.embark(s.copyWith(buildings: [airfield(0, 0)]), 'player', para.id, plane.id);
    expect(NavalRules.disembark(aboard.state.copyWith(buildings: []), 'player', para.id, pos(0, 1)).error, ActionError.noRunway);
    expect(NavalRules.disembark(aboard.state, 'player', para.id, pos(0, 4)).error, ActionError.notAdjacent);
    expect(NavalRules.disembark(aboard.state, 'player', para.id, pos(0, 1)).ok, isTrue);
    final heli = u(UnitType.transportHelicopter, -4, 0);
    final soldier = u(UnitType.soldierTroop, -3, 0);
    s = world(units: [heli, soldier]);
    final loaded = NavalRules.embark(s, 'player', soldier.id, heli.id);
    expect(loaded.ok, isTrue);
    expect(NavalRules.disembark(loaded.state, 'player', soldier.id, pos(-4, 1)).ok,
        isTrue);
  });

  test('two helicopter seats and no third', () {
    final heli = u(UnitType.transportHelicopter, -4, 0);
    final troops = [for (var y = -1; y <= 1; y++) u(UnitType.soldierTroop, y == 0 ? -3 : -4, y)];
    var state = world(units: [heli, ...troops]);
    for (final troop in troops.take(2)) {
      final result = NavalRules.embark(state, 'player', troop.id, heli.id);
      expect(result.ok, isTrue);
      state = result.state;
    }
    expect(NavalRules.embark(state, 'player', troops.last.id, heli.id).error, ActionError.boatFull);
  });

  test('aircraft radius, attack profiles and sonar', () {
    const types = [UnitType.fighter, UnitType.jetFighter, UnitType.bomber, UnitType.jetBomber,
      UnitType.heavyBomber, UnitType.strikeFighter, UnitType.aswHelicopter, UnitType.transportHelicopter];
    expect(types.map((t) => UnitSpecs.of(t).radius), [14,18,12,16,12,16,12,12]);
    expect(UnitSpecs.of(UnitType.heavyBomber).buildingDamage, 8);
    expect(UnitSpecs.of(UnitType.jetBomber).buildingDamage, 5);
    expect(UnitSpecs.of(UnitType.strikeFighter).strongAgainst[UnitDomain.land], 1.2);
    expect(UnitSpecs.of(UnitType.aswHelicopter).detects[StealthMedium.submerged], 4);
    expect(UnitSpecs.of(UnitType.destroyer).detects[StealthMedium.submerged], 6);
  });
}
