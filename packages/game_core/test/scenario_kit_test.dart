// The first parts of the scenario kit (concept PR 3a): the scenario part of the game state, the saved play styles,
// AiSeat, the option functions, and `adoptGame`, which a loaded game enters through.
import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

import 'support/fingerprint.dart';
import 'support/games.dart';

GameState _roundTrip(GameState s) => GameState.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);

void main() {
  group('ScenarioState', () {
    test('is saved with sorted keys and only what is set', () {
      const bare = ScenarioState(id: 'europe_2020', regions: 'europe_modern');
      expect(bare.toJson(), {'id': 'europe_2020', 'regions': 'europe_modern'});
      const full = ScenarioState(id: 's', regions: 'r', factionOf: {'ai_2': 'FRA', 'ai_1': 'DEU'}, allianceLimit: 5);
      expect(jsonEncode(full.toJson()), '{"id":"s","regions":"r","factions":{"ai_1":"DEU","ai_2":"FRA"},"allianceLimit":5}');
      expect(ScenarioState.fromJson(jsonDecode(jsonEncode(full.toJson())) as Map<String, dynamic>), full);
    });

    test('is part of the game state: written only when set, loaded back, never lost by a copy', () {
      final free = startFree(setup: const GameSetup(levels: ['easy'])).live;
      expect(free.scenario, isNull);
      expect(free.toJson().containsKey('scenario'), isFalse);
      const sc = ScenarioState(id: 'x', regions: 'europe_modern', factionOf: {'human_player_1': 'DEU'});
      final withScenario = free.copyWith(scenario: sc);
      expect(withScenario.toJson()['scenario'], sc.toJson());
      expect(_roundTrip(withScenario).scenario, sc);
      expect(withScenario.copyWith(turn: 5).scenario, sc);
      expect(withScenario, isNot(free));
    });

    test('names the region layer of the game', () {
      final map = TileMap.fixed('europe', seed: 1);
      expect(GameState.empty().copyWith(map: map).regionLayer?.id, Maps.europeModern, reason: 'interim: from the map');
      final named = GameState.empty().copyWith(map: map, scenario: const ScenarioState(id: 'x', regions: Maps.europeModern));
      expect(named.regionLayer?.id, Maps.europeModern);
      expect(() => GameState.empty().copyWith(scenario: const ScenarioState(id: 'x', regions: 'nowhere')).regionLayer, throwsA(isA<MapNotLoadedError>()));
    });
  });

  group('AiSeat', () {
    test('resolves a level and a play style', () {
      expect(AiSeat.resolve('easy')?.fixedDoctrine, isNull);
      expect(AiSeat.resolve('easy', style: 'rusher')?.fixedDoctrine, 'rusher');
      expect(AiDifficulty.of(AiSeat.resolve('hardRules', style: 'turtle')!), AiDifficulty.hardRules);
    });

    test('gives no profile for a level that is unknown or not built', () {
      for (final name in [null, '', 'nonsense', 'mediumNext', 'veryHard']) {
        expect(AiSeat.resolve(name), isNull, reason: '$name');
        expect(AiSeat.resolve(name, style: 'rusher'), isNull);
      }
    });

    test('takes a play style only on the levels that play doctrines', () {
      for (final level in AiDifficulty.values) {
        final p = AiSeat.resolve(level.name, style: 'raider');
        if (p == null) continue;
        expect(p.fixedDoctrine, level.allowsPlaystyle ? 'raider' : isNull, reason: level.name);
        expect(AiSeat.allowsPlaystyle(level.name), level.allowsPlaystyle);
      }
      expect(AiSeat.allowsPlaystyle('nonsense'), isFalse);
    });

    test('reads the table of a game from its levels and styles', () {
      final s = GameState.empty().copyWith(aiLevels: {'a': 'medium', 'b': 'hardRules', 'c': 'nonsense'}, aiStyles: {'b': 'turtle', 'a': 'rusher'});
      final table = AiSeat.tableOf(s);
      expect(table.keys, unorderedEquals(['a', 'b']));
      expect(table['a']!.fixedDoctrine, 'rusher');
      expect(table['b']!.fixedDoctrine, 'turtle');
      expect(AiDifficulty.of(table['a']!), AiDifficulty.medium);
    });
  });

  group('the options of a set-up as pure functions', () {
    late GameState base;
    setUp(() => base = startFree().live);

    test('return the same state when nothing changes', () {
      expect(identical(SetupOptions.fogOfWar(base, false), base), isTrue);
      expect(identical(SetupOptions.cityGap(base, 0), base), isTrue);
      expect(identical(SetupOptions.diplomacyDeep(base, false), base), isTrue);
      expect(identical(SetupOptions.eventFrequency(base, EventFrequency.off), base), isTrue);
      expect(identical(SetupOptions.skyFrequency(base, EventFrequency.off), base), isTrue);
      expect(identical(SetupOptions.apply(base, const GameSetup()), base), isTrue);
    });

    test('change one thing each, and fog off forgets what was remembered', () {
      expect(SetupOptions.fogOfWar(base, true).fogOfWar, isTrue);
      expect(SetupOptions.cityGap(base, 9).cityGap, 9);
      expect(SetupOptions.diplomacyDeep(base, true).diplomacyDeep, isTrue);
      expect(SetupOptions.eventFrequency(base, EventFrequency.wild).eventFrequency, EventFrequency.wild);
      expect(SetupOptions.skyFrequency(base, EventFrequency.rare).skyFrequency, EventFrequency.rare);
      expect(SetupOptions.fogOfWar(SetupOptions.fogOfWar(base, true), false).fogMemory, isEmpty);
    });

    test('apply is the composition of the options, and the sky only strikes when events are on', () {
      const setup = GameSetup(fogOfWar: true, citySpacing: CitySpacing.wide, diplomacy: DiplomacyMode.deep, events: EventFrequency.normal, sky: EventFrequency.rare);
      final s = SetupOptions.apply(base, setup);
      expect((s.fogOfWar, s.cityGap, s.diplomacyDeep, s.eventFrequency, s.skyFrequency), (true, 12, true, EventFrequency.normal, EventFrequency.rare));
      final noEvents = SetupOptions.apply(base, setup.copyWith(events: EventFrequency.off));
      expect(noEvents.skyFrequency, EventFrequency.off);
    });

    test('the notifier\'s setters give the same state as the functions', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final n = c.read(gameStateProvider.notifier);
      n.updateState(base);
      n.setFogOfWar(true);
      n.setCityGap(9);
      n.setDiplomacyDeep(true);
      n.setEventFrequency(EventFrequency.wild);
      n.setSkyFrequency(EventFrequency.rare);
      var s = SetupOptions.fogOfWar(base, true);
      s = SetupOptions.cityGap(s, 9);
      s = SetupOptions.diplomacyDeep(s, true);
      s = SetupOptions.eventFrequency(s, EventFrequency.wild);
      s = SetupOptions.skyFrequency(s, EventFrequency.rare);
      expect(c.read(gameStateProvider), s);
      n.updateState(base);
      n.applySetupOptions(const GameSetup(fogOfWar: true, citySpacing: CitySpacing.normal));
      expect(c.read(gameStateProvider).cityGap, 9);
      expect(c.read(gameStateProvider).fogOfWar, isTrue);
    });
  });

  group('the saved play styles', () {
    test('a profile with a fixed style is noted in the state, one without removes it', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final n = c.read(gameStateProvider.notifier);
      n.updateState(startFree(setup: const GameSetup(levels: ['hardRules', 'easy'])).live);
      n.setAiPlayerProfile('ai_player_1', AiDifficulty.hardRules.profile.copyWith(fixedDoctrine: 'turtle'));
      expect(c.read(gameStateProvider).aiStyles, {'ai_player_1': 'turtle'});
      n.setAiPlayerProfile('ai_player_2', AiDifficulty.easy.profile.copyWith(fixedDoctrine: 'rusher'));
      expect(c.read(gameStateProvider).aiStyles, {'ai_player_1': 'turtle', 'ai_player_2': 'rusher'});
      n.setAiPlayerProfile('ai_player_1', AiDifficulty.hardRules.profile);
      expect(c.read(gameStateProvider).aiStyles, {'ai_player_2': 'rusher'});
      n.setAiProfile(AiDifficulty.medium.profile);
      expect(c.read(gameStateProvider).aiStyles, isEmpty);
    });

    test('a free start with chosen styles saves them, only for the levels that play doctrines', () {
      final s = startFree(setup: const GameSetup(levels: ['easy', 'hardRules', 'nonsense'], styles: ['rusher', 'turtle', 'raider'])).live;
      expect(s.aiStyles, {'ai_player_1': 'rusher', 'ai_player_2': 'turtle'});
      expect(jsonEncode(s.toJson()['aiStyles']), '{"ai_player_1":"rusher","ai_player_2":"turtle"}');
    });

    test('a start without styles writes no aiStyles: the JSON of a game is as it was', () {
      for (final g in [startFree(setup: const GameSetup(levels: ['easy', 'medium'])), startAiOnly(players: 3), startScenario()]) {
        expect(g.live.aiStyles, isEmpty);
        expect(g.live.toJson().containsKey('aiStyles'), isFalse);
      }
    });

    test('a loaded game keeps its play styles', () {
      final styled = startFree(setup: const GameSetup(levels: ['hardRules', 'medium'], styles: ['turtle', 'raider']), seed: 3);
      final saved = jsonDecode(jsonEncode(styled.live.toJson())) as Map<String, dynamic>;
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(gameStateProvider.notifier).loadGameState(GameState.fromJson(saved));
      final n = c.read(gameStateProvider.notifier);
      expect(n.aiProfileOf('ai_player_1').fixedDoctrine, 'turtle');
      expect(n.aiProfileOf('ai_player_2').fixedDoctrine, 'raider');
      expect(AiDifficulty.of(n.aiProfileOf('ai_player_1')), AiDifficulty.hardRules);
      expect(c.read(gameStateProvider).aiStyles, {'ai_player_1': 'turtle', 'ai_player_2': 'raider'});
    });
  });

  group('adoptGame', () {
    StartedGame started(GameState s, [Map<String, AiProfile> profiles = const {}]) => StartedGame(state: s, profiles: profiles);

    test('installs the state and the profiles exactly', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final n = c.read(gameStateProvider.notifier);
      final profile = AiDifficulty.hardRules.profile.copyWith(fixedDoctrine: 'turtle');
      // The state records what the profiles say (the two must not disagree).
      final game = AiSeat.recordIn(startFree(setup: const GameSetup(levels: ['easy', 'easy'])).live, {'ai_player_1': profile});
      n.adoptGame(started(game, {'ai_player_1': profile}));
      expect(c.read(gameStateProvider), game);
      expect(n.aiProfileOf('ai_player_1').fixedDoctrine, 'turtle');
      expect(AiDifficulty.of(n.aiProfileOf('ai_player_1')), AiDifficulty.hardRules);
      expect(n.aiProfileOf('ai_player_2'), n.aiProfile, reason: 'no profile of its own: the default');
    });

    test('clears the profiles of the game before and keeps the default profile', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final n = c.read(gameStateProvider.notifier);
      n.setAiPlayerProfile('ai_player_1', AiDifficulty.hardRules.profile.copyWith(fixedDoctrine: 'rusher'));
      c.read(gameControllerProvider).setAiDifficulty('medium'); // clears them and sets the default
      n.setAiPlayerProfile('ai_player_3', AiDifficulty.hardRules.profile);
      final defaultBefore = n.aiProfile;
      n.adoptGame(started(startFree().live));
      expect(n.aiProfileOf('ai_player_3'), defaultBefore, reason: 'the profile of the game before is gone');
      expect(n.aiProfile, defaultBefore, reason: 'the default stays');
    });

    test('does not touch aiLevels (the notifier\'s setAiProfile would rewrite them)', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final game = startFree(setup: const GameSetup(levels: ['medium', 'easy'])).live;
      c.read(gameStateProvider.notifier).adoptGame(started(game, {'ai_player_1': AiDifficulty.medium.profile}));
      expect(c.read(gameStateProvider).aiLevels, game.aiLevels);
      expect(c.read(gameStateProvider).aiLevels, {'ai_player_1': 'medium', 'ai_player_2': 'easy'});
    });

    test('raises the game generation, once per game', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final n = c.read(gameStateProvider.notifier);
      expect(c.read(gameGenerationProvider), 0);
      n.adoptGame(started(startFree().live));
      expect(c.read(gameGenerationProvider), 1);
      n.loadGameState(startFree(seed: 2).live);
      expect(c.read(gameGenerationProvider), 2);
      n.updateState(startFree(seed: 3).live);
      expect(c.read(gameGenerationProvider), 2, reason: 'a round or a command is not a new game');
    });

    test('drops the selection of the game before (it lives apart from the state, K-33)', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final n = c.read(gameStateProvider.notifier);
      final game = startFree().live;
      n.adoptGame(started(game));
      n.selectUnit(game.units.first.id);
      expect(c.read(selectionProvider).unitId, game.units.first.id);
      n.adoptGame(started(startFree(seed: 2).live));
      expect(c.read(selectionProvider), Selection.none);
    });

    test('gives the same profile table as the setters of a start (K-25)', () {
      const setup = GameSetup(levels: ['hardRules', 'medium', 'nonsense', 'mediumEnhanced'], styles: ['turtle', 'raider', 'rusher', null]);
      final viaSetters = startFree(setup: setup, seed: 6);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(gameStateProvider.notifier).adoptGame(started(viaSetters.live, AiSeat.tableOf(viaSetters.live)));
      final viaAdopt = Game(c, true);
      expect(profileTable(viaAdopt), profileTable(viaSetters));
    });

    test('emits the empty state first only when asked (the screens that guess a new game from the sequence)', () {
      for (final emitEmpty in [false, true]) {
        final c = ProviderContainer();
        addTearDown(c.dispose);
        final game = startFree().live;
        final seen = <int>[];
        c.listen(gameStateProvider, (_, s) => seen.add(s.playerManager.playerCount), fireImmediately: false);
        c.read(gameStateProvider.notifier).adoptGame(started(game), emitEmpty: emitEmpty);
        expect(seen, emitEmpty ? [0, game.playerManager.playerCount] : [game.playerManager.playerCount], reason: 'emitEmpty $emitEmpty');
      }
    });
  });

  group('loadGameState', () {
    test('plays the computer players on the levels the state records, whatever was set before', () {
      final saved = startFree(setup: const GameSetup(levels: ['medium', 'veryEasy']), seed: 5).live;
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final n = c.read(gameStateProvider.notifier);
      n.setAiPlayerProfile('ai_player_1', AiDifficulty.hardRules.profile.copyWith(fixedDoctrine: 'rusher'));
      n.loadGameState(_roundTrip(saved));
      expect(AiDifficulty.of(n.aiProfileOf('ai_player_1')), AiDifficulty.medium);
      expect(n.aiProfileOf('ai_player_1').fixedDoctrine, isNull, reason: 'the stale profile of the game before is gone');
      expect(AiDifficulty.of(n.aiProfileOf('ai_player_2')), AiDifficulty.veryEasy);
    });

    test('does not emit the empty state (as it never did): a loaded game is one change of state', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final seen = <int>[];
      c.listen(gameStateProvider, (_, s) => seen.add(s.playerManager.playerCount));
      final game = startFree().live;
      c.read(gameStateProvider.notifier).loadGameState(game);
      expect(seen, [game.playerManager.playerCount]);
    });

    test('a replay of a loaded game is exact (the load changes nothing about play)', () {
      final g = startFree(setup: const GameSetup(levels: ['easy', 'medium'], styles: ['balanced', 'rusher']), seed: 9);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(gameStateProvider.notifier).loadGameState(_roundTrip(g.live));
      final recorder = GameRecorder.start(c.read(gameStateProvider));
      for (var i = 0; i < 6; i++) {
        c.read(gameControllerProvider).endTurn();
      }
      recorder.stop();
      final r = GameRecorder.replay(recorder.toText());
      expect((r.rejected, r.mismatches), (0, 0));
    });
  });

  group('a recording of a game with play styles', () {
    test('replays exactly after a computer player\'s level is changed in the middle of the game', () {
      final g = startFree(setup: const GameSetup(levels: ['hardRules', 'medium'], styles: ['turtle', 'raider']), seed: 11);
      final recorder = GameRecorder.start(g.live);
      final ctl = g.container.read(gameControllerProvider);
      ctl.endTurn();
      ctl.setAiDifficultyFor('ai_player_1', 'easy'); // the style of this player is dropped
      ctl.endTurn();
      g.container.read(gameStateProvider.notifier).setAiPlayerProfile('ai_player_2', AiDifficulty.hardRules.profile.copyWith(fixedDoctrine: 'rusher'));
      ctl.endTurn();
      recorder.stop();
      expect(g.live.aiStyles, {'ai_player_2': 'rusher'});
      final r = GameRecorder.replay(recorder.toText());
      expect((r.rejected, r.mismatches), (0, 0));
      expect(r.state.aiStyles, g.live.aiStyles);
    });

    test('writes no styles into the levels line of a game that never had any (the recordings are as they were)', () {
      final g = startFree(setup: const GameSetup(levels: ['medium']), seed: 12);
      final recorder = GameRecorder.start(g.live);
      g.container.read(gameControllerProvider).setAiDifficultyFor('ai_player_1', 'easy');
      recorder.stop();
      expect(recorder.lines.where((l) => l.contains('"e":"levels"')).single, isNot(contains('styles')));
    });
  });

  test('the generation is raised after the state is set: a listener reads the new game', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final seen = <int>[];
    c.listen(gameGenerationProvider, (_, g) => seen.add(c.read(gameStateProvider).playerManager.playerCount));
    final game = startFree().live;
    c.read(gameStateProvider.notifier).adoptGame(StartedGame(state: game));
    expect(seen, [game.playerManager.playerCount]);
  });

  test('a styled start saves the styles in the game and the profile table agrees', () {
    const setup = GameSetup(levels: ['hardRules', 'medium'], styles: ['turtle', 'raider']);
    final first = startFree(setup: setup);
    final state = first.live;
    expect(state.aiStyles.keys, unorderedEquals(state.aiLevels.keys), reason: 'a style for every computer player');
    expect(state.aiStyles.values, everyElement(isNotEmpty));
    final a = startFingerprint(first);
    final b = startFingerprint(startFree(setup: setup));
    expect(b, a, reason: 'the same start gives the same game');
  });
}
