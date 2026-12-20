import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/units/civilian/unit_base_classes.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

/// Grass everywhere from -20 to 20.
GameState land(List<Building> buildings, {Set<Position> water = const {}}) {
  var map = TileMap(seed: 1);
  for (var x = -20; x <= 20; x++) {
    for (var y = -20; y <= 20; y++) {
      map = map.withTile(Tile(
          position: pos(x, y),
          type: water.contains(pos(x, y)) ? TileType.water : TileType.grass,
          hasBuilding: buildings.any((b) => b.position == pos(x, y))));
    }
  }
  return GameState.empty().copyWith(map: map, buildings: buildings);
}

Building bld(BuildingType t, int x, int y, {String owner = 'p1'}) => Building.create(t, pos(x, y), ownerID: owner);

Unit hurt(UnitType t, int x, int y, {String owner = 'p1'}) {
  final u = UnitFactory.createUnit(t, pos(x, y), ownerID: owner);
  return u.combatCapability != null
      ? u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: 1))
      : (u as CivilianUnit).copyWithBase(currentHealth: 1);
}

void main() {
  setUp(() => GameRng.seed(1));

  // A level 1 city at (0,0): core radius 2, land radius 5. A foreign level 1 city at (15,0).
  final city = bld(BuildingType.cityCenter, 0, 0);
  final enemy = bld(BuildingType.cityCenter, 15, 0, owner: 'p2');

  HealZone zone(Unit u, List<Building> buildings) => HealZones.of(land(buildings)).zoneOf(u);

  group('where a unit stands', () {
    test('next to the centre: the centre tile and its four neighbours', () {
      for (final p in [pos(0, 0), pos(1, 0), pos(-1, 0), pos(0, 1), pos(0, -1)]) {
        expect(zone(hurt(UnitType.soldierTroop, p.x, p.y), [city]), HealZone.centre, reason: '$p');
      }
      expect(zone(hurt(UnitType.farmer, 1, 1), [city]), HealZone.core); // diagonal: Manhattan distance 2
    });

    test('the rest of the core, other own land, land nobody owns', () {
      expect(zone(hurt(UnitType.soldierTroop, 2, 0), [city]), HealZone.core);
      expect(zone(hurt(UnitType.soldierTroop, 4, 0), [city]), HealZone.ownLand);
      expect(zone(hurt(UnitType.soldierTroop, 5, 0), [city]), HealZone.ownLand);
      expect(zone(hurt(UnitType.soldierTroop, 6, 0), [city]), HealZone.unclaimed);
    });

    test('land of another player, also inside its core and beside its city', () {
      expect(zone(hurt(UnitType.soldierTroop, 15, 0), [city, enemy]), HealZone.foreign);
      expect(zone(hurt(UnitType.soldierTroop, 16, 0), [city, enemy]), HealZone.foreign);
      expect(zone(hurt(UnitType.soldierTroop, 18, 0), [city, enemy]), HealZone.foreign);
    });

    test('a barracks heals combat units next to it, not civilians, and not in foreign land', () {
      final barracks = bld(BuildingType.barracks, 3, 1);
      expect(zone(hurt(UnitType.soldierTroop, 3, 2), [city, barracks]), HealZone.centre);
      expect(zone(hurt(UnitType.farmer, 3, 2), [city, barracks]), HealZone.ownLand);
      // A barracks of p1 that stands in the land of p2: the units beside it are in foreign land.
      final enclave = bld(BuildingType.barracks, 17, 0);
      expect(zone(hurt(UnitType.soldierTroop, 17, 1), [city, enemy, enclave]), HealZone.foreign);
    });

    test('a combat unit beside an own barracks on land nobody owns heals in full, a civilian does not', () {
      final barracks = bld(BuildingType.barracks, 10, 10);
      expect(zone(hurt(UnitType.soldierTroop, 10, 11), [city, barracks]), HealZone.centre);
      expect(zone(hurt(UnitType.farmer, 10, 11), [city, barracks]), HealZone.unclaimed);
    });

    test('a unit on its own barracks tile inside foreign land is on its own land; its neighbours are foreign', () {
      final enclave = bld(BuildingType.barracks, 17, 0);
      final all = [city, enemy, enclave];
      expect(zone(hurt(UnitType.soldierTroop, 17, 0), all), HealZone.centre);
      expect(zone(hurt(UnitType.soldierTroop, 17, 1), all), HealZone.foreign);
      // Such a barracks is no place to send a wounded unit to.
      final zones = HealZones.of(land(all));
      expect(zones.homesFor(hurt(UnitType.soldierTroop, 3, 3)), [city.position]);
    });

    test('a boat on water that a city claims: next to the centre in full, farther off as other own land', () {
      final water = {pos(1, 0), pos(4, 0)};
      final state = land([city], water: water);
      final zones = HealZones.of(state);
      expect(zones.zoneOf(hurt(UnitType.warship, 1, 0)), HealZone.centre);
      expect(zones.zoneOf(hurt(UnitType.warship, 4, 0)), HealZone.ownLand);
    });

    test('an own building tile inside foreign land is the owner\'s land (an enclave)', () {
      final wall = bld(BuildingType.wall, 16, 0);
      expect(zone(hurt(UnitType.soldierTroop, 16, 0), [city, enemy, wall]), HealZone.ownLand);
    });
  });

  group('how much a zone heals', () {
    List<int> healed(List<(int, int)> places, List<Building> buildings,
        {bool anywhere = false, UnitType type = UnitType.soldierTroop}) {
      final units = [for (final (x, y) in places) hurt(type, x, y)];
      final zones = HealZones.of(land(buildings));
      final next = HealingRules.heal(units, zones.zoneOf, healsAnywhere: (_) => anywhere);
      return [for (var i = 0; i < units.length; i++) next[i].currentHealth - units[i].currentHealth];
    }

    final max = UnitFactory.createUnit(UnitType.soldierTroop, pos(0, 0), ownerID: 'p1').maxHealth;

    test('20 % at the centre, 10 % on the rest of the core, 5 % on other own land (at least minHeal)', () {
      final amounts = healed([(1, 0), (2, 0), (4, 0)], [city]);
      expect(amounts, [(max * 0.2).round(), (max * 0.1).round(), (max * 0.05).round().clamp(HealingRules.minHeal, max)]);
      expect(amounts[0], greaterThan(amounts[1]));
      expect(amounts[1], greaterThan(amounts[2]));
    });

    test('nothing on land nobody owns, a quarter with the research; nothing in foreign land, research or not', () {
      expect(healed([(8, 0)], [city]), [0]);
      expect(healed([(8, 0)], [city], anywhere: true), [(max * 0.2 / 4).round().clamp(HealingRules.minHeal, max)]);
      expect(healed([(15, 0), (16, 0)], [city, enemy]), [0, 0]);
      expect(healed([(15, 0), (16, 0)], [city, enemy], anywhere: true), [0, 0]);
    });

    test('the research raises the share of every zone', () {
      final units = [hurt(UnitType.soldierTroop, 1, 0), hurt(UnitType.soldierTroop, 2, 0)];
      final zones = HealZones.of(land([city]));
      final next = HealingRules.heal(units, zones.zoneOf, fractionFor: (_) => 0.3);
      expect(next[0].currentHealth - 1, (max * 0.3).round());
      expect(next[1].currentHealth - 1, (max * 0.15).round());
    });
  });

  test('the plague blocks a unit that is not next to an own city centre (a barracks does not count)', () {
    final barracks = bld(BuildingType.barracks, 3, 1);
    final state = land([city, barracks]);
    final zones = HealZones.of(state);
    expect(zones.atOwnCentre(hurt(UnitType.soldierTroop, 1, 0)), isTrue);
    expect(zones.atOwnCentre(hurt(UnitType.soldierTroop, 3, 2)), isFalse);
    expect(zones.atOwnCentre(hurt(UnitType.soldierTroop, 1, 0, owner: 'p2')), isFalse);
  });
}
