import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/neural/hard_weights.dart';
import 'package:game_core/src/agents/neural/mlp.dart';
import 'package:game_core/src/agents/neural/neural_agent.dart';
import 'package:game_core/src/agents/rule_based/ai_difficulty.dart';
import 'package:game_core/src/agents/rule_based/ai_profile.dart';
import 'package:test/test.dart';

void main() {
  group('difficulty ladder', () {
    test('the offered levels run from Very easy to the Adaptive AI in this order', () {
      final offered = AiDifficulty.values.where((l) => l.available).toList();
      expect(offered, [
        AiDifficulty.veryEasy,
        AiDifficulty.easy,
        AiDifficulty.medium,
        AiDifficulty.hardRules,
        AiDifficulty.mediumEnhanced,
        AiDifficulty.hard,
      ]);
      expect(offered.map((l) => l.label), ['Very easy', 'Easy', 'Medium', 'Hard', 'Very hard', 'Adaptive AI']);
    });

    test('no level is lost and the saved names still work', () {
      for (final name in ['veryEasy', 'easy', 'medium', 'mediumEnhanced', 'mediumNext', 'hard', 'veryHard']) {
        expect(AiDifficulty.byName(name), isNotNull, reason: name);
      }
      expect(AiDifficulty.byName('hardRules'), AiDifficulty.hardRules);
      expect(AiDifficulty.mediumNext.available, isFalse);
      expect(AiDifficulty.veryHard.available, isFalse);
    });

    test('every level reads its dials from the one table in AiLevels', () {
      expect(AiDifficulty.veryEasy.profile.sameDials(AiLevels.veryEasy), isTrue);
      expect(AiDifficulty.easy.profile.sameDials(AiLevels.easy), isTrue);
      expect(AiDifficulty.medium.profile.sameDials(AiLevels.medium), isTrue);
      expect(AiDifficulty.hardRules.profile.sameDials(AiLevels.hard), isTrue);
      expect(AiDifficulty.mediumEnhanced.profile.sameDials(AiLevels.veryHard), isTrue);
      expect(AiDifficulty.hard.profile.sameDials(AiLevels.adaptive), isTrue);
    });

    test('the ladder: each level is quicker, more ambitious and better coordinated than the one below', () {
      final ladder = [AiLevels.veryEasy, AiLevels.easy, AiLevels.medium, AiLevels.hard];
      for (var i = 1; i < ladder.length; i++) {
        final lower = ladder[i - 1], upper = ladder[i];
        expect(upper.reactionChance, lessThanOrEqualTo(lower.reactionChance));
        expect(upper.reactionDefence, lessThanOrEqualTo(lower.reactionDefence));
        expect(upper.ambition, greaterThan(lower.ambition));
        expect(upper.coordination.index, greaterThan(lower.coordination.index));
        expect(upper.tactics.index, greaterThanOrEqualTo(lower.tactics.index));
      }
      expect(AiLevels.veryEasy.researches, isFalse);
      expect([AiLevels.easy, AiLevels.medium, AiLevels.hard].every((p) => p.researches), isTrue);
    });

    test('no level is ever slow to defend its cities', () {
      for (final level in AiDifficulty.values) {
        expect(level.profile.reactionDefence, lessThanOrEqualTo(1), reason: level.name);
      }
    });

    test('Very hard is Hard with the head start and its sight; Medium has the head start without sight', () {
      final hard = AiLevels.hard, veryHard = AiLevels.veryHard;
      expect(veryHard.copyWith(handicap: AiHandicap.none).sameDials(hard), isTrue);
      expect(veryHard.handicap.visionBonus, 1);
      expect(veryHard.handicap.extraSettlers, 1);
      expect(AiLevels.medium.handicap.visionBonus, 0);
      expect(AiLevels.medium.handicap.extraSettlers, 1);
      expect(AiLevels.medium.handicap.resourceFactor, 2);
      expect(hard.handicap.isNone, isTrue);
    });

    test('the Adaptive AI is Hard with the network on top', () {
      final expert = AiDifficulty.hard.profile, hard = AiDifficulty.hardRules.profile;
      expect(expert.neural, isTrue);
      expect(expert.copyWith(neural: false).sameDials(hard), isTrue);
      expect(expert.handicap.isNone, isTrue);
    });

    test('Very easy and Easy play one style all game; Hard adapts it', () {
      expect(AiLevels.veryEasy.style, StyleMode.fixed);
      expect(AiLevels.easy.style, StyleMode.fixed);
      expect(AiLevels.medium.style, StyleMode.fixed);
      expect(AiLevels.hard.style, StyleMode.adaptive);
    });

    test('every rule level can have a fixed playstyle, the Adaptive AI adapts by itself', () {
      final allowed = [for (final l in AiDifficulty.values) if (l.allowsPlaystyle) l];
      expect(allowed, [AiDifficulty.veryEasy, AiDifficulty.easy, AiDifficulty.medium, AiDifficulty.hardRules, AiDifficulty.mediumEnhanced]);
    });

    test('every level is found again from its profile', () {
      for (final level in AiDifficulty.values) {
        if (level == AiDifficulty.veryHard) continue; // a placeholder without a profile of its own
        expect(AiDifficulty.of(level.profile), level, reason: level.name);
      }
    });

    test('the built-in network fits the Adaptive AI level', () {
      expect(hardIsTrained, isTrue);
      expect(hardWeights.length, Mlp.paramCount(hardLayers));
      expect(AiDifficulty.hard.available, isTrue);
    });
  });
}
