import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

GameState world({List<Unit> units = const [], List<Building> buildings = const []}) {
  var map = TileMap(seed: 1);
  for (var x = -24; x <= 40; x++) {
    for (var y = -12; y <= 12; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: TileType.grass));
    }
  }
  return GameState.empty().withEveryoneAtWar().copyWith(
    map: map,
    units: units,
    // Cities far off, so that nobody is out at a round's end.
    buildings: [
      ...buildings,
      Building.create(BuildingType.cityCenter, pos(-20, -10), ownerID: 'player'),
      Building.create(BuildingType.cityCenter, pos(36, 10), ownerID: 'ai_player'),
    ],
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: 'player',
  );
}

Unit unit(UnitType t, int x, int y, [String owner = 'player']) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

Building building(BuildingType t, int x, int y, [String owner = 'player']) => Building.create(t, pos(x, y), ownerID: owner);

Unit hurt(Unit u, int health) => u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: health));

Unit? find(GameState s, Unit u) => GameState.unitById(s.units, u.id);

Building? at(GameState s, Building b) => s.buildings.where((x) => x.id == b.id).firstOrNull;

GameState run(GameState s, GameCommand c) {
  final r = executeCommand(s, c);
  expect(r.ok, isTrue, reason: '${c.type}: ${r.error}');
  return r.state;
}

void main() {
  setUp(() => GameRng.seed(1));

  group('a parked aircraft', () {
    final field = building(BuildingType.airfield, 1, 0, 'ai_player');

    test('is a target for every attacker, with the highest counter and no defence', () {
      final soldier = unit(UnitType.soldierTroop, 0, 0);
      final plane = unit(UnitType.bomber, 1, 0, 'ai_player');
      final s = world(units: [soldier, plane], buildings: [field]);
      expect(CombatRules.targetAt(s, soldier, pos(1, 0))?.id, plane.id);
      final breakdown = CombatSystem.breakdown(s, soldier, plane);
      expect(breakdown.kind, CounterTable.maxMatchup);
      expect(breakdown.defencePoints, 0);
      expect(breakdown.damage, (soldier.attackValue * CounterTable.maxMatchup).round());
      final next = run(s, Attack('player', soldier.id, pos(1, 0)));
      final left = find(next, plane)?.currentHealth ?? 0;
      expect(plane.currentHealth - left, breakdown.damage.clamp(0, plane.currentHealth));
    });

    test('is hit after the troops on its airfield', () {
      final soldier = unit(UnitType.soldierTroop, 0, 0);
      final plane = unit(UnitType.bomber, 1, 0, 'ai_player');
      final guard = unit(UnitType.soldierTroop, 1, 0, 'ai_player');
      final s = world(units: [soldier, plane, guard], buildings: [field]);
      expect(CombatRules.targetAt(s, soldier, pos(1, 0))?.id, guard.id);
    });

    test('passes what is left of an attack on to the airfield, which then falls like a tower', () {
      final soldier = unit(UnitType.soldierTroop, 0, 0);
      final plane = hurt(unit(UnitType.bomber, 1, 0, 'ai_player'), 1);
      final s = world(units: [soldier, plane], buildings: [field]);
      final next = run(s, Attack('player', soldier.id, pos(1, 0)));
      expect(find(next, plane), isNull);
      expect(at(next, field)!.currentHealth, lessThan(field.currentHealth));
    });
  });

  group('an airfield', () {
    test('is taken in breach by a melee unit, at half its level', () {
      final soldier = unit(UnitType.soldierTroop, 0, 0);
      var field = building(BuildingType.airfield, 1, 0, 'ai_player');
      while (field.level < 8) {
        field = field.upgrade();
      }
      field = field.copyWith(currentHealth: 1);
      final next = run(world(units: [soldier], buildings: [field]), Attack('player', soldier.id, pos(1, 0)));
      final taken = at(next, field)!;
      expect(taken.ownerID, 'player');
      expect(taken.level, 4);
      expect(taken, isA<Airfield>());
    });

    test('with aircraft on it cannot be demolished', () {
      final architect = unit(UnitType.architect, 0, 0);
      final plane = unit(UnitType.fighter, 0, 0);
      final s = world(units: [architect, plane], buildings: [building(BuildingType.airfield, 0, 0)]);
      expect(executeCommand(s, Demolish('player', architect.id)).error, ActionError.aircraftAboard);
    });
  });

  group('a lost base', () {
    test('takes its parked aircraft with it', () {
      final soldier = unit(UnitType.soldierTroop, 0, 0);
      final field = building(BuildingType.airfield, 1, 0, 'ai_player').copyWith(currentHealth: 1);
      final plane = unit(UnitType.fighter, 1, 0, 'ai_player');
      var s = world(units: [soldier, plane], buildings: [field]);
      final lost = s.copyWith(buildings: [for (final b in s.buildings) if (b.id != field.id) b]);
      expect(find(AirLosses.settle(s, lost), plane), isNull);
    });

    test('sends a patrolling aircraft to the next base with a free seat, at half health less', () {
      final field = building(BuildingType.airfield, 0, 0);
      final other = building(BuildingType.airfield, 10, 0);
      final plane = unit(UnitType.fighter, 0, 0);
      final s = world(units: [plane], buildings: [field, other]).copyWith(
          patrols: [Patrol(unitId: plane.id, ownerId: 'player', centre: pos(6, 0))]);
      final lost = s.copyWith(buildings: [for (final b in s.buildings) if (b.id != field.id) b]);
      final next = AirLosses.settle(s, lost);
      expect(find(next, plane)!.position, pos(10, 0));
      expect(find(next, plane)!.currentHealth, plane.currentHealth - (plane.maxHealth * 0.5).round());
      expect(next.patrols, isEmpty);
    });

    test('loses the patrolling aircraft when no base is in reach', () {
      final field = building(BuildingType.airfield, 0, 0);
      final plane = unit(UnitType.fighter, 0, 0);
      final s = world(units: [plane], buildings: [field]).copyWith(
          patrols: [Patrol(unitId: plane.id, ownerId: 'player', centre: pos(6, 0))]);
      final lost = s.copyWith(buildings: [for (final b in s.buildings) if (b.id != field.id) b]);
      final next = AirLosses.settle(s, lost);
      expect(find(next, plane), isNull);
      expect(next.patrols, isEmpty);
    });
  });

  group('repair at the round end', () {
    test('only for an aircraft that did not fly', () {
      final field = building(BuildingType.airfield, 0, 0);
      final full = unit(UnitType.fighter, 0, 0);
      final rested = hurt(unit(UnitType.fighter, 0, 0), 10);
      final flew = hurt(unit(UnitType.fighter, 0, 0), 10).spent();
      final next = TurnService.finishRound(world(units: [rested, flew], buildings: [field]));
      expect(find(next, rested)!.currentHealth, 10 + (full.maxHealth * 0.35).round());
      expect(find(next, flew)!.currentHealth, 10);
    });
  });

  group('through a whole command or round', () {
    test('a tower fells the parked aircraft before it hurts the airfield', () {
      final field = building(BuildingType.airfield, 3, 0);
      final plane = unit(UnitType.fighter, 3, 0).spent(); // it flew, so it is not repaired
      final s = world(units: [plane], buildings: [field, building(BuildingType.defensiveTower, 0, 0, 'ai_player')]);
      final next = TurnService.finishRound(s);
      expect(at(next, field)!.currentHealth, field.currentHealth);
      expect(find(next, plane)?.currentHealth ?? 0, lessThan(plane.currentHealth));
    });

    test('a carrier lost in the fire of the round end costs a patrolling aircraft its health once', () {
      var carrier = unit(UnitType.carrier, 3, 0);
      carrier = hurt(carrier, 1);
      final field = building(BuildingType.airfield, 18, 0); // too far for the fuel of the old rules
      final plane = unit(UnitType.fighter, 3, 0).spent(); // it flew, so it is not repaired
      var s = world(units: [carrier, plane], buildings: [field, building(BuildingType.defensiveTower, 0, 0, 'ai_player')]);
      s = s.copyWith(
          map: s.map.withTile(Tile(position: pos(3, 0), type: TileType.water)),
          patrols: [Patrol(unitId: plane.id, ownerId: 'player', centre: pos(10, 0))]);
      final next = TurnService.finishRound(s);
      expect(find(next, carrier), isNull);
      expect(find(next, plane)!.position, pos(18, 0));
      expect(find(next, plane)!.currentHealth, plane.currentHealth - (plane.maxHealth * 0.5).round());
    });

    test('an AWACS arrives from its emergency flight with half its health', () {
      final field = building(BuildingType.airfield, 0, 0);
      final other = building(BuildingType.airfield, 10, 0);
      final plane = unit(UnitType.awacs, 0, 0);
      final s = world(units: [plane], buildings: [field, other])
          .copyWith(patrols: [Patrol(unitId: plane.id, ownerId: 'player', centre: pos(4, 0))]);
      final next = AirLosses.settle(s, s.copyWith(buildings: [for (final b in s.buildings) if (b.id != field.id) b]));
      expect(find(next, plane)!.currentHealth, plane.currentHealth - (plane.maxHealth * 0.5).round());
    });

    test('an area attack counts every fallen aircraft once and loses nothing of the rest', () {
      final rockets = unit(UnitType.rocketLauncher, 0, 0);
      final weak = hurt(unit(UnitType.bomber, 4, 0, 'ai_player'), 1);
      final other = hurt(unit(UnitType.bomber, 4, 0, 'ai_player'), 5);
      final s = world(units: [rockets, weak, other], buildings: [building(BuildingType.airfield, 4, 0, 'ai_player')]);
      final next = run(s, Attack('player', rockets.id, pos(4, 0)));
      expect(find(next, weak), isNull);
      expect(find(next, other), isNull);
      expect(next.playerManager.allPlayers.firstWhere((p) => p.id == 'player').kills, 2);
    });

    test('nothing of an attack goes into an aircraft the attacker does not see', () {
      final cannon = unit(UnitType.cannon, 0, 0);
      final seen = hurt(unit(UnitType.fighter, 4, 0, 'ai_player'), 1);
      final hidden = unit(UnitType.stealthBomber, 4, 0, 'ai_player');
      final s = world(units: [cannon, seen, hidden], buildings: [building(BuildingType.airfield, 4, 0, 'ai_player')]);
      final next = run(s, Attack('player', cannon.id, pos(4, 0)));
      expect(find(next, seen), isNull);
      expect(find(next, hidden)!.currentHealth, hidden.currentHealth);
    });
  });
}
