import 'package:flutter_city_frontend/services/store/access.dart';
import 'package:flutter_city_frontend/services/store/small_world.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

void main() {
  const free = Access(full: false), full = Access(full: true);
  const one = GameSetup(levels: ['easy']), two = GameSetup(levels: ['easy', 'easy']);
  setUpAll(Campaign.install);

  test('free are the missions of the first two chapters, and nothing else of the campaign', () {
    for (final (i, chapter) in Campaign.chapters.indexed) {
      expect(free.chapter(chapter.id), i < 2, reason: chapter.id);
      for (final mission in chapter.missions) {
        expect(free.mission(mission.id), i < 2, reason: mission.id);
        expect(full.mission(mission.id), isTrue);
      }
    }
    expect(free.mission('no_such_mission'), isFalse);
  });

  test('the free game is open on the small world against one rival', () {
    final small = SmallWorld.generate(7);
    expect(free.freeGame(one, small), isTrue);
    expect(free.freeGame(two, small), isFalse);
    expect(free.freeGame(one, small, endless: true), isFalse);
    expect(free.freeGame(one, null), isFalse, reason: 'the random world is endless');
    final own = MapShapes.generate(const MapRecipe(shape: MapShape.plains, seed: 7), name: 'My map');
    expect(free.freeGame(one, own), isFalse);
    expect(full.freeGame(two, null), isTrue);
    expect(free.scenarios || free.ownMaps, isFalse);
  });

  test('every small world can be played, closed and with two places', () {
    for (var seed = 1; seed <= 30; seed++) {
      final map = SmallWorld.generate(seed * 977);
      expect(MapCheck.isPlayable(map), isTrue, reason: 'seed $seed');
      expect(map.width, Access.smallWorldSide);
      expect(map.height, Access.smallWorldSide);
      expect(map.starts, hasLength(2));
    }
  });

  test('a saved game opens without the full version only if it could be started without it', () {
    GameState played(Scenario scenario) => ScenarioStart.build(scenario.resolve(const GameSetup()), worldSeed: 1).state;
    GameState freeOn(DrawnMap? drawn, {bool endless = false, GameSetup setup = one}) {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(initGameForGuiServiceProvider).initSinglePlayerGame(setup: setup, drawn: drawn, endless: endless), isTrue);
      return container.read(gameStateProvider);
    }

    final small = SmallWorld.generate(7);
    expect(free.savedGame(freeOn(small)), isTrue);
    expect(free.savedGame(freeOn(small, endless: true)), isFalse);
    expect(free.savedGame(freeOn(null)), isFalse, reason: 'the random world');
    expect(free.savedGame(freeOn(MapShapes.generate(const MapRecipe(shape: MapShape.plains, seed: 7), name: 'My map'))), isFalse);
    for (final (i, chapter) in Campaign.chapters.indexed) {
      final state = played(chapter.missions.first);
      expect(free.savedGame(state), i < 2, reason: chapter.id);
      expect(full.savedGame(state), isTrue);
    }
  });
}
