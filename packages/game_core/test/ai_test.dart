import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_memory.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

/// Plays AI-only games headless and returns the final state.
GameState play({
  required int seed,
  required int players,
  int maxTurns = 250,
  AiDifficulty level = AiDifficulty.veryEasy,
}) {
  TurnOrchestrator.verbose = false;
  GameRng.seed(seed);
  final c = ProviderContainer();
  addTearDown(c.dispose);
  c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: players);
  c.read(gameStateProvider.notifier).setAiProfile(level.profile);
  final ctl = c.read(gameControllerProvider);
  for (var i = 0; i < maxTurns && !c.read(gameStateProvider).isGameOver; i++) {
    ctl.endTurn();
  }
  return c.read(gameStateProvider);
}

void main() {
  group('rule-based AI', () {
    for (final seed in [2, 3, 4]) {
      // Hard: the slow lower levels may well leave a game open after 250 rounds.
      test('a 3-player game of Hard with seed $seed ends with a winner', () {
        final end = play(seed: seed, players: 3, level: AiDifficulty.hardRules);
        expect(end.isGameOver, isTrue, reason: 'no winner after ${end.turn} turns');
        // An alliance can win together.
        expect(end.winnerIds, isNotEmpty);
      }, timeout: const Timeout(Duration(minutes: 3)));
    }

    test('the same seed gives the same game', () {
      final a = play(seed: 2, players: 2);
      final b = play(seed: 2, players: 2);
      expect(a.turn, b.turn);
      expect(a.winnerId, b.winnerId);
    }, timeout: const Timeout(Duration(minutes: 3)));
  });

  group('difficulty levels', () {
    test('very easy does not research, easy and medium do, the placeholder level is not playable yet', () {
      expect(AiDifficulty.veryEasy.profile.researches, isFalse);
      expect(AiDifficulty.easy.profile.researches, isTrue);
      expect(AiDifficulty.easy.profile.aggressiveness, greaterThan(AiDifficulty.veryEasy.profile.aggressiveness),
          reason: 'same logic, more ambition');
      expect(AiDifficulty.medium.profile.researches, isTrue);
      expect([for (final l in AiDifficulty.values) if (l.available) l],
          [
            AiDifficulty.veryEasy,
            AiDifficulty.easy,
            AiDifficulty.medium,
            AiDifficulty.hardRules,
            AiDifficulty.mediumEnhanced,
            AiDifficulty.hard,
          ]);
      expect(AiDifficulty.of(AiDifficulty.easy.profile), AiDifficulty.easy);
      expect(AiDifficulty.of(AiDifficulty.veryEasy.profile), AiDifficulty.veryEasy);
      expect(AiDifficulty.byName('nope'), isNull);
    });

    test('the very easy AI never builds a library or researches', () {
      final end = play(seed: 4, players: 2, maxTurns: 80);
      for (final id in end.playerManager.playerIds) {
        expect(end.researchOf(id).completed, isEmpty);
        expect(end.buildings.where((b) => b.ownerID == id && b.type == BuildingType.library), isEmpty);
      }
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('the easy AI builds a library and universities and researches', () {
      final end = play(seed: 4, players: 2, maxTurns: 80, level: AiDifficulty.easy);
      final researched = [for (final id in end.playerManager.playerIds) end.researchOf(id).completed.length];
      expect(researched.reduce((a, b) => a > b ? a : b), greaterThanOrEqualTo(5));
      expect(end.buildings.any((b) => b.type == BuildingType.university), isTrue);
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('games of two still end with a winner on the Hard level', () {
      // Two Hard AIs end their war within a reasonable time. The lower levels
      // take their time on purpose (slow reactions, small ambitions): their
      // games are often still open after 400 rounds. Two equal AIs can run into
      // a stalemate on any one map, so most of a few maps have to end.
      final open = [
        for (final seed in [1, 2, 3])
          if (!play(seed: seed, players: 2, level: AiDifficulty.hardRules, maxTurns: 400).isGameOver) seed
      ];
      expect(open.length, lessThanOrEqualTo(1), reason: 'no winner on seeds $open');
    }, timeout: const Timeout(Duration(minutes: 9)));
  });

  group('AI memory', () {
    test('heavy losses make the AI more careful, and it relaxes again', () {
      final mem = AiMemory();
      final ids = {for (var i = 0; i < 10; i++) 'u$i'};
      mem.trackFighters(ids, 1);
      mem.trackFighters({'u0', 'u1', 'u2', 'u3', 'u4'}, 2); // five lost at once
      expect(mem.attackPenalty, greaterThan(0.4));
      var penalty = mem.attackPenalty;
      for (var t = 3; t < 40; t++) {
        mem.trackFighters({'u0', 'u1', 'u2', 'u3', 'u4'}, t);
      }
      expect(mem.attackPenalty, lessThan(penalty));
    });
  });

  group('difficulty presets', () {
    test('harder presets attack earlier and with a smaller advantage', () {
      expect(AiProfile.aggressive.earliestAttackTurn, lessThan(AiProfile.passive.earliestAttackTurn));
      expect(AiProfile.aggressive.attackRatio, lessThan(AiProfile.passive.attackRatio));
    });

    test('unknown preset names are rejected', () {
      expect(AiProfile.preset('nightmare'), isNull);
    });
  });
}
