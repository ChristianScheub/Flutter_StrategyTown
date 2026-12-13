import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import '../tool/baseline_plan.dart';
import '../tool/player_spec.dart';

void main() {
  group('player spec', () {
    test('a level is its profile', () {
      expect(parsePlayerSpec('hard').neural, isTrue);
      expect(parsePlayerSpec('hardRules').neural, isFalse);
      expect(parsePlayerSpec('mediumEnhanced').handicap.isNone, isFalse);
    });

    test('style, noise and head start add to the level', () {
      final p = parsePlayerSpec('hardRules@skyAndSea~1.5+head');
      expect(p.fixedDoctrine, 'skyAndSea');
      expect(p.style, StyleMode.fixed);
      expect(p.noise, 1.5);
      expect(p.handicap.extraSettlers, AiLevels.headStartWithSight.extraSettlers);
    });

    test('a typo is an error, not another opponent', () {
      for (final bad in ['hardRule', 'hardRules@turtel', 'hardRules~x', '', 'hard+']) {
        expect(() => parsePlayerSpec(bad), throwsFormatException, reason: bad);
      }
    });
  });

  group('baseline plan', () {
    final jobs = plan(to: 12);

    test('every player of every job is known and ids are unique', () {
      for (final j in jobs) {
        j.seats.forEach(parsePlayerSpec);
        expect(j.seats[j.seat], j.subject);
      }
      expect(jobs.map((j) => j.id).toSet().length, jobs.length);
    });

    test('both subjects play the same map, seat and opponents', () {
      for (final a in jobs.where((j) => j.subject == adaptive && j.block != 'C')) {
        final b = jobs.singleWhere(
            (j) => j.subject == plain && j.block == a.block && j.cell == a.cell && j.index == a.index);
        expect((b.seed, b.distance, b.seat), (a.seed, a.distance, a.seat));
        expect([...b.seats]..removeAt(b.seat), [...a.seats]..removeAt(a.seat));
      }
    });

    test('one round of 100 has 2400 games', () {
      expect(plan().length, 2400);
    });

    test('a later round only adds new games', () {
      final first = plan(to: 3).map((j) => j.id).toSet();
      expect(plan(from: 3, to: 6).map((j) => j.id).toSet().intersection(first), isEmpty);
    });
  });

  test('scoring: winner first, else the standing', () {
    final won = {'winners': [1], 'standing': [0.0, 0.0]};
    expect(score(won, 1), 1);
    expect(score(won, 0), 0);
    final open = {'winners': <int>[], 'standing': [0.5, -0.1]};
    expect(score(open, 0), 1);
    expect(score(open, 1), 0.5);
  });
}
