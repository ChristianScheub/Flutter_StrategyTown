import 'dart:convert';

import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:game_core/src/rules/city_names.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

Unit unit(UnitType t, Position p, String owner) => UnitFactory.createUnit(t, p, ownerID: owner);

/// [state] with the players 'me' and 'ai' in the game.
GameState withPlayers(GameState state) => state.copyWith(
      playerManager: PlayerManager(players: {
        for (final id in ['me', 'ai']) id: Player.ai(id: id, name: id, resources: ResourcesCollection.initial()),
      }),
    );

GameState world({List<Unit> units = const [], List<Building> buildings = const [], bool fog = true}) =>
    GameState.empty().copyWith(units: units, buildings: buildings, fogOfWar: fog).withEveryoneAtWar();

/// Moves [u] to [to] as a command would, and lets its player look around.
GameState moved(GameState state, Unit u, Position to) {
  final after = state.copyWith(units: [
    for (final x in state.units) x.id == u.id ? x.copyWith(position: to) : x,
  ]);
  return FogRules.afterCommand(state, after, MoveUnit(u.ownerID, u.id, to));
}

void main() {
  CentralAi.install();
  setUp(() => GameRng.seed(1));

  group('without fog of war', () {
    test('everybody knows everything, and the game stays as it was', () {
      final state = world(
        units: [unit(UnitType.rider, pos(0, 0), 'me'), unit(UnitType.rider, pos(80, 0), 'ai')],
        buildings: [Building.create(BuildingType.cityCenter, pos(90, 0), ownerID: 'ai')],
        fog: false,
      );
      expect(identical(Perception.of(state, 'me'), state), isTrue);
      final json = state.toJson();
      expect(json.containsKey('fogOfWar'), isFalse);
      expect(json.containsKey('fogMemory'), isFalse);
      final after = moved(state, state.units.first, pos(70, 0));
      expect(after.fogMemory, isEmpty);
      expect(FogRules.endOfRound(after), same(after));
    });
  });

  group('fog of war', () {
    test('a player sees 12 tiles around its units and buildings, and what its allies see', () {
      final mine = unit(UnitType.soldierTroop, pos(0, 0), 'me');
      final ally = unit(UnitType.soldierTroop, pos(100, 0), 'friend');
      var state = world(units: [mine, ally], buildings: [Building.create(BuildingType.farm, pos(0, 40), ownerID: 'me')]);
      var vision = Vision.of(state, 'me');
      expect(vision.sees(pos(12, 0)), isTrue);
      expect(vision.sees(pos(6, -6)), isTrue);
      expect(vision.sees(pos(13, 0)), isFalse);
      expect(vision.sees(pos(0, 52)), isTrue, reason: 'buildings see too');
      expect(vision.sees(pos(100, 5)), isFalse);
      state = state.copyWith(
          diplomacy: state.diplomacy.withRelation('me', 'friend', Relation(DiplomaticStatus.alliance, since: 1)));
      vision = Vision.of(state, 'me');
      expect(vision.sees(pos(100, 5)), isTrue, reason: 'allies share their sight');
    });

    test('a parked aircraft sees only as far as its base; on patrol it sees from the centre with its own sight', () {
      final plane = unit(UnitType.awacs, pos(0, 0), 'me');
      final parked = Vision.of(world(units: [plane]), 'me');
      expect(parked.sees(pos(12, 0)), isTrue);
      expect(parked.sees(pos(13, 0)), isFalse);
      final patrolling = Vision.of(
          world(units: [plane]).copyWith(patrols: [Patrol(unitId: plane.id, ownerId: 'me', centre: pos(20, 0))]), 'me');
      expect(patrolling.sees(pos(32 + plane.spec.vision, 0)), isTrue);
      expect(patrolling.sees(pos(33 + plane.spec.vision, 0)), isFalse);
    });

    test('the others\' units are known only in sight', () {
      final mine = unit(UnitType.rider, pos(0, 0), 'me');
      final near = unit(UnitType.rider, pos(10, 0), 'ai');
      final far = unit(UnitType.rider, pos(30, 0), 'ai');
      final seen = Perception.of(world(units: [mine, near, far]), 'me');
      expect(seen.units.map((u) => u.id), [mine.id, near.id]);
    });

    test('a building once seen is remembered as it was, and forgotten when seen gone', () {
      final scout = unit(UnitType.rider, pos(0, 0), 'me');
      final city = Building.create(BuildingType.cityCenter, pos(40, 0), ownerID: 'ai');
      var state = world(units: [scout], buildings: [city]);
      expect(Perception.of(state, 'me').buildings, isEmpty, reason: 'never seen');

      state = moved(state, scout, pos(30, 0));
      expect(state.fogMemory['me']!.buildings.keys, [city.id]);
      expect(Perception.of(state, 'me').buildings.map((b) => b.id), [city.id]);

      // The scout goes home; the city is still remembered, as it was.
      state = moved(state, GameState.unitById(state.units, scout.id)!, pos(0, 0));
      final upgraded = city.copyWith(level: 3);
      state = state.copyWith(buildings: [upgraded]);
      final remembered = Perception.of(state, 'me').buildings.single;
      expect(remembered.level, city.level, reason: 'what it saw, not what is there now');
      expect(Perception.lastSeen(state, 'me', city.id), state.turn);

      // The city is destroyed out of sight: still remembered until seen again.
      state = state.copyWith(buildings: const []);
      expect(Perception.of(state, 'me').buildings.single.id, city.id);
      state = moved(state, GameState.unitById(state.units, scout.id)!, pos(30, 0));
      expect(Perception.of(state, 'me').buildings, isEmpty);
      expect(state.fogMemory['me']!.buildings, isEmpty);
    });

    test('at the end of a round every player remembers what it sees', () {
      final mine = Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: 'me');
      final theirs = Building.create(BuildingType.farm, pos(8, 0), ownerID: 'ai');
      final state = FogRules.endOfRound(world(buildings: [mine, theirs]));
      expect(state.fogMemory['me']!.buildings.keys, [theirs.id]);
      expect(state.fogMemory['ai']!.buildings.keys, [mine.id]);
    });

    test('the memory is saved and read back with the game', () {
      final scout = unit(UnitType.rider, pos(0, 0), 'me');
      final city = Building.create(BuildingType.cityCenter, pos(20, 0), ownerID: 'ai');
      final state = CityNames.assign(moved(world(units: [scout], buildings: [city]), scout, pos(10, 0))); // as every game that is saved
      final back = GameState.fromJson(jsonDecode(jsonEncode(state.toJson())) as Map<String, dynamic>);
      expect(back.fogOfWar, isTrue);
      expect(back.fogMemory['me']!.buildings[city.id]!.building.position, city.position);
      expect(back.fogMemory, state.fogMemory);
    });

    test('a player out of sight is still in the game as the others know it', () {
      CentralPlayers.verbose = false;
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 3, distance: StartDistance.far);
      final notifier = c.read(gameStateProvider.notifier);
      notifier.setFogOfWar(true);
      final state = c.read(gameStateProvider).copyWith(turn: 5);
      final ids = state.playerManager.playerIds.toList();
      final known = Perception.of(state, ids.first);
      expect(known.units.every((u) => u.ownerID == ids.first), isTrue, reason: 'the others start far away');
      expect(known.activePlayerIds, state.activePlayerIds);
      expect(known.isEliminated(ids.last), isFalse);
    });

    test('a computer player sees the game as its player knows it; its commands change the game itself', () {
      final mine = unit(UnitType.rider, pos(0, 0), 'me');
      final hidden = unit(UnitType.rider, pos(40, 0), 'ai');
      final session = PlayerSession(world(units: [mine, hidden]), 'me');
      expect(session.state.units.map((u) => u.id), [mine.id]);
      expect(session.real.units, hasLength(2));
    });
  });

  group('exploring', () {
    test('a computer player that knows no enemy city sends a fighter out to look', () {
      final city = Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: 'me');
      final rider = unit(UnitType.rider, pos(1, 0), 'me');
      final theirs = Building.create(BuildingType.cityCenter, pos(60, 0), ownerID: 'ai');
      final session = PlayerSession(withPlayers(world(units: [rider], buildings: [city, theirs])), 'me');
      final mem = AiMemory();
      ExploreModule(TurnContext(session, mem, AiProfile.balanced)).run();
      final moved = GameState.unitById(session.real.units, rider.id)!;
      expect(mem.scoutId, rider.id);
      expect(moved.position.manhattanDistance(pos(0, 0)), greaterThan(1), reason: 'it set off');
      expect(mem.scoutTarget, isNotNull);
    });

    test('without fog of war, or with an enemy city known, no scout is sent', () {
      final city = Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: 'me');
      final rider = unit(UnitType.rider, pos(1, 0), 'me');
      for (final (fog, enemyAt) in [(false, 60), (true, 10)]) {
        final theirs = Building.create(BuildingType.cityCenter, pos(enemyAt, 0), ownerID: 'ai');
        final session = PlayerSession(world(units: [rider], buildings: [city, theirs], fog: fog), 'me');
        final mem = AiMemory();
        ExploreModule(TurnContext(session, mem, AiProfile.balanced)).run();
        expect(mem.scoutId, isNull);
        if (fog) {
          // At war with an enemy city known, the rider is the city's lookout instead.
          expect(mem.pickets[city.id], rider.id);
        } else {
          expect(GameState.unitById(session.real.units, rider.id)!.position, rider.position);
        }
      }
    });
  });

  group('the remembered buildings', () {
    test('stay in the order of their ids as the memory changes', () {
      final all = [for (var i = 0; i < 12; i++) Building.create(BuildingType.farm, pos(100 + i, 0), ownerID: 'ai')]
        ..sort((a, b) => a.id.compareTo(b.id));
      var state = world();
      // Some come first, others between them later, some go, then all.
      for (final held in [
        [5, 2, 9],
        [2, 9, 11, 0, 7],
        [7, 11],
        <int>[],
        [for (var i = 11; i >= 0; i--) i],
      ]) {
        state = state.copyWith(fogMemory: {
          'me': FogMemory({for (final i in held) all[i].id: RememberedBuilding(all[i], 1)}),
        });
        expect([for (final r in Perception.remembered(state, 'me')) r.building.id], [for (final i in [...held]..sort()) all[i].id]);
      }
    });
  });

  group('games with fog of war', () {
    test('computer players play, explore and replay exactly with fog of war', () {
      // Every step of the computer players' knowledge is compared with working it out anew.
      PerceptionTracker.check = true;
      addTearDown(() => PerceptionTracker.check = false);
      CentralPlayers.verbose = false;
      CentralPlayers.agentErrors = 0;
      GameRng.seed(5);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 3, distance: StartDistance.near);
      final notifier = c.read(gameStateProvider.notifier);
      notifier.setFogOfWar(true);
      for (final id in c.read(gameStateProvider).playerManager.playerIds) {
        notifier.setAiPlayerProfile(id, AiDifficulty.medium.profile);
      }
      final recorder = GameRecorder.start(c.read(gameStateProvider));
      final ctl = c.read(gameControllerProvider);
      for (var i = 0; i < 70 && !c.read(gameStateProvider).isGameOver; i++) {
        ctl.endTurn();
      }
      recorder.stop();
      final end = c.read(gameStateProvider);
      expect(CentralPlayers.agentErrors, 0);
      expect(end.fogOfWar, isTrue);
      expect(end.fogMemory.values.any((m) => !m.isEmpty), isTrue, reason: 'someone found someone');
      final r = GameRecorder.replay(recorder.toText());
      expect(r.rejected, 0);
      expect(r.mismatches, 0);
      expect(GameRecorder.checksum(r.state), GameRecorder.checksum(end));
    }, timeout: const Timeout(Duration(minutes: 3)));
  });
}
