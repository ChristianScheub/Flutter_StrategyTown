import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/neural/features.dart';
import 'package:game_core/src/agents/neural/legacy_techs.dart';
import 'package:game_core/src/agents/neural/observation.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:test/test.dart';

import '../tool/neural_golden.dart';

/// The network does not see the new technologies (arsenal concept, N-05, stage 3). The golden vectors (`features_golden_test`) hold legacy
/// content only; this is the other half: the same states with every technology beyond the 59 legacy ones **present** in a player's research.
///
/// What the network reads **about research** (the share of the 59 done, the era, the share of the era, the busy universities, the mastery,
/// the era of a rival) must not move at all, and the research part of the **own** score total is frozen with them (D-43: `empire[0]` and
/// the own total inside the ratio `empire[28]`; the other score reads, those of the rivals and the own trend, read the recorded history and
/// stay live, which this test cannot see because its states hold no history). The inputs that read the
/// **economy** move because the technologies do something in the game: a yield bonus raises the four incomes, the net food and the economy
/// part of the score (income over 5). That is intended (N-05); the sets below are the inputs that moved with the technologies of stage 3 (the
/// economy and science of era VI). A stage whose technologies move another input names it here with the reason, in its own pull request.

/// `Observation` index 10: the net food per round (`smart_logistics` eats less, `precision_agriculture` grows more) ...
const observationMoved = {10};

/// ... and the empire features 4 to 7, the four incomes (the yield bonuses), and 0 and 28, the score and the best rival against it (the economy
/// part of the score is the income over 5; its research part is frozen).
/// Index 24 is the log of actual army power. Modernisation changes the
/// attack and defence of the units on the board, independently of the research inputs.
const empireMoved = {0, 4, 5, 6, 7, 24, 28};

/// `Observation` index 11 (done / 59) and the research block of the empire features (the era, its share, the busy universities and the eight lines
/// of mastery: the indices 9 to 19).
const observationResearch = 11;
final empireResearch = [for (var i = 9; i <= 19; i++) i];

void main() {
  final newIds = [for (final t in TechTree.standard.technologies) if (!LegacyTechs.ids.contains(t.id)) t.id];

  test('the tree holds technologies beyond the 59 legacy ones, so the test has something to add', () {
    expect(newIds, isNotEmpty);
  });

  for (final name in const ['mid_r125', 'late_r300']) {
    test('$name: with every new technology present the research inputs of the network are the same', () {
      final state = loadSave(name);
      final me = state.activePlayerIds.first;
      final plus = state.copyWith(research: {
        ...state.research,
        me: state.researchOf(me).copyWith(completed: {...state.researchOf(me).completed, ...newIds}),
      });
      expect(plus.researchOf(me).completed.length, greaterThan(state.researchOf(me).completed.length));

      final before = Observation.encode(state, me, AiMemory(), AiPhase.grow), after = Observation.encode(plus, me, AiMemory(), AiPhase.grow);
      expect(after[observationResearch], before[observationResearch], reason: 'done / 59 counts the legacy technologies only');
      expect({for (var i = 0; i < before.length; i++) if (before[i] != after[i]) i}.difference(observationMoved), isEmpty,
          reason: 'an input of the observation moved that is not named in this test');

      final e0 = EmpireFeatures.encode(state, me), e1 = EmpireFeatures.encode(plus, me);
      for (final i in empireResearch) {
        expect(e1[i], e0[i], reason: 'empire[$i] is a research input');
      }
      expect({for (var i = 0; i < e0.length; i++) if (e0[i] != e1[i]) i}.difference(empireMoved), isEmpty,
          reason: 'an input of the empire features moved that is not named in this test');
      expect(e1[0], greaterThanOrEqualTo(e0[0]), reason: 'only the economy part of the score grows: the research part counts the legacy technologies and the legacy era (D-43)');

      // Isolate actual combat bonuses from the legacy research features. The
      // five strength inputs include the units' modified attack and defence.
      final military = state.copyWith(research: {
        ...state.research, me: state.researchOf(me).copyWith(completed: {
          ...state.researchOf(me).completed, 'reactive_armour', 'combined_arms', 'smart_munitions', 'naval_guidance',
        }),
      });
      expect(e1[24], EmpireFeatures.encode(military, me)[24]);
      for (final other in state.activePlayerIds.where((id) => id != me)) {
        for (final (viewer, rival) in [(other, me), (me, other)]) {
          final original = RivalFeatures.encode(state, viewer, rival, Sightings());
          final combat = RivalFeatures.encode(military, viewer, rival, Sightings());
          final actual = RivalFeatures.encode(plus, viewer, rival, Sightings());
          expect(actual.length, original.length);
          for (var i = 0; i < original.length; i++) {
            expect(actual[i], const {8, 9, 19, 20, 21}.contains(i) ? combat[i] : original[i],
                reason: '$rival seen by $viewer at input $i');
          }
        }
      }
    });
  }

  test('a player at the V to VI boundary of the legacy rule stands in era 5 for the network whatever the game says', () {
    final sets = thresholdSets();
    for (final name in const ['v_to_vi_below', 'v_to_vi_at', 'everything']) {
      final done = {...sets[name]!, ...newIds};
      expect(LegacyTechs.eraOf(done), 5, reason: name);
    }
    // The rules say otherwise: a player with everything of eras I to V stands in the last era, and the network never sees it.
    final state = loadSave('mid_r125');
    final me = state.activePlayerIds.first;
    final all = state.copyWith(research: {
      ...state.research,
      me: state.researchOf(me).copyWith(completed: {for (final t in TechTree.standard.technologies) if (t.era < EraRules.eras.last.number) t.id}),
    });
    expect(EraRules.eraOf(all, me), EraRules.eras.last.number);
    expect(EmpireFeatures.encode(all, me)[9], 5 / 5, reason: 'the era input of the network stays at its top');
  });
}
