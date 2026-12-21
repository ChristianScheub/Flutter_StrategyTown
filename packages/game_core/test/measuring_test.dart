import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import '../tool/baseline_plan.dart';
import '../tool/early_call.dart';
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

    test('^arsenal sets the arsenal skill of the level and nothing else', () {
      final plain = parsePlayerSpec('hardRules');
      expect(plain.arsenal, ArsenalSkill.advanced);
      expect(parsePlayerSpec('hardRules^none').arsenal, ArsenalSkill.none);
      expect(parsePlayerSpec('medium').arsenal, ArsenalSkill.basic);
      expect(parsePlayerSpec('medium^advanced').arsenal, ArsenalSkill.advanced);
      final p = parsePlayerSpec('hardRules@turtle~1.5+res^basic');
      expect(p.arsenal, ArsenalSkill.basic);
      expect(p.fixedDoctrine, 'turtle');
      expect(p.noise, 1.5);
      expect(p.handicap.resourceFactor, 2);
      final none = parsePlayerSpec('hardRules^none');
      expect(none.coordination, plain.coordination);
      expect(none.tactics, plain.tactics);
      expect(none.handicap.isNone, plain.handicap.isNone);
    });

    test('a typo is an error, not another opponent', () {
      for (final bad in ['hardRule', 'hardRules@turtel', 'hardRules~x', '', 'hard+', 'hardRules^', 'hardRules^expert', 'hardRules^NONE']) {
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

  group('early call', () {
    const two = [[0], [1]];

    test('a clear lead that lasts is called, not before', () {
      final call = EarlyCall(from: 400, hold: 150);
      for (var t = 0; t < 400; t += 5) {
        expect(call.look(t, [20, 2], [900, 50], two), isNull, reason: 'round $t');
      }
      expect(call.look(400, [20, 2], [900, 50], two), [0]);
    });

    test('a break in the lead starts the count again', () {
      final call = EarlyCall(from: 100, hold: 100);
      call.look(500, [20, 2], [900, 50], two);
      call.look(550, [20, 8], [900, 500], two);
      expect(call.look(600, [20, 2], [900, 50], two), isNull);
      expect(call.look(699, [20, 2], [900, 50], two), isNull);
      expect(call.look(700, [20, 2], [900, 50], two), [0]);
    });

    test('cities alone are not enough, and allies count together', () {
      final call = EarlyCall(from: 0, hold: 0);
      expect(call.look(10, [20, 2], [100, 900], two), isNull);
      expect(call.look(20, [10, 10, 2], [500, 500, 40], [[0, 1], [1, 0], [2]]), [0, 1]);
    });
  });
}
