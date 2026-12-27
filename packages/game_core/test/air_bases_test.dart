import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

/// Land for x <= 9, sea for x >= 10.
GameState world(
    {List<Unit> units = const [], List<Building> buildings = const [], Diplomacy? diplomacy}) {
  var map = TileMap(seed: 1);
  for (var x = -24; x <= 40; x++) {
    for (var y = -12; y <= 12; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: x >= 10 ? TileType.water : TileType.grass));
    }
  }
  var s = GameState.empty().withEveryoneAtWar().copyWith(
    map: map,
    units: units,
    buildings: buildings,
    diplomacy: diplomacy,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: 'player',
    research: {'player': const PlayerResearch(completed: {'flight', 'fighters'})},
  );
  var res = s.getPlayerResources('player');
  for (final t in ResourceType.values) {
    res = res.add(t, 3000);
  }
  return s.updatePlayerResources('player', res);
}

Unit unit(UnitType t, int x, int y, [String owner = 'player']) =>
    UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

Building building(BuildingType t, int x, int y, [String owner = 'player']) =>
    Building.create(t, pos(x, y), ownerID: owner);

void main() {
  setUp(() => GameRng.seed(1));

  group('bases', () {
    test('an airfield has 8 seats and one more per level', () {
      final field = building(BuildingType.airfield, 0, 0);
      expect(AirBases.seatsAt(world(buildings: [field]), 'player', pos(0, 0)), 8);
      final upgraded = field.copyWith(level: 4);
      expect(AirBases.seatsAt(world(buildings: [upgraded]), 'player', pos(0, 0)), 11);
      expect(AirBases.seatsAt(world(buildings: [upgraded]), 'ai', pos(0, 0)), 0);
    });

    test('a full airfield trains no aircraft', () {
      final field = building(BuildingType.airfield, 0, 0);
      final planes = [for (var i = 0; i < 8; i++) unit(UnitType.scoutPlane, 0, 0)];
      final full = world(buildings: [field], units: planes);
      expect(TrainingRules.trainUnit(full, 'player', field.id, UnitType.fighter).error, ActionError.airfieldFull);
      final room = world(buildings: [field], units: planes.sublist(1));
      expect(TrainingRules.trainUnit(room, 'player', field.id, UnitType.fighter).ok, isTrue);
    });

    test('a carrier takes its aircraft along, and two own carriers do not share a tile', () {
      final carrier = unit(UnitType.carrier, 12, 0);
      final other = unit(UnitType.carrier, 13, 0);
      final plane = unit(UnitType.fighter, 12, 0);
      final s = world(units: [carrier, other, plane]);
      expect(MovementRules.moveUnit(s, 'player', carrier.id, pos(13, 0)).error, ActionError.occupied);
      final moved = MovementRules.moveUnit(s, 'player', carrier.id, pos(11, 0));
      expect(moved.ok, isTrue);
      expect(GameState.unitById(moved.state.units, plane.id)!.position, pos(11, 0));
    });
  });

  group('a carrier on closed water', () {
    test('is moved with its aircraft, stealth ones included, and not onto another own carrier', () {
      final carrier = unit(UnitType.carrier, 12, 0);
      final other = unit(UnitType.carrier, 13, 0);
      final plane = unit(UnitType.fighter, 12, 0);
      final stealth = unit(UnitType.stealthFighter, 12, 0);
      final city = building(BuildingType.cityCenter, 8, 0, 'ai');
      final s = world(units: [carrier, other, plane, stealth], buildings: [city], diplomacy: const Diplomacy());
      final (after, _) = TerritoryExpulsion.settle(s);
      Position at(Unit u) => GameState.unitById(after.units, u.id)!.position;
      expect(at(carrier), isNot(pos(12, 0)));
      expect(at(carrier), isNot(at(other)));
      expect(at(plane), at(carrier));
      expect(at(stealth), at(carrier));
    });

    test('is not offered the tile of another own carrier', () {
      final carrier = unit(UnitType.carrier, 12, 0);
      final s = world(units: [carrier, unit(UnitType.carrier, 13, 0)]);
      expect(MovementRules.validMoves(s, carrier), isNot(contains(pos(13, 0))));
    });
  });

  group('radius and path', () {
    test('the air mastery adds one tile per two levels, at most five', () {
      final plane = unit(UnitType.fighter, 0, 0);
      int radius(int level) {
        final s = world(units: [plane]).copyWith(research: {
          'player': PlayerResearch(mastery: {MasteryLine.air: level})
        });
        return AirFlight.radiusOf(s, plane);
      }

      expect(radius(0), 14);
      expect(radius(3), 15);
      expect(radius(10), 19);
      expect(radius(20), 19);
    });

    test('a path keeps out of closed land, a stealth aircraft flies over it', () {
      // A city of a player at peace in the middle of the straight way; its land reaches 5 tiles from it.
      final city = building(BuildingType.cityCenter, 5, 0, 'ai');
      final plane = unit(UnitType.fighter, -2, 0);
      final stealth = unit(UnitType.stealthFighter, -2, 0);
      final s = world(units: [plane, stealth], buildings: [city], diplomacy: const Diplomacy());
      expect(TerritoryRules.isClosedAt(s, 'player', pos(5, 0)), isTrue);
      final around = AirFlight.path(s, plane, pos(-2, 0), pos(12, 0), 40)!;
      expect(around.first, pos(-2, 0));
      expect(around.last, pos(12, 0));
      expect(around.length, greaterThan(15));
      expect(around.where((p) => TerritoryRules.isClosedAt(s, 'player', p)), isEmpty);
      for (var i = 1; i < around.length; i++) {
        expect(around[i].manhattanDistance(around[i - 1]), 1);
      }
      expect(AirFlight.path(s, plane, pos(-2, 0), pos(12, 0), 14), isNull);
      expect(AirFlight.path(s, plane, pos(-2, 0), pos(5, 0), 40), isNull);
      expect(AirFlight.path(s, stealth, pos(-2, 0), pos(12, 0), 40), hasLength(15));
    });
  });

  group('relocating', () {
    final home = building(BuildingType.airfield, 0, 0);
    final away = building(BuildingType.airfield, -20, 0);

    test('moves the aircraft to the other base and uses its order', () {
      final plane = unit(UnitType.fighter, 0, 0);
      final s = world(units: [plane], buildings: [home, away]);
      final r = executeCommand(s, AirRelocate('player', [plane.id], pos(-20, 0)));
      expect(r.ok, isTrue, reason: '${r.error}');
      expect(r.state.units.single.position, pos(-20, 0));
      expect(r.state.units.single.actionsLeft, 0);
      expect(r.state.units.single.canMove, isFalse);
      expect(executeCommand(r.state, AirRelocate('player', [plane.id], pos(0, 0))).error, ActionError.alreadyFlown);
    });

    test('reaches twice the radius and needs a free seat and a base', () {
      final plane = unit(UnitType.fighter, 0, 0);
      final far = building(BuildingType.airfield, 29, 0);
      final s = world(units: [plane], buildings: [home, far]);
      expect(executeCommand(s, AirRelocate('player', [plane.id], pos(29, 0))).error, ActionError.outOfRange);
      expect(executeCommand(s, AirRelocate('player', [plane.id], pos(3, 0))).error, ActionError.noAirBase);
      final there = [for (var i = 0; i < 8; i++) unit(UnitType.fighter, -20, 0)];
      final full = world(units: [plane, ...there], buildings: [home, away]);
      expect(executeCommand(full, AirRelocate('player', [plane.id], pos(-20, 0))).error, ActionError.airfieldFull);
    });

    test('takes aircraft to a carrier, and a squad needs seats for all', () {
      final carrier = unit(UnitType.carrier, 12, 0);
      final planes = [for (var i = 0; i < 6; i++) unit(UnitType.fighter, 0, 0)];
      final s = world(units: [carrier, ...planes], buildings: [home]);
      final ids = [for (final p in planes) p.id];
      expect(executeCommand(s, AirRelocate('player', ids, pos(12, 0))).error, ActionError.carrierFull);
      final r = executeCommand(s, AirRelocate('player', ids.sublist(1), pos(12, 0)));
      expect(r.ok, isTrue, reason: '${r.error}');
      expect(AirBases.aircraftAt(r.state, 'player', pos(12, 0)), hasLength(5));
    });
  });

  group('the turn of a player', () {
    test('ends its patrols and reveals, and only its own', () {
      final mine = unit(UnitType.fighter, 1, 1);
      final theirs = unit(UnitType.fighter, 2, 2, 'ai');
      final s = world(units: [mine, theirs]).copyWith(patrols: [
        Patrol(unitId: mine.id, ownerId: 'player', centre: pos(1, 1)),
        Patrol(unitId: theirs.id, ownerId: 'ai', centre: pos(2, 2)),
        Patrol(unitId: 'gone', ownerId: 'ai', centre: pos(2, 2)),
      ], reveals: [
        Reveal(playerId: 'player', centre: pos(3, 3), radius: 8),
      ]);
      final r = executeCommand(s, const BeginTurn('player'));
      expect(r.state.patrols.map((p) => p.ownerId), ['ai', 'ai']);
      expect(r.state.reveals, isEmpty);
      // A round that ends starts the turn of the people, not of the computer players, and forgets fallen aircraft.
      final next = TurnService.finishRound(s);
      expect(next.patrols.single.unitId, theirs.id);
      expect(next.reveals, isEmpty);
    });

    test('patrols, reveals and used shots are saved', () {
      final s = world().copyWith(
        patrols: [Patrol(unitId: 'a', ownerId: 'ai', centre: pos(2, 2))],
        reveals: [Reveal(playerId: 'player', centre: pos(3, 3), radius: 8)],
        shotsUsed: {'tower': 2},
      );
      final back = GameState.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);
      expect(back.patrols, s.patrols);
      expect(back.reveals, s.reveals);
      expect(back.patrols.single.centre, pos(2, 2));
      expect(back.reveals.single.radius, 8);
      expect(back.shotsUsed, {'tower': 2});
      expect(world().toJson().containsKey('patrols'), isFalse);
    });
  });

  test('the air commands survive the codec', () {
    const at = Position(x: 2, y: -3);
    for (final c in <GameCommand>[
      const AirAttack('player', ['a', 'b'], at, escortIds: ['c']),
      const AirAttack('player', ['a'], at),
      const AirScout('player', ['a'], at),
      const AirPatrol('player', ['a'], at),
      const AirRelocate('player', ['a'], at),
      const AirJump('player', 'a', at),
      const AirLift('player', 'h', ['a', 'b'], at),
      const BeginTurn('player'),
    ]) {
      final json = jsonDecode(jsonEncode(CommandCodec.toJson(c))) as Map<String, dynamic>;
      expect(CommandCodec.toJson(CommandCodec.fromJson(json)), json, reason: c.type);
    }
  });
}
