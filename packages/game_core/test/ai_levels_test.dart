import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// The arsenal skill of every level (arsenal concept, 6.5, stage 0, PR 0.4, D-27): one dial per level, and nothing reads it
/// yet. Very easy and Easy `none`, Medium `basic`, Hard and Very hard `advanced`; the Adaptive AI and the development level
/// `hardNext` copy Hard's row.
void main() {
  group('ArsenalSkill of the levels', () {
    test('every level of the game has its value', () {
      expect(AiLevels.veryEasy.arsenal, ArsenalSkill.none);
      expect(AiLevels.easy.arsenal, ArsenalSkill.none);
      expect(AiLevels.medium.arsenal, ArsenalSkill.basic);
      expect(AiLevels.hard.arsenal, ArsenalSkill.advanced);
      expect(AiLevels.veryHard.arsenal, ArsenalSkill.advanced);
      expect(AiLevels.adaptive.arsenal, ArsenalSkill.advanced);
      expect(AiLevels.hardNext.arsenal, ArsenalSkill.advanced);
    });

    test('the Adaptive AI and hardNext copy the row of Hard', () {
      expect(AiLevels.adaptive.arsenal, AiLevels.hard.arsenal);
      expect(AiLevels.hardNext.arsenal, AiLevels.hard.arsenal);
    });

    test('by the names of the game: Very easy and Easy none, Medium basic, Hard, Very hard and the Adaptive AI advanced', () {
      const expected = {
        AiDifficulty.veryEasy: ArsenalSkill.none,
        AiDifficulty.easy: ArsenalSkill.none,
        AiDifficulty.medium: ArsenalSkill.basic,
        AiDifficulty.hardRules: ArsenalSkill.advanced, // shown as "Hard"
        AiDifficulty.mediumEnhanced: ArsenalSkill.advanced, // shown as "Very hard"
        AiDifficulty.hard: ArsenalSkill.advanced, // shown as "Adaptive AI"
        AiDifficulty.mediumNext: ArsenalSkill.advanced, // the development version of Hard
        AiDifficulty.veryHard: ArsenalSkill.advanced, // "Master", not offered
      };
      expect(expected.keys.toSet(), AiDifficulty.values.toSet(), reason: 'every level is pinned');
      expected.forEach((level, skill) => expect(level.profile.arsenal, skill, reason: level.name));
    });

    test('the stealth wishes of the skill (stage 2, 6.5): only advanced crosses covertly, basic and advanced want detectors', () {
      expect([for (final s in ArsenalSkill.values) s.crossesCovertly], [false, false, true]);
      expect([for (final s in ArsenalSkill.values) s.wantsDetectors], [false, true, true]);
    });

    test('the plain constructor and the knob presets play without it', () {
      expect(const AiProfile(aggressiveness: 0.5, caution: 0.5).arsenal, ArsenalSkill.none);
      expect(AiProfile.passive.arsenal, ArsenalSkill.none);
      expect(AiProfile.balanced.arsenal, ArsenalSkill.none);
      expect(AiProfile.aggressive.arsenal, ArsenalSkill.none);
    });
  });

  group('the dial in copyWith and sameDials', () {
    test('copyWith keeps it and changes it', () {
      expect(AiLevels.medium.copyWith(neural: true).arsenal, ArsenalSkill.basic);
      expect(AiLevels.medium.copyWith(arsenal: ArsenalSkill.advanced).arsenal, ArsenalSkill.advanced);
      expect(AiLevels.hard.copyWith(arsenal: ArsenalSkill.none).arsenal, ArsenalSkill.none);
    });

    test('two profiles with another arsenal skill do not have the same dials', () {
      expect(AiLevels.medium.sameDials(AiLevels.medium.copyWith()), isTrue);
      expect(AiLevels.medium.sameDials(AiLevels.medium.copyWith(arsenal: ArsenalSkill.none)), isFalse);
    });

    test('every level is still found by its dials (AiDifficulty.of)', () {
      for (final level in AiDifficulty.values.where((l) => l != AiDifficulty.veryHard)) {
        expect(AiDifficulty.of(level.profile), level, reason: level.name);
      }
    });
  });

  test('the skills are ordered', () {
    expect(ArsenalSkill.values, [ArsenalSkill.none, ArsenalSkill.basic, ArsenalSkill.advanced]);
    expect(ArsenalSkill.advanced.atLeast(ArsenalSkill.basic), isTrue);
    expect(ArsenalSkill.basic.atLeast(ArsenalSkill.advanced), isFalse);
    expect(ArsenalSkill.none.atLeast(ArsenalSkill.none), isTrue);
  });

  test('the counter weight of a skill (stage 1: the unit picker and the strength comparisons): 0, 0.5 and 1.0', () {
    expect([for (final s in ArsenalSkill.values) s.counterWeight], [0.0, 0.5, 1.0]);
    expect([for (final l in AiDifficulty.values) if (l.available) l.profile.arsenal.counterWeight], [0.0, 0.0, 0.5, 1.0, 1.0, 1.0]);
  });

  test('the cyber getters (stage 4): the hack at advanced only, the guard of the research from basic', () {
    expect([for (final s in ArsenalSkill.values) s.hacks], [false, false, true]);
    expect([for (final s in ArsenalSkill.values) s.guardsResearch], [false, true, true]);
    expect([for (final l in AiDifficulty.values) if (l.available) l.profile.arsenal.hacks], [false, false, false, true, true, true]);
  });
}
