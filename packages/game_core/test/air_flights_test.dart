import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

GameState world({List<Unit> units = const [], List<Building> buildings = const [], Diplomacy? diplomacy}) {
  var map = TileMap(seed: 1);
  for (var x = -24; x <= 40; x++) {
    for (var y = -12; y <= 12; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: TileType.grass));
    }
  }
  return GameState.empty().withEveryoneAtWar().copyWith(
    map: map,
    units: units,
    buildings: buildings,
    diplomacy: diplomacy,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: 'player',
  );
}

Unit unit(UnitType t, int x, int y, [String owner = 'player']) =>
    UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

Building building(BuildingType t, int x, int y, [String owner = 'player']) =>
    Building.create(t, pos(x, y), ownerID: owner);

Unit? find(GameState s, Unit u) => GameState.unitById(s.units, u.id);

GameState run(GameState s, GameCommand c) {
  final r = executeCommand(s, c);
  expect(r.ok, isTrue, reason: '${c.type}: ${r.error}');
  return r.state;
}

void main() {
  setUp(() => GameRng.seed(1));
  final home = building(BuildingType.airfield, 0, 0);

  group('attack', () {
    test('strikes the target and comes home spent', () {
      final bomber = unit(UnitType.bomber, 0, 0);
      final target = unit(UnitType.legionary, 8, 0, 'ai');
      final s = world(units: [bomber, target], buildings: [home]);
      final next = run(s, AirAttack('player', [bomber.id], pos(8, 0)));
      expect(find(next, target)?.currentHealth ?? 0, lessThan(target.currentHealth));
      expect(find(next, bomber)!.position, pos(0, 0));
      expect(find(next, bomber)!.actionsLeft, 0);
    });

    test('is refused beyond the radius and without a target', () {
      final bomber = unit(UnitType.bomber, 0, 0);
      final target = unit(UnitType.legionary, 13, 0, 'ai');
      final s = world(units: [bomber, target], buildings: [home]);
      expect(executeCommand(s, AirAttack('player', [bomber.id], pos(13, 0))).error, ActionError.outOfRange);
      expect(executeCommand(s, AirAttack('player', [bomber.id], pos(4, 0))).error, ActionError.nothingToAttack);
    });

    test('a flak tower on the way fires, more shots at higher levels', () {
      final planes = [for (var i = 0; i < 3; i++) unit(UnitType.bomber, 0, 0)];
      final target = unit(UnitType.legionary, 12, 0, 'ai');
      final low = building(BuildingType.flakTower, 6, 3, 'ai');
      int hurt(Building flak) {
        final s = world(units: [...planes, target], buildings: [home, flak]);
        final report = AirMissions.attack(s, 'player', [for (final p in planes) p.id], pos(12, 0)).$2!;
        expect(report.hits.map((h) => h.targetId).toSet(), hasLength(report.hits.length));
        return report.hits.length;
      }

      expect(hurt(low), 1);
      expect(hurt(low.copyWith(level: 8)), 2);
      expect(hurt(low.copyWith(level: 15)), 3);
    });

    test('a shot used on the way is gone for the rest of the round', () {
      final a = unit(UnitType.bomber, 0, 0);
      final b = unit(UnitType.bomber, 0, 0);
      final target = unit(UnitType.legionary, 10, 0, 'ai');
      final flak = building(BuildingType.flakTower, 5, 1, 'ai');
      var s = world(units: [a, b, target], buildings: [home, flak]);
      s = run(s, AirAttack('player', [a.id], pos(10, 0)));
      expect(s.shotsUsed[flak.id], 1);
      final second = AirMissions.attack(s, 'player', [b.id], pos(10, 0)).$2!;
      expect(second.hits, isEmpty);
      // They come back with the next round.
      expect(TurnService.finishRound(s).shotsUsed, isEmpty);
    });

    test('a patrolling fighter intercepts, escorts are hit first and hit back', () {
      final bomber = unit(UnitType.bomber, 0, 0);
      final escort = unit(UnitType.fighter, 0, 0);
      final target = unit(UnitType.legionary, 12, 0, 'ai');
      final enemyHome = building(BuildingType.airfield, 6, 6, 'ai');
      final guard = unit(UnitType.fighter, 6, 6, 'ai');
      var s = world(units: [bomber, escort, target, guard], buildings: [home, enemyHome]).copyWith(currentPlayerId: 'ai');
      s = run(s, AirPatrol('ai', [guard.id], pos(6, 1)));
      expect(s.patrols.single.centre, pos(6, 1));
      final (result, report) = AirMissions.attack(s, 'player', [bomber.id], pos(12, 0), escortIds: [escort.id]);
      expect(result.ok, isTrue, reason: '${result.error}');
      expect(report!.hits.map((h) => h.targetId), [escort.id, guard.id]);
      expect(find(result.state, bomber)!.currentHealth, bomber.currentHealth);
    });

    test('a patrolling aircraft can be attacked at its centre, not at its base', () {
      final enemyHome = building(BuildingType.airfield, 6, 6, 'ai');
      final guard = unit(UnitType.fighter, 6, 6, 'ai');
      final flak = unit(UnitType.mobileFlak, 6, 2);
      var s = world(units: [guard, flak], buildings: [enemyHome]);
      s = run(s.copyWith(currentPlayerId: 'ai'), AirPatrol('ai', [guard.id], pos(6, 1)));
      // It fired at the patrol on its way out; its shot comes back with the next round.
      expect(s.shotsUsed[flak.id], 1);
      expect(executeCommand(s.copyWith(currentPlayerId: 'player'), Attack('player', flak.id, pos(6, 1))).error,
          ActionError.cannotAct);
      s = s.copyWith(currentPlayerId: 'player', shotsUsed: const {});
      final next = run(s, Attack('player', flak.id, pos(6, 1)));
      expect(find(next, guard)!.currentHealth, lessThan(find(s, guard)!.currentHealth));
      expect(find(next, guard)!.position, pos(6, 6));
      expect(next.shotsUsed[flak.id], 1);
    });
  });

  group('scouting and patrol', () {
    test('uncovers the target until the next turn', () {
      final scout = unit(UnitType.scoutPlane, 0, 0);
      final s = world(units: [scout], buildings: [home]).copyWith(fogOfWar: true);
      expect(Vision.of(s, 'player').sees(pos(16, 8)), isFalse);
      final next = run(s, AirScout('player', [scout.id], pos(16, 0)));
      expect(Vision.of(next, 'player').sees(pos(16, 8)), isTrue);
      expect(Vision.of(TurnService.finishRound(next), 'player').sees(pos(16, 8)), isFalse);
    });
  });

  group('jump and airlift', () {
    test('paratroopers jump onto free tiles and act next round', () {
      final plane = unit(UnitType.transportPlane, 0, 0);
      final jumpers = [unit(UnitType.paratrooper, 0, 0), unit(UnitType.paratrooper, 0, 0)];
      final s = world(units: [plane, ...jumpers], buildings: [home])
          .copyWith(cargo: {plane.id: [for (final j in jumpers) j.id]});
      final next = run(s, AirJump('player', plane.id, pos(9, 0)));
      expect([for (final j in jumpers) find(next, j)!.position], [pos(9, 0), pos(10, 0)]);
      expect(next.cargo[plane.id] ?? const [], isEmpty);
      expect(find(next, jumpers.first)!.actionsLeft, 0);
      expect(find(next, plane)!.position, pos(0, 0));
    });

    test('a helicopter lifts units from one tile to another', () {
      final heli = unit(UnitType.transportHelicopter, 0, 0);
      final men = [unit(UnitType.legionary, 4, 0), unit(UnitType.legionary, 4, 0)];
      final s = world(units: [heli, ...men], buildings: [home]);
      final next = run(s, AirLift('player', heli.id, [for (final m in men) m.id], pos(-6, 0)));
      expect([for (final m in men) find(next, m)!.position], [pos(-6, 0), pos(-6, 0)]);
      expect(find(next, heli)!.position, pos(0, 0));
    });
  });
}
