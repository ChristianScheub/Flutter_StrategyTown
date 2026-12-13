import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/ai_threat.dart';
import 'package:game_core/src/agents/rule_based/tactics.dart';
import 'package:test/test.dart';

/// The dials of the computer levels (see AiLevels): each one switches exactly
/// its parts, and the reaction delays hold back the answers by their rounds.
void main() {
  group('reaction', () {
    test('a delay of 0 answers at once', () {
      final mem = AiMemory();
      expect(mem.held('attack', true, 10, 0), isTrue);
    });

    test('a delay of 2 answers in the third round the signal holds', () {
      final mem = AiMemory();
      expect(mem.held('attack', true, 10, 2), isFalse);
      expect(mem.held('attack', true, 11, 2), isFalse);
      expect(mem.held('attack', true, 12, 2), isTrue);
    });

    test('a break starts the count again', () {
      final mem = AiMemory();
      mem.held('attack', true, 10, 2);
      mem.held('attack', true, 11, 2);
      expect(mem.held('attack', false, 12, 2), isFalse);
      expect(mem.held('attack', true, 13, 2), isFalse);
      expect(mem.held('attack', true, 15, 2), isTrue);
    });

    test('signals are counted apart', () {
      final mem = AiMemory();
      mem.held('attack', true, 10, 1);
      expect(mem.held('defend', true, 11, 1), isFalse);
      expect(mem.held('attack', true, 11, 1), isTrue);
    });
  });

  group('the packages and steps of the dials', () {
    AiPlan planWith(AiProfile p) => AiPlan(
          phase: AiPhase.grow,
          posture: Posture.calm,
          threat: const ThreatAssessment(0, Posture.calm, false, ''),
          economyGate: true,
          farmsTarget: 0,
          lumberTarget: 0,
          minesTarget: 0,
          citiesTarget: 0,
          armyTarget: 0,
          barracksTarget: 0,
          foodReserve: 0,
          savingForBarracks: false,
          targetOwner: null,
          avoidTowers: false,
          wantsResearch: false,
          wantsExpansion: false,
          breachId: null,
          profile: p,
        );

    test('ambition switches its packages on whole, from their thresholds', () {
      final ladder = {
        AiLevels.veryEasy: (false, false),
        AiLevels.easy: (false, false),
        AiLevels.medium: (true, false),
        AiLevels.hard: (true, true),
      };
      ladder.forEach((profile, want) {
        final plan = planWith(profile);
        expect((plan.strategicArmy, plan.landGrab && plan.towerExtras), want, reason: '${profile.ambition}');
      });
    });

    test('coordination: gathered waves from Medium, every front only from Hard', () {
      expect(planWith(AiLevels.easy).gathers, isFalse);
      expect(planWith(AiLevels.medium).gathers, isTrue);
      expect(planWith(AiLevels.medium).allFronts, isFalse);
      expect(planWith(AiLevels.hard).allFronts, isTrue);
      expect(AiLevels.waveSize(Coordination.loose), lessThan(AiLevels.waveSize(Coordination.waves)));
    });

    test('tactics: plain for Very easy and Easy, focused fire for Medium, everything for Hard', () {
      expect(planWith(AiLevels.veryEasy).focusedFire, isFalse);
      expect(planWith(AiLevels.easy).focusedFire, isFalse);
      expect(planWith(AiLevels.medium).focusedFire, isTrue);
      expect(planWith(AiLevels.medium).fullTactics, isFalse);
      expect(planWith(AiLevels.hard).fullTactics, isTrue);
    });

    test('only full tactics reckon the order of turns', () {
      final s = GameState.empty();
      expect(Tactics(s, 'a', turnOrder: false).turnsOf('b'), 1);
    });

    test('ambition sets the attack eagerness; Hard keeps the old one', () {
      expect(AiLevels.hard.aggressiveness, closeTo(0.6, 1e-9));
      expect(AiLevels.veryEasy.aggressiveness, lessThan(AiLevels.easy.aggressiveness));
      expect(AiLevels.veryEasy.settlingFactor, lessThan(AiLevels.hard.settlingFactor));
    });
  });

  group('style', () {
    test('the plain profile takes its dials from outside (the network trains on it)', () {
      expect(AiProfile.balanced.style, StyleMode.neutral);
      expect(AiProfile.balanced.doctrines, isFalse);
      expect(AiLevels.veryEasy.doctrines, isTrue);
    });
  });
}
