import 'dart:convert';
import 'dart:io';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import '../tool/counter_matrix.dart';
import '../tool/counter_matrix_checks.dart';
import '../tool/counter_matrix_passes.dart';
import '../tool/counter_matrix_report.dart';

/// The passes of `tool/counter_matrix.dart` (arsenal concept, stage 1, PR 1.0): hand-computed cases of the engagement pass and
/// the reach pass, the factor table that the tool reads, and the shape of the report.

/// No factor of any kind: what a fight is without the counter table (the empty table end of the cases below).
double flat(UnitSpec attacker, UnitSpec defender) => 1.0;

UnitRow row(UnitType t) => unitRows(only: {t.name}).single;

void main() {
  group('the engagement pass', () {
    test('two stacks of one type with no factor have equal force, hand-computed: a tank does round(24 x (1 - 12 x 0.05)) = 10 damage to 160 health', () {
      final tank = row(UnitType.tank);
      expect(strikeDamage(tank, tank, flat), 10);
      // The side that strikes first needs 16 strikes and takes 15 of the other side's: it keeps 160 - 150 = 10 health, the loser is gone.
      final first = engagementFight(tank, 1, tank, 1, aFirst: true, matchup: flat);
      expect((first.forceA, first.forceB), (10 / 160, 0.0));
      final second = engagementFight(tank, 1, tank, 1, aFirst: false, matchup: flat);
      expect((second.forceA, second.forceB), (0.0, 10 / 160));
      // Both starting orders averaged: the same force on both sides, no margin.
      final mean = Outcome.mean(first, second);
      expect(mean.forceA, mean.forceB);
      expect(mean.forceA, 10 / 160 / 2);
      expect(mean.margin, 0);
    });

    test('two stacks of three tanks: the side that strikes first wins, and the other order mirrors it', () {
      final tank = row(UnitType.tank);
      // 3 x 10 damage a round on 160-health tanks: 16 rounds for the first, the stacks share the damage by the lowest health first.
      final fight = engagementFight(tank, 3, tank, 3, aFirst: true, matchup: flat);
      expect(fight.forceA, greaterThan(fight.forceB));
      expect(fight.forceB, 0.0);
      final other = engagementFight(tank, 3, tank, 3, aFirst: false, matchup: flat);
      expect(other.forceA, fight.forceB);
      expect(other.forceB, fight.forceA);
    });

    test('a stack is as large as the budget buys, at least one unit', () {
      expect(stackSize(row(UnitType.tank), 3600), 10);
      expect(stackSize(row(UnitType.tank), 100), 1);
      expect(stackSize(row(UnitType.rider), 6000), 57);
    });

    test('a strike goes through the stack like CombatSystem.stackHits: the lowest health first, a fallen unit passes the rest on', () {
      final musketeer = row(UnitType.musketeer), rider = row(UnitType.rider);
      // round(14 x (1 - 2 x 0.05)) = round(12.6) = 13 damage to a rider with 50 health.
      expect(strikeDamage(musketeer, rider, flat), 13);
      final stack = Stack(rider, 3)..health[1] = 10; // the second rider has 10 left
      strike(musketeer, stack, flat);
      // 13 damage: it takes the rider with 10 health (shot share left 1 - 10/13), the rest, round(13 x 3/13) = 3, hits the next one.
      expect(stack.health, [47, 50]);
    });

    test('aircraft can be hit only by a unit that shoots at the sky: a tank cannot hit a fighter, a flak cruiser can', () {
      expect(canHit(row(UnitType.tank), row(UnitType.fighter)), isFalse);
      expect(canHit(row(UnitType.fighter), row(UnitType.tank)), isTrue);
      expect(canHit(row(UnitType.flakCruiser), row(UnitType.fighter)), isTrue);
      final result = engagement(row(UnitType.tank), row(UnitType.fighter));
      expect(result.forceA, 0.0);
      expect(result.forceB, 1.0, reason: 'the fighter is never hurt');
      expect(isEngagement(row(UnitType.tank), row(UnitType.fighter)), isFalse, reason: 'one side cannot hit: no fight for check (b)');
    });
  });

  group('the reach pass', () {
    test('a stack whose range exceeds the other\'s reach strikes first and takes no damage (20 archers against 1 ram)', () {
      final archer = row(UnitType.archer), ram = row(UnitType.ram);
      // The archer has range 3, 4 actions (reach 3 x 1 + 3 = 6); the ram range 1, 2 actions (reach 1 x 1 + 1 = 2): the ram cannot reach.
      expect((reachOf(archer), reachOf(ram)), (6, 2));
      // round(12 x (1 - 3 x 0.05)) = round(10.2) = 10 damage: 12 strikes fell the ram (120 health), 20 archers strike in one volley.
      expect(strikeDamage(archer, ram, flat), 10);
      for (final first in [true, false]) {
        final fight = reachFight(archer, 20, ram, 1, aFirst: first, matchup: flat);
        expect(fight.forceA, 1.0, reason: 'aFirst $first: no archer is hurt');
        expect(fight.forceB, 0.0);
        expect(fight.unansweredA, 1, reason: 'one volley, which the ram never answers');
        expect(fight.unansweredB, 0);
      }
    });

    test('reachOf is (actions - 1) x stride + range for a land unit, and a boat or an aircraft has stride 1', () {
      final tank = row(UnitType.tank), archer = row(UnitType.archer), warship = row(UnitType.warship), fighter = row(UnitType.fighter);
      expect((reachOf(tank), reachOf(tank, stride: 2)), (3, 5)); // 3 actions, range 1
      expect((reachOf(archer), reachOf(archer, stride: 2)), (6, 9)); // 4 actions, range 3
      expect((reachOf(warship), reachOf(warship, stride: 2)), (6, 6)); // 4 actions, range 3, no stride on water
      expect((reachOf(fighter), reachOf(fighter, stride: 2)), (7, 7)); // 7 actions, range 1: 6 + 1
    });

    test('the stacks start one tile farther apart than the larger reach, and the stride-2 run starts where the formula puts it', () {
      final tank = row(UnitType.tank), archer = row(UnitType.archer), warship = row(UnitType.warship);
      expect(startDistance(tank, archer), 7); // max(3, 6) + 1
      expect(startDistance(tank, archer, stride: 2), 10); // max(5, 9) + 1
      expect(startDistance(tank, warship, stride: 2), 7); // max(5, 6) + 1: the ship does not stride
      expect(startDistance(archer, tank), startDistance(tank, archer), reason: 'symmetric');
    });

    test('nobody strikes in the first move: a stack starts out of every reach', () {
      final tank = row(UnitType.tank);
      // Two tanks start 4 tiles apart (reach 3): the first walks all its 3 actions to 1 tile, the second strikes first.
      final fight = reachFight(tank, 1, tank, 1, aFirst: true, matchup: flat);
      expect(fight.forceA, lessThan(fight.forceB), reason: 'the stack that did not move first struck first');
      expect(fight.unansweredB, 1);
    });
  });

  group('the factor table that the tool reads', () {
    test('is the matchup of the counter table: the domain factor times the role factor, at most 2.5, for every one of the 31 x 31 pairs', () {
      var pairs = 0;
      for (final a in UnitType.values.take(31)) {
        for (final d in UnitType.values.take(31)) {
          final attacker = UnitSpecs.of(a), defender = UnitSpecs.of(d);
          final product = (attacker.strongAgainst[defender.domain] ?? 1.0) * CounterTable.factor(attacker.role, defender.role);
          expect(tableMatchup(attacker, defender), product > 2.5 ? 2.5 : product, reason: '${a.name} against ${d.name}');
          pairs++;
        }
      }
      expect(pairs, 31 * 31);
    });

    test('a strike is the raw damage, rounded, times the matchup, rounded: 16 for a tank on a musketeer without a factor, round(16 x 1.3) = 21 with the 1.3 of armour on ranged', () {
      final tank = row(UnitType.tank), musketeer = row(UnitType.musketeer);
      expect(strikeDamage(tank, musketeer, flat), 16);
      expect(strikeDamage(tank, musketeer), 21);
    });
  });

  group('the checks and the report', () {
    test('check (a): a relation holds when the counter side keeps 60 % of its force on average, and is vacuous without a pair of unit types', () {
      final tank = row(UnitType.tank), musketeer = row(UnitType.musketeer);
      // A factor of 3 for the tank against the ranged role makes the tank a counter; no factor makes the musketeer win nothing.
      double tankFavoured(UnitSpec a, UnitSpec d) => a.role == CombatRole.armour ? 3.0 : 1.0;
      final strong = relationChecks([tank, musketeer], (a, b) => engagement(a, b, matchup: tankFavoured),
          relations: [(CombatRole.armour, CombatRole.ranged, 3.0)]).single;
      expect(strong.pairs, hasLength(1));
      expect(strong.holds, isTrue);
      final weak = relationChecks([tank, musketeer], (a, b) => engagement(a, b, matchup: (a, d) => a.role == CombatRole.armour ? 0.2 : 1.0),
          relations: [(CombatRole.armour, CombatRole.ranged, 3.0)]).single;
      expect(weak.holds, isFalse);
      final none = relationChecks([tank], (a, b) => engagement(a, b), relations: [(CombatRole.armour, CombatRole.ranged, 3.0)]).single;
      expect(none.pairs, isEmpty);
      expect(none.holds, isTrue);
    });

    test('only a hard counter (a factor of 1.6 or more) is gated by check (a): a soft counter and a tilt are listed and hold', () {
      final tank = row(UnitType.tank), musketeer = row(UnitType.musketeer);
      Outcome lost(UnitRow a, UnitRow b) => const Outcome(0.1, 0.9, 5);
      final tilt = relationChecks([tank, musketeer], lost, relations: [(CombatRole.armour, CombatRole.ranged, 1.2)]).single;
      final soft = relationChecks([tank, musketeer], lost, relations: [(CombatRole.armour, CombatRole.ranged, 1.4)]).single;
      final hard = relationChecks([tank, musketeer], lost, relations: [(CombatRole.armour, CombatRole.ranged, 1.6)]).single;
      expect([tilt.kind, soft.kind, hard.kind], ['tilt', 'soft', 'hard']);
      expect([tilt.holds, soft.holds, hard.holds], [true, true, false]);
    });

    test('check (a) takes the best counter against each target: a weak unit of the counter role does not fail it', () {
      final rider = row(UnitType.rider), knight = row(UnitType.knight), archer = row(UnitType.archer);
      final check = relationChecks([rider, knight, archer], (a, b) => engagement(a, b), relations: [(CombatRole.cavalry, CombatRole.ranged, 1.6)]).single;
      expect(check.pairs, hasLength(2), reason: 'the rider and the knight against the archer');
      expect(check.best.single.counter.type, UnitType.knight, reason: 'the best counter against the archer is the knight, not the rider');
      expect(check.pairs.firstWhere((p) => p.counter.type == UnitType.rider).holds, isFalse);
      expect(check.holds, isTrue);
    });

    test('check (b) gates only the types the stage adds (--new), at three quarters of the types of their own domain', () {
      final rows = unitRows(only: {'knight', 'soldierTroop', 'archer', 'rider', 'mercenary'});
      Outcome knightWins(UnitRow a, UnitRow b) => a.type == UnitType.knight ? const Outcome(0.9, 0.0, 3) : const Outcome(0.0, 0.9, 3);
      final all = beatCounts(rows, knightWins);
      final knight = all.firstWhere((b) => b.unit.type == UnitType.knight);
      expect(knight.beaten, hasLength(4));
      expect(knight.others, 4);
      expect(knight.holds, isFalse, reason: '4 of 4 is more than three quarters');
      expect(beatCounts(rows, knightWins, added: {UnitType.rider}).every((b) => b.holds), isTrue, reason: 'the knight is not a new type');
      expect(beatCounts(rows, knightWins, added: {UnitType.knight}).where((b) => !b.holds).map((b) => b.unit.type), [UnitType.knight]);
    });

    test('check (b) counts engagements only: a fighter that nobody on land can hit beats nothing', () {
      final rows = unitRows(only: {'tank', 'fighter', 'flakCruiser'});
      final beats = beatCounts(rows, (a, b) => engagement(a, b));
      final fighter = beats.firstWhere((b) => b.unit.type == UnitType.fighter);
      expect(fighter.beaten.map((u) => u.type), isNot(contains(UnitType.tank)));
      expect(oneSided(rows).map((p) => '${p.$1.type.name}>${p.$2.type.name}'), containsAll(['fighter>tank']));
    });

    test('the report names the passes, the checks and the verdict, as Markdown and as JSON', () {
      final rows = unitRows(only: {'cannon', 'fighter'});
      final specs = passesOf('all', 3000);
      final checks = checksOf(rows, specs);
      final text = renderReport(rows, specs, checks, budget: 3000);
      expect(text, contains('## engagement'));
      expect(text, contains('## reach stride 1'));
      expect(text, contains('## reach stride 2'));
      expect(text, contains('### Check (a)'));
      expect(text, contains('### Check (b)'));
      expect(text, contains('RESULT PASS'), reason: 'a cannon and a fighter cannot fight: nothing to dominate');
      final json = jsonDecode(jsonEncode(reportJson(rows, specs, checks, budget: 3000))) as Map<String, dynamic>;
      expect(json['holds'], isTrue);
      expect((json['passes'] as List).map((p) => p['name']), ['engagement', 'reach stride 1', 'reach stride 2']);
    });

    test('the stage 1 roster holds every check in every pass when only the units of the stage are gated (slow: about 10 s)', () {
      const added = {
        UnitType.pikeman, UnitType.machineGunTeam, UnitType.antiTankGun, UnitType.tankDestroyer, UnitType.mobileFlak, UnitType.attackHelicopter,
      };
      final rows = unitRows();
      final specs = passesOf('all', defaultBudget);
      final checks = checksOf(rows, specs, added: added);
      for (final c in checks) {
        expect([for (final r in c.relations) if (!r.holds) '${r.counter.name}>${r.target.name}'], isEmpty, reason: '${c.name}: check (a)');
        expect([for (final b in c.beats) if (!b.holds) b.unit.type.name], isEmpty, reason: '${c.name}: check (b)');
      }
      // The hard counters of the table hold with room: the pikeman against cavalry, anti-armour against armour.
      final engagementChecks = checks.first;
      final pike = engagementChecks.relations.firstWhere((r) => r.counter == CombatRole.pikeman && r.target == CombatRole.cavalry);
      expect(pike.kind, 'hard');
      expect(pike.meanForce, greaterThanOrEqualTo(forceToWin));
      final antiArmour = engagementChecks.relations.firstWhere((r) => r.counter == CombatRole.antiArmour);
      expect(antiArmour.meanForce, greaterThanOrEqualTo(forceToWin));
    }, tags: 'slow');

    test('--pass runs a pass, writes the report and exits 1 when a check fails; an unknown pass or budget is refused with 64', () {
      final file = File('${Directory.systemTemp.path}/counter_matrix_test_${pid}_report.md');
      addTearDown(() {
        if (file.existsSync()) file.deleteSync();
      });
      expect(run(['--pass', 'engagement', '--types', 'cannon,fighter', '--budget', '3000', '--out', file.path]), 0);
      expect(file.readAsStringSync(), contains('RESULT PASS'));
      expect(run(['--pass', 'nonsense']), 64);
      expect(run(['--pass', 'reach', '--budget', '0']), 64);
      expect(run(['--pass', 'reach', '--budget', 'many']), 64);
      expect(run(['--pass', 'reach', '--new', 'nonsense']), 64);
    });
  });
}
