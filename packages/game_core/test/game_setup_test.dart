import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';
import 'package:game_ai/internals.dart';

/// Starts a game with [setup] and returns the container and the settlers' positions.
(ProviderContainer, List<Position>) start(GameSetup setup, {int seed = 1}) {
  GameRng.seed(seed);
  final c = ProviderContainer();
  addTearDown(c.dispose);
  expect(c.read(initGameForGuiServiceProvider).initSinglePlayerGame(setup: setup), isTrue);
  final s = c.read(gameStateProvider);
  final settlers = s.units.where((u) => u.type == UnitType.settler).map((u) => u.position).toList();
  return (c, settlers);
}

double averagePairDistance(List<Position> ps) {
  var sum = 0, n = 0;
  for (var i = 0; i < ps.length; i++) {
    for (var j = i + 1; j < ps.length; j++) {
      sum += ps[i].manhattanDistance(ps[j]);
      n++;
    }
  }
  return sum / n;
}

void main() {
  CentralAi.install();
  group('game setup', () {
    test('up to eight opponents, each with a settler, and at least the minimum distance apart', () {
      final (c, settlers) = start(const GameSetup(levels: ['easy', 'veryEasy', 'easy', 'easy', 'veryEasy', 'easy', 'easy', 'veryEasy']));
      final s = c.read(gameStateProvider);
      expect(s.playerManager.playerIds.length, 9);
      expect(settlers.length, 9);
      for (var i = 0; i < settlers.length; i++) {
        for (var j = i + 1; j < settlers.length; j++) {
          expect(settlers[i].manhattanDistance(settlers[j]), greaterThanOrEqualTo(5));
        }
      }
    });

    test('every opponent plays on the level chosen for it', () {
      final (c, _) = start(const GameSetup(levels: ['easy', 'veryEasy', 'easy']));
      final ctl = c.read(gameControllerProvider);
      expect(ctl.aiDifficultyOf('ai_player_1'), 'easy');
      expect(ctl.aiDifficultyOf('ai_player_2'), 'veryEasy');
      expect(ctl.aiDifficultyOf('ai_player_3'), 'easy');
    });

    test('the levels are saved with the game and a loaded game plays on them', () {
      final (c, _) = start(const GameSetup(levels: ['veryEasy', 'easy', 'veryEasy']));
      final saved = c.read(gameStateProvider).toJson();
      expect(saved['aiLevels'], {'ai_player_1': 'veryEasy', 'ai_player_2': 'easy', 'ai_player_3': 'veryEasy'});

      // A fresh program: everybody starts on the default level until the game is loaded.
      final fresh = ProviderContainer();
      addTearDown(fresh.dispose);
      fresh.read(gameStateProvider.notifier).updateState(GameState.fromJson(saved));
      fresh.read(gameControllerProvider).endTurn();
      final ctl = fresh.read(gameControllerProvider);
      expect(ctl.aiDifficultyOf('ai_player_1'), 'veryEasy');
      expect(ctl.aiDifficultyOf('ai_player_2'), 'easy');
      expect(ctl.aiDifficultyOf('ai_player_3'), 'veryEasy');
    });

    test('Medium starts with two settlers and twice the resources, the others do not', () {
      final (c, settlers) = start(const GameSetup(levels: ['medium', 'easy']));
      final s = c.read(gameStateProvider);
      int settlersOf(String id) => s.units.where((u) => u.ownerID == id && u.type == UnitType.settler).length;
      expect(settlersOf('ai_player_1'), 2);
      expect(settlersOf('ai_player_2'), 1);
      expect(settlersOf('human_player_1'), 1);
      expect(settlers.length, 4);
      final normal = s.getPlayerResources('ai_player_2');
      final medium = s.getPlayerResources('ai_player_1');
      for (final t in ResourceType.values) {
        expect(medium.getAmount(t), normal.getAmount(t) * 2, reason: t.name);
      }
      expect(AiDifficulty.medium.profile.level, AiDifficulty.medium);
      expect(AiDifficulty.medium.profile.handicap.visionBonus, 0);
      expect(c.read(gameControllerProvider).aiDifficultyOf('ai_player_1'), 'medium');
    });

    test('Very hard sees one tile farther than Easy', () {
      final (c, _) = start(const GameSetup(levels: ['mediumEnhanced', 'easy']));
      final s = c.read(gameStateProvider);
      // The agent sets the sight of its player when it plays.
      c.read(gameControllerProvider).endTurn();
      final settler = s.units.firstWhere((u) => u.ownerID == 'ai_player_1');
      final spot = Position(x: settler.position.x + 13, y: settler.position.y);
      expect(AiView(s, 'ai_player_1').visible(spot), isTrue);
      expect(AiView(s, 'ai_player_2').visible(Position(x: s.units.firstWhere((u) => u.ownerID == 'ai_player_2').position.x + 13, y: s.units.firstWhere((u) => u.ownerID == 'ai_player_2').position.y)), isFalse);
    });

    test('a level that is not built yet is refused for one player', () {
      final (c, _) = start(const GameSetup());
      expect(c.read(gameControllerProvider).setAiDifficultyFor('ai_player_1', 'veryHard'), isFalse);
      expect(c.read(gameControllerProvider).setAiDifficultyFor('ai_player_1', 'veryEasy'), isTrue);
    });

    test('near, medium and far start distances really are further apart', () {
      double average(StartDistance d) {
        var total = 0.0;
        for (final seed in [1, 2, 3, 4]) {
          total += averagePairDistance(start(GameSetup(distance: d), seed: seed).$2);
        }
        return total / 4;
      }

      final near = average(StartDistance.near), medium = average(StartDistance.medium), far = average(StartDistance.far);
      expect(medium, greaterThan(near * 1.4));
      expect(far, greaterThan(medium * 1.4));
    });

    test('the setup survives JSON, and the number of opponents stays between 1 and 8', () {
      const setup = GameSetup(levels: ['easy', 'veryEasy'], distance: StartDistance.far);
      expect(GameSetup.fromJson(setup.toJson()), setup);
      expect(setup.withOpponents(20).opponents, 8);
      expect(setup.withOpponents(0).opponents, 1);
      expect(setup.withOpponents(3).levels, ['easy', 'veryEasy', 'veryEasy']);
    });
  });
  playstyleTests();
}

void playstyleTests() {
  group('playstyles of the opponents', () {
    test('a setup without styles lets every opponent choose, and old saved setups still load', () {
      const setup = GameSetup(levels: ['hardRules', 'easy']);
      expect(setup.styleOf(0), isNull);
      expect(setup.styleOf(1), isNull);
      final old = GameSetup.fromJson({'levels': ['medium', 'easy'], 'mapSize': 'small', 'distance': 'near'});
      expect(old.styles, isEmpty);
      expect(old.styleOf(0), isNull);
      expect(old.opponents, 2);
    });

    test('the styles go through JSON, keep their place and follow the number of opponents', () {
      final setup = const GameSetup(levels: ['medium', 'hardRules', 'easy']).copyWith(styles: ['rusher', null, 'turtle']);
      final again = GameSetup.fromJson(setup.toJson());
      expect(again, setup);
      expect(again.styleOf(0), 'rusher');
      expect(again.styleOf(1), isNull);
      expect(again.styleOf(2), 'turtle');
      final more = setup.withOpponents(5);
      expect(more.opponents, 5);
      expect(more.styleOf(0), 'rusher');
      expect(more.styleOf(3), isNull, reason: 'new opponents choose themselves');
      final fewer = setup.withOpponents(2);
      expect(fewer.styles, ['rusher', null]);
    });

    test('a fixed style reaches every rule level, but not the Adaptive AI', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      const setup = GameSetup(
        levels: ['hardRules', 'easy', 'mediumEnhanced', 'hard', 'medium'],
        styles: ['rusher', 'rusher', 'turtle', 'raider', null],
      );
      expect(c.read(initGameForGuiServiceProvider).initSinglePlayerGame(setup: setup), isTrue);
      final notifier = c.read(gameStateProvider.notifier);
      String? style(int i) => notifier.centralPlayers.profileOf(c.read(gameStateProvider), 'ai_player_$i').fixedDoctrine;
      expect(style(1), 'rusher', reason: 'Hard');
      expect(style(2), 'rusher', reason: 'Easy plays one style all game');
      expect(style(3), 'turtle', reason: 'Very hard');
      expect(style(4), isNull, reason: 'the Adaptive AI adapts by itself');
      expect(style(5), isNull, reason: 'Medium without a style chooses itself');
    });
  });
}
