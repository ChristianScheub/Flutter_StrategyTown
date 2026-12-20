// The free game through the kit (concept PR 4): `Scenario.free`, the plans of the three façade methods, the circle placement
// (`placeSettlerCircle`), the helper of the backend, and what a failed start leaves behind.
import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/rules/start/settler_circle.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

import 'support/fingerprint.dart';
import 'support/games.dart';
import 'support/legacy_start.dart';

void main() {
  group('Scenario.free', () {
    test('is a circle start, has no faction, and is not a scenario of a game', () {
      expect(Scenario.free.start, isA<CircleStart>());
      expect(Scenario.free.defaultFaction, isNull);
      expect(startFree().live.scenario, isNull, reason: 'a free game has no ScenarioState');
    });

    test('resolves a set-up to the plan the façade uses, and GameStarter starts it', () {
      resetGlobals(seed: 4);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      const setup = GameSetup(levels: ['medium', 'easy'], styles: ['rusher', null], distance: StartDistance.far);
      final outcome = c.read(gameStarterProvider).startNow(Scenario.free, setup);
      expect(outcome, isA<GameStarted>());
      final viaStarter = startFingerprint(Game(c, true));
      final viaFacade = startFingerprint(startFree(setup: setup, seed: 4));
      expect(viaStarter, viaFacade, reason: 'the same plan, the same game (the names are the façade\'s: Player and Computer)');
    });

    test('a plan for a scenario with sites cannot be made of a scenario without', () {
      expect(() => SitePlan(scenario: Scenario.free, defaultProfile: AiDifficulty.easy.profile, factionId: null, setup: const GameSetup()), throwsArgumentError);
    });
  });

  group('the plans', () {
    final easy = AiDifficulty.easy.profile;

    test('a free game: the human first, the opponents by name, ids and levels, the human to play', () {
      final plan = CirclePlan.free(const GameSetup(levels: ['easy', 'hardRules'], styles: [null, 'turtle'], distance: StartDistance.huge), defaultProfile: easy);
      expect([for (final s in plan.seats) (s.name, s.id, s.isAi, s.level, s.style)], [
        ('Player', 'human_player_1', false, null, null),
        ('Computer', 'ai_player_1', true, 'easy', null),
        ('Computer 2', 'ai_player_2', true, 'hardRules', 'turtle'),
      ]);
      expect((plan.radius, plan.currentId), (StartDistance.huge.radius, 'human_player_1'));
    });

    test('a computer-only game: none to play for nobody, the first otherwise, only the city gap as an option', () {
      final plan = CirclePlan.aiOnly(count: 2, cityGap: 9, radius: 15, defaultProfile: easy);
      expect([for (final s in plan.seats) s.id], ['ai_player_1', 'ai_player_2']);
      expect((plan.currentId, plan.radius, plan.options.cityGap, plan.options.fogOfWar), ('ai_player_1', 15, 9, false));
      expect(CirclePlan.aiOnly(count: 0, defaultProfile: easy).currentId, isNull);
    });

    test('a custom game: the first human plays, else the first player; ids default by place', () {
      expect(CirclePlan.custom([const Seat.ai('A'), const Seat.human('H')], defaultProfile: easy).currentId, 'human_player_1',
          reason: 'the old rule names the first human by "human_player_1" whatever its place: the quirk is kept');
      expect(CirclePlan.custom([const Seat.ai('A', id: 'x'), const Seat.human('H', id: 'h')], defaultProfile: easy).currentId, 'h');
      expect(CirclePlan.custom([const Seat.ai('A')], defaultProfile: easy).currentId, 'ai_player_1');
      expect(CirclePlan.custom(const [], defaultProfile: easy).currentId, isNull);
      expect(CirclePlan.custom(const [], defaultProfile: easy, radius: 33).radius, 33);
    });

    test('ids of a seat without one come from its place', () {
      expect(PlayerIds.defaultFor(isAi: true, index: 0), 'ai_player_1');
      expect(PlayerIds.defaultFor(isAi: false, index: 2), 'human_player_3');
    });
  });

  group('placeSettlerCircle', () {
    GameState withPlayers(int n) {
      GameRng.seed(8);
      var s = GameState.empty();
      var p = s.playerManager;
      for (var i = 1; i <= n; i++) {
        p = p.addAIPlayer(name: 'P$i', id: 'p$i');
      }
      return s.copyWith(playerManager: p);
    }

    test('gives every player without a unit one settler, on grass, apart from the others', () {
      final s0 = withPlayers(4);
      final s = placeSettlerCircle(s0, s0.playerManager.playerIds, StartDistance.medium.radius, GameRng.misc);
      final settlers = s.units.where((u) => u.type == UnitType.settler).toList();
      expect(settlers.map((u) => u.ownerID), s0.playerManager.playerIds);
      for (final u in settlers) {
        expect(s.map.getTile(u.position).type, TileType.grass);
      }
      for (var i = 0; i < settlers.length; i++) {
        for (var j = i + 1; j < settlers.length; j++) {
          expect(settlers[i].position.manhattanDistance(settlers[j].position), greaterThanOrEqualTo(5));
        }
      }
    });

    test('leaves a player that has a unit alone, and an empty list as it was', () {
      final s0 = withPlayers(2);
      final s1 = placeSettlerCircle(s0, s0.playerManager.playerIds, 10, GameRng.misc);
      final again = placeSettlerCircle(s1, s1.playerManager.playerIds, 10, GameRng.misc);
      expect(again.units.length, s1.units.length);
      expect(identical(placeSettlerCircle(s0, const [], 10, Random(1)), s0), isTrue);
    });
  });

  group('giveStartingUnitsToAllPlayers (the backend puts a game together player by player)', () {
    ProviderContainer put(StartVia via, {bool withUnit = false}) {
      resetGlobals(seed: 9);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final ctl = c.read(gameControllerProvider);
      ctl.startNewGame();
      ctl.addHumanPlayer('H', playerId: 'h');
      ctl.addAIPlayer('A', playerId: 'a');
      ctl.addAIPlayer('B', playerId: 'b');
      c.read(gameStateProvider.notifier).setAiPlayerProfile('b', AiDifficulty.medium.profile);
      switch (via) {
        case StartVia.current:
          c.read(initGameForGuiServiceProvider).giveStartingUnitsToAllPlayers();
        case StartVia.legacy:
          c.read(legacyInitGameProvider).giveStartingUnitsToAllPlayers();
      }
      return c;
    }

    test('is what it was: settlers on the circle, the head start of a computer player', () {
      final old = startFingerprint(Game(put(StartVia.legacy), true));
      final now = startFingerprint(Game(put(StartVia.current), true));
      expect(now, old);
      final s = put(StartVia.current).read(gameStateProvider);
      expect(s.units.where((u) => u.ownerID == 'b' && u.type == UnitType.settler).length, 2, reason: 'medium: a second settler');
    });
  });

  group('a start that cannot be made', () {
    test('leaves the game that runs as it was (the old start had reset it and failed half-way)', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final init = c.read(initGameForGuiServiceProvider);
      GameRng.seed(2);
      expect(init.initSinglePlayerGame(setup: const GameSetup(levels: ['easy'])), isTrue);
      final before = c.read(gameStateProvider);
      expect(init.initCustomGame(playerConfigs: [PlayerConfig.human('A', playerId: 'dup'), PlayerConfig.human('B', playerId: 'dup')]), isFalse);
      expect(c.read(gameStateProvider), before);
    });

    test('a scenario set-up does not start through the façade', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(initGameForGuiServiceProvider).initSinglePlayerGame(setup: const GameSetup(scenario: 'europe')), isFalse);
    });
  });
}
