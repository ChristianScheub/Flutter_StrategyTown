import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/units/civilian/unit_base_classes.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);
const me = 'player';
const foe = 'ai_player';

/// Grass, with a strip of sea from y = 6 on.
GameState world({List<Unit> units = const [], List<Building> buildings = const [], bool atWar = true}) {
  final tiles = [
    for (var x = -30; x <= 40; x++)
      for (var y = -12; y <= 12; y++) Tile(position: pos(x, y), type: y >= 6 ? TileType.water : TileType.grass),
  ];
  final base = atWar ? GameState.empty().withEveryoneAtWar() : GameState.empty();
  return base.copyWith(
    map: TileMap(seed: 1).withTiles(tiles),
    units: units,
    buildings: [
      ...buildings,
      Building.create(BuildingType.cityCenter, pos(-28, -10), ownerID: me),
      Building.create(BuildingType.cityCenter, pos(38, -10), ownerID: foe),
    ],
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: me,
  );
}

Unit unit(UnitType t, int x, int y, [String owner = me]) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

Building building(BuildingType t, int x, int y, [String owner = me, int level = 1]) {
  var b = Building.create(t, pos(x, y), ownerID: owner);
  while (b.level < level) {
    b = b.upgrade();
  }
  return b;
}

Unit hurt(Unit u, int health) => u.combatCapability == null
    ? u
    : u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: health));

Unit? find(GameState s, Unit u) => GameState.unitById(s.units, u.id);

GameState run(GameState s, GameCommand c) {
  final r = executeCommand(s, c);
  expect(r.ok, isTrue, reason: '${c.type}: ${r.error}');
  return r.state;
}

GameState patrolling(GameState s, Unit u, Position centre) =>
    s.copyWith(patrols: [...s.patrols, Patrol(unitId: u.id, ownerId: u.ownerID, centre: centre)]);

List<Incident> intrusions(GameState s) =>
    [for (final i in s.diplomacy.incidents) if (i.kind == IncidentKind.covertIntrusion) i];

void main() {
  setUp(() => GameRng.seed(1));

  test('a mobile radar finds a stealth bomber from 5 tiles with radar, 8 with AESA radar (D-42)', () {
    for (final (done, reach) in [({'radar'}, 5), ({'radar', 'aesa_radar'}, 8)]) {
      final radar = unit(UnitType.mobileRadar, 0, 0);
      final bomber = unit(UnitType.stealthBomber, reach, 0, foe);
      final s = world(units: [radar, bomber]).copyWith(research: {me: PlayerResearch(completed: done)});
      expect(AirDefence.sees(s, me, bomber, pos(reach, 0)), isTrue, reason: '$done');
      expect(AirDefence.sees(s, me, bomber, pos(reach + 1, 0)), isFalse, reason: '$done');
    }
  });

  group('a carrier sunk by a sea mine', () {
    final field = building(BuildingType.airfield, 0, 0);
    final carrier = hurt(unit(UnitType.carrier, 4, 8), 1);
    final parked = unit(UnitType.bomber, 4, 8);
    final guard = unit(UnitType.fighter, 4, 8);
    GameState mined(GameState s) => s.copyWith(mines: {GameState.mineKey(pos(5, 8)): foe});

    test('loses its parked aircraft, a patrolling one flies to another base', () {
      final s = mined(patrolling(world(units: [carrier, parked, guard], buildings: [field]), guard, pos(4, 2)));
      final next = run(s, MoveUnit(me, carrier.id, pos(5, 8)));
      expect(find(next, carrier), isNull);
      expect(find(next, parked), isNull);
      final arrived = find(next, guard)!;
      expect(arrived.position, pos(0, 0));
      expect(arrived.currentHealth, guard.currentHealth - (guard.maxHealth * AirLosses.emergencyDamage).round());
      expect(arrived.actionsLeft, 0);
      expect(next.patrols, isEmpty);
    });
  });

  group('an emergency flight counts as flown', () {
    final doomed = building(BuildingType.airfield, 0, 0, foe).copyWith(currentHealth: 1);
    final refuge = building(BuildingType.airfield, 8, 0, foe);
    final guard = unit(UnitType.fighter, 0, 0, foe);

    test('for a computer player, during another turn', () {
      final soldier = unit(UnitType.soldierTroop, -1, 0);
      final s = patrolling(world(units: [soldier, guard], buildings: [doomed, refuge]), guard, pos(3, 3));
      final next = run(s, Attack(me, soldier.id, pos(0, 0)));
      expect(find(next, guard)!.position, pos(8, 0));
      expect(find(next, guard)!.actionsLeft, 0);
    });

    test('for a computer player, at the round end', () {
      final tower = building(BuildingType.defensiveTower, -2, 0);
      final s = patrolling(world(units: [guard], buildings: [doomed, refuge, tower]), guard, pos(8, 3));
      final next = TurnService.finishRound(s);
      expect(find(next, guard)!.position, pos(8, 0));
      expect(find(next, guard)!.actionsLeft, 0);
    });
  });

  group('a stealth aircraft found over closed land (D-37)', () {
    // Peace; the foe owns the land round its city at (38, -10) and a barracks at (10, 0).
    final home = building(BuildingType.airfield, 0, 0);
    final land = building(BuildingType.cityCenter, 12, 0, foe, 4);
    final radar = unit(UnitType.mobileRadar, 12, 1, foe);
    final away = building(BuildingType.airfield, 24, 0);
    GameState at(Unit flyer, {bool watched = true}) => world(
            units: [flyer, if (watched) radar], buildings: [home, land, away], atWar: false)
        .copyWith(research: {foe: const PlayerResearch(completed: {'radar', 'aesa_radar'})});

    test('is an incident although nothing fires, once', () {
      final plane = unit(UnitType.stealthFighter, 0, 0);
      final report = AirApproach.fly(at(plane), [plane.id], [for (var x = 0; x <= 12; x++) pos(x, 0)]);
      expect(report.$2.hits, isEmpty);
      expect(intrusions(report.$1), hasLength(1));
      expect(intrusions(AirApproach.fly(report.$1, [plane.id], [for (var x = 0; x <= 12; x++) pos(x, 0)]).$1),
          hasLength(1));
    });

    test('is none while nobody finds it', () {
      final plane = unit(UnitType.stealthFighter, 0, 0);
      final next = AirApproach.fly(at(plane, watched: false), [plane.id], [for (var x = 0; x <= 12; x++) pos(x, 0)]).$1;
      expect(intrusions(next), isEmpty);
    });

    test('is one on a relocation too, and the aircraft stays', () {
      final plane = unit(UnitType.stealthFighter, 0, 0);
      final next = run(at(plane), AirRelocate(me, [plane.id], pos(24, 0)));
      expect(intrusions(next), hasLength(1));
      expect(find(next, plane)!.position, pos(24, 0));
    });

    test('is one at the round end over the centre of its patrol', () {
      final plane = unit(UnitType.stealthFighter, 0, 0);
      final s = patrolling(at(plane), plane, pos(12, 0));
      final next = TurnService.finishRound(s);
      expect(intrusions(next), hasLength(1));
      expect(find(next, plane)!.position, pos(0, 0));
    });
  });

  group('flak by level', () {
    test('a flak tower reaches one tile further from level 8 and from level 15', () {
      expect([for (final l in [1, 7, 8, 14, 15]) AirDefence.rangeOfLevel(l)],
          [for (final extra in [0, 0, 1, 1, 2]) AirDefence.rangeOfLevel(1) + extra]);
    });

    test('an airfield has flak from level 8, growing like a flak tower of level 1 to 3', () {
      final state = world();
      expect(AirDefence.ofBuilding(state, building(BuildingType.airfield, 0, 0, me, 7)), isNull);
      for (final (level, tower) in [(8, 1), (9, 2), (10, 3)]) {
        final flak = AirDefence.ofBuilding(state, building(BuildingType.airfield, 0, 0, me, level))!;
        expect(flak.attack, AirDefence.attackOfLevel(tower), reason: 'level $level');
        expect(flak.shots, 1);
        expect(flak.range, AirDefence.rangeOfLevel(1));
      }
    });
  });

  group('fire on the way', () {
    for (final (type, y) in [(UnitType.samLauncher, 3), (UnitType.flakCruiser, 6)]) {
      test('a ${type.name} fires once a round on approach', () {
        final gun = unit(type, 5, y, foe);
        final first = unit(UnitType.fighter, 0, 0), second = unit(UnitType.fighter, 0, 0);
        final path = [for (var x = 0; x <= 10; x++) pos(x, 3)];
        final s = world(units: [gun, first, second]);
        final (next, report) = AirApproach.fly(s, [first.id], path);
        expect(report.hits.map((h) => h.shooterId), [gun.id]);
        expect(AirApproach.fly(next, [second.id], path).$2.hits, isEmpty);
        // The same shot is its own attack's and the round end's.
        expect(AirDefence.ofUnit(next, find(next, gun)!)!.shots, 0);
      });
    }

    test('at peace a flak tower fires at a found stealth aircraft over its land, an incident', () {
      final land = building(BuildingType.cityCenter, 12, 0, foe, 4);
      final flak = building(BuildingType.flakTower, 12, 1, foe);
      final plane = unit(UnitType.stealthFighter, 0, 0);
      final s = world(units: [plane], buildings: [land, flak], atWar: false)
          .copyWith(research: {foe: const PlayerResearch(completed: {'radar', 'aesa_radar'})});
      final (next, report) = AirApproach.fly(s, [plane.id], [for (var x = 0; x <= 12; x++) pos(x, 0)]);
      expect(report.hits, isNotEmpty);
      expect(intrusions(next), hasLength(1));
    });

    test('a relocation is not shot at', () {
      final flak = building(BuildingType.flakTower, 6, 2, foe);
      final plane = unit(UnitType.bomber, 0, 0);
      final s = world(units: [plane], buildings: [building(BuildingType.airfield, 0, 0), building(BuildingType.airfield, 12, 0), flak]);
      final next = run(s, AirRelocate(me, [plane.id], pos(12, 0)));
      expect(find(next, plane)!.currentHealth, plane.currentHealth);
      expect(next.shotsUsed, isEmpty);
    });
  });

  group('an airlift shot down', () {
    final field = building(BuildingType.airfield, 0, 0);
    for (final (moment, flakX, lost) in [('before the pick-up', -8, false), ('after the pick-up', 14, true)]) {
      test('$moment ${lost ? 'loses' : 'keeps'} the passengers', () {
        final helicopter = (unit(UnitType.transportHelicopter, 0, 0) as CivilianUnit).copyWithBase(currentHealth: 1);
        final passenger = unit(UnitType.soldierTroop, lost ? 4 : -10, 0);
        final drop = pos(lost ? 8 : -4, 0);
        final flak = building(BuildingType.flakTower, flakX, 0, foe);
        final s = world(units: [helicopter, passenger], buildings: [field, flak]);
        final next = run(s, AirLift(me, helicopter.id, [passenger.id], drop));
        expect(find(next, helicopter), isNull);
        expect(find(next, passenger) == null, lost);
        if (!lost) expect(find(next, passenger)!.position, passenger.position);
      });
    }
  });

  test('an airfield lost with its captured city takes the parked aircraft, a patrol flies off', () {
    final city = building(BuildingType.cityCenter, 0, 0, foe);
    final field = building(BuildingType.airfield, 1, 0, foe);
    final refuge = building(BuildingType.airfield, 12, 0, foe);
    final parked = unit(UnitType.bomber, 1, 0, foe);
    final guard = unit(UnitType.fighter, 1, 0, foe);
    final s = patrolling(world(units: [parked, guard], buildings: [city, field, refuge]), guard, pos(3, 0));
    final taken = AirLosses.settle(s, CityFall.take(s, city.id, me));
    expect(taken.buildings.firstWhere((b) => b.id == field.id).ownerID, me);
    expect(find(taken, parked), isNull);
    expect(find(taken, guard)!.position, pos(12, 0));
  });

  test('the round end fires first, then repairs, then gives shots and orders back', () {
    final field = building(BuildingType.airfield, 0, 0, foe);
    final flak = building(BuildingType.flakTower, 2, 0);
    final full = unit(UnitType.bomber, 0, 0, foe);
    final plane = hurt(full, full.maxHealth - 1);
    final s = world(units: [plane], buildings: [field, flak]);
    final shot = AirDefence.ofBuilding(s, flak)!.damage(s, plane, false);
    expect(shot, lessThan(plane.currentHealth));
    final next = TurnService.finishRound(s);
    // Repaired from what the fire left, not from before it.
    final left = plane.currentHealth - shot + (plane.maxHealth * AirRules.airfieldRepair).round();
    expect(find(next, plane)!.currentHealth, left.clamp(0, plane.maxHealth));
    expect(next.shotsUsed, isEmpty);
    expect(find(next, plane)!.actionsLeft, plane.maxActions);
  });
}
