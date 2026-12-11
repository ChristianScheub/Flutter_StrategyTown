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

    test('Very easy, Easy and Medium play exactly as before', () {
      final veryEasy = AiDifficulty.veryEasy.profile, easy = AiDifficulty.easy.profile, medium = AiDifficulty.medium.profile;
      expect(veryEasy.researches, isFalse);
      expect(veryEasy.advanced, isFalse);
      expect(veryEasy.neural, isFalse);
      expect(veryEasy.handicap.isNone, isTrue);
      expect(easy.researches, isTrue);
      expect(easy.diplomacy, DiplomacyLevel.full);
      expect(easy.advanced, isFalse);
      expect(easy.handicap.isNone, isTrue);
      expect(medium.researches, isTrue);
      expect(medium.diplomacy, DiplomacyLevel.smart);
      expect(medium.doctrines, isTrue);
      expect(medium.advanced, isFalse);
      expect(medium.neural, isFalse);
      expect(medium.handicap, AiDifficulty.mediumHandicap);
    });

    test('Hard is the improved logic without the head start, Very hard has the head start', () {
      final hard = AiDifficulty.hardRules.profile, veryHard = AiDifficulty.mediumEnhanced.profile;
      expect(hard.advanced, isTrue);
      expect(hard.neural, isFalse);
      expect(hard.handicap.isNone, isTrue);
      expect(veryHard.advanced, isTrue);
      expect(veryHard.neural, isFalse);
      expect(veryHard.handicap, AiDifficulty.mediumHandicap);
    });

    test('the Adaptive AI is the same improved logic with the network on top', () {
      final expert = AiDifficulty.hard.profile, hard = AiDifficulty.hardRules.profile;
      expect(expert.neural, isTrue);
      expect(expert.advanced, hard.advanced);
      expect(expert.doctrines, hard.doctrines);
      expect(expert.diplomacy, hard.diplomacy);
      expect(expert.handicap.isNone, isTrue);
    });

    test('only Medium, Hard and Very hard can have a fixed playstyle', () {
      final allowed = [for (final l in AiDifficulty.values) if (l.allowsPlaystyle) l];
      expect(allowed, [AiDifficulty.medium, AiDifficulty.hardRules, AiDifficulty.mediumEnhanced]);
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
