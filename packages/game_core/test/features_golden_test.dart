import 'dart:convert';
import 'dart:io';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/neural/features.dart';
import 'package:game_core/src/agents/neural/legacy_techs.dart';
import 'package:game_core/src/agents/neural/observation.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:test/test.dart';

import '../tool/neural_golden.dart';

/// The frozen neural inputs (arsenal concept, N-05, stage 0 PR 0.2).
///
/// `test/fixtures/neural_golden.json` holds the input vectors of fixed states that hold legacy content only, as the
/// game computed them **before** the inputs were frozen (see `tool/neural_golden.dart`). It is never regenerated: a
/// failing comparison means that a frozen rule moved and the change is wrong (section 16 of the concept). The test
/// stays valid in every later stage because the states are the benchmark saves and research sets made of the 59
/// legacy technology ids, and because the inputs ignore everything that arrives later.

/// The first difference between [expected] and [actual], as a path (null: none).
String? firstDifference(Object? expected, Object? actual, [String path = '']) {
  if (expected is Map && actual is Map) {
    if (!(expected.keys.toSet().containsAll(actual.keys) && actual.keys.toSet().containsAll(expected.keys))) {
      return '$path: keys ${expected.keys} against ${actual.keys}';
    }
    for (final k in expected.keys) {
      final d = firstDifference(expected[k], actual[k], '$path/$k');
      if (d != null) return d;
    }
    return null;
  }
  if (expected is List && actual is List) {
    if (expected.length != actual.length) return '$path: ${expected.length} numbers against ${actual.length}';
    for (var i = 0; i < expected.length; i++) {
      final d = firstDifference(expected[i], actual[i], '$path[$i]');
      if (d != null) return d;
    }
    return null;
  }
  return expected == actual ? null : '$path: stored $expected, now $actual';
}

void main() {
  group('the neural inputs are frozen', () {
    test('the vectors of the fixed states equal the golden vectors', () {
      final stored = jsonDecode(File('test/fixtures/neural_golden.json').readAsStringSync());
      final now = jsonDecode(jsonEncode(neuralGolden()));
      // Two inputs read the diplomacy and changed when the Classic / Deep switch was removed: "deep diplomacy on" (the last of
      // the empire block) is 1 in every game, and the opinion a rival holds of me (rival input 32) is worked out in every game.
      // The golden states were classic (0 in both); the file itself stays as it was recorded.
      const flag = 39, opinion = 32;
      var switched = 0;
      for (final state in (stored as Map).entries) {
        for (final player in (state.value as Map).entries) {
          final was = player.value as Map;
          // Not every golden state holds every block of every player.
          final current = (now as Map)[state.key][player.key] as Map;
          if (was['empire'] is List) {
            expect(was['empire'][flag], 0);
            was['empire'][flag] = 1.0;
            switched++;
          }
          for (final rival in ((was['rivals'] ?? const {}) as Map).entries) {
            expect(rival.value[opinion], 0);
            // Now what the rival really thinks: the situation alone in these states, never more than a small value.
            expect((current['rivals'][rival.key][opinion] as num).abs(), lessThanOrEqualTo(0.3));
            current['rivals'][rival.key][opinion] = rival.value[opinion];
          }
        }
      }
      expect(switched, greaterThan(0));
      expect(firstDifference(stored, now), isNull);
    });

    test('the golden states include one exactly at each era threshold and the V to VI boundary', () {
      final sets = thresholdSets();
      expect(sets.keys, containsAll([
        'era2_below', 'era2_at', 'era3_below', 'era3_at', 'era4_below', 'era4_at', 'era5_below', 'era5_at',
        'v_to_vi_below', 'v_to_vi_at',
      ]));
      // 7 of the 11 technologies of era V with `radar` (all of the eras below): the boundary of era VI.
      final vi = sets['v_to_vi_at']!;
      expect(LegacyTechs.doneInEra(vi, 5), 7);
      expect(vi, contains('radar'));
      expect(LegacyTechs.byEra[4], hasLength(11));
    });

    test('the era of the legacy rule: the thresholds 8, 9, 7 and 7 open eras II to V, the result is at most 5', () {
      final expected = <String, int>{
        'none': 1,
        'era2_below': 1,
        'era2_at': 2,
        'era3_below': 2,
        'era3_at': 3,
        'era4_below': 3,
        'era4_at': 4,
        'era5_below': 4,
        'era5_at': 5,
        'v_to_vi_below': 5,
        'v_to_vi_at': 5,
        'everything': 5,
      };
      final sets = thresholdSets();
      expected.forEach((name, era) => expect(LegacyTechs.eraOf(sets[name]!), era, reason: name));
      expect(LegacyTechs.thresholds, [8, 9, 7, 7]);
      // The key technology is needed as well as the count.
      final noKey = {...sets['era2_at']!}..remove('bronze_weapons');
      noKey.add('masonry'); // still 8 technologies of era I, but the key is missing
      expect(LegacyTechs.doneInEra(noKey, 1), 8);
      expect(LegacyTechs.eraOf(noKey), 1);
      // An era VI never shows: everything done and more is still era 5.
      expect(LegacyTechs.eraOf({...LegacyTechs.ids, 'some_future_technology'}), 5);
    });

    test('the 59 ids are the first 59 technologies of the tree, by era 12, 14, 11, 11 and 11', () {
      final tree = TechTree.standard.technologies;
      expect(LegacyTechs.count, 59);
      expect(LegacyTechs.ids, hasLength(59));
      expect(tree.length, greaterThanOrEqualTo(59));
      // Technologies added later are appended at the end of the tree (EraPresets.techsFor picks in tree order).
      expect({for (final t in tree.take(59)) t.id}, LegacyTechs.ids);
      for (var era = 1; era <= 5; era++) {
        expect([for (final t in tree.take(59)) if (t.era == era) t.id], LegacyTechs.byEra[era - 1], reason: 'era $era');
      }
      expect([for (final e in LegacyTechs.byEra) e.length], [12, 14, 11, 11, 11]);
      for (var era = 1; era <= 4; era++) {
        expect(LegacyTechs.keys[era - 1], TechTree.eraKeys[era], reason: 'key of era $era');
        expect(LegacyTechs.byEra[era - 1], contains(LegacyTechs.keys[era - 1]));
        expect(LegacyTechs.thresholds[era - 1], (LegacyTechs.byEra[era - 1].length * 0.6).ceil(), reason: 'era $era');
      }
    });

    test('technologies that are not legacy ones change no input', () {
      final mid = loadSave('mid_r125');
      final me = mid.activePlayerIds.first;
      final other = mid.activePlayerIds.skip(1).first;
      final research = mid.researchOf(me);
      final more = mid.copyWith(research: {
        ...mid.research,
        me: research.copyWith(completed: {...research.completed, 'future_one', 'future_two', 'future_three'}),
        other: mid.researchOf(other).copyWith(completed: {...mid.researchOf(other).completed, 'future_one', 'future_four'}),
      });
      final sightings = Sightings();
      expect(Observation.encode(more, me, AiMemory(), AiPhase.grow), Observation.encode(mid, me, AiMemory(), AiPhase.grow));
      // Two numbers of the empire features read the own score (the first, and the gap to the best rival at the end of
      // the trend block), and the score counts every technology (intended, N-05); every other number ignores the
      // technologies that are not legacy ones.
      List<double> withoutScore(List<double> v) => [for (var i = 0; i < v.length; i++) if (i != 0 && i != 28) v[i]];
      expect(withoutScore(EmpireFeatures.encode(more, me)), withoutScore(EmpireFeatures.encode(mid, me)));
      for (final rival in mid.activePlayerIds.where((id) => id != me)) {
        expect(RivalFeatures.encode(more, me, rival, sightings), RivalFeatures.encode(mid, me, rival, sightings), reason: rival);
        expect(RivalFeatures.encode(more, rival, me, sightings), RivalFeatures.encode(mid, rival, me, sightings), reason: rival);
      }
    });

    test('the counts of the legacy rule ignore ids that are not legacy ones', () {
      expect(LegacyTechs.doneCount({...LegacyTechs.byEra[0], 'x', 'y'}), 12);
      expect(LegacyTechs.missingIn({'tools', 'x', 'y'}, {}), 1);
      expect(LegacyTechs.missingIn({'tools', 'x'}, {'tools'}), 0);
    });
  });
}
