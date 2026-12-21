import 'dart:convert';
import 'dart:io';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import '../tool/counter_matrix.dart';
import '../tool/counter_matrix_checks.dart';
import '../tool/counter_matrix_passes.dart';
import '../tool/counter_matrix_report.dart';
import '../tool/counter_matrix_stealth.dart';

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

  group('the stealth strike and concealment (PR 2.0)', () {
    // A stealth unit and its victim, written out by hand: no counter table, no defence.
    const submerged = RowStealth('submerged', 2);
    UnitRow stealthRow({int attack = 20, int health = 100, int range = 1, int actions = 2, int cost = 560}) => UnitRow(
        UnitType.cruiser, CombatRole.submarine, UnitDomain.water, attack, 0, health, range, actions, {ResourceType.food: cost}, null,
        stealth: submerged);
    UnitRow plainRow({int attack = 1, int health = 46}) =>
        UnitRow(UnitType.warship, CombatRole.warship, UnitDomain.water, attack, 0, health, 1, 2, const {ResourceType.food: 500}, null);

    test('the x1.25 applies to the first strike of the stack and not to the second, hand-computed', () {
      final sub = stealthRow(), victim = plainRow();
      // The first strike is round(20 x 1.25) = 25 (the victim keeps 46 - 25 = 21); the strike exposes the stack for two rounds, so
      // the second is 20 (1 left) and the third 20 again (the second strike renewed the exposure): the victim is gone in round 2.
      expect(strikeDamage(sub, victim, flat), 20);
      expect(strikeDamage(sub, victim, flat, stealthStrikeFactor), 25);
      final fight = engagementFight(sub, 1, victim, 1, aFirst: true, matchup: flat);
      // The victim strikes twice for 1 before it falls: the stack keeps 98 of 100. With the factor on both of the first two strikes
      // (25 + 25 = 50 >= 46) the victim would have fallen a round earlier and the stack would keep 99.
      expect((fight.forceA, fight.forceB, fight.rounds), (0.98, 0.0, 2.0));
      // After two rounds the fight is the same as a fight of a stack with no stealth at all, but for the first strike.
      final after1 = engagementFight(sub, 1, victim, 1, aFirst: true, matchup: flat, rounds: 1);
      expect(after1.forceB, 21 / 46, reason: 'one round: only the 25 of the first strike');
      final after2 = engagementFight(sub, 1, victim, 1, aFirst: true, matchup: flat, rounds: 2);
      expect(after2.forceB, 1 / 46, reason: 'two rounds: 25 + 20, the second strike has no factor');
    });

    test('a stack is exposed for two rounds after a strike and gets the factor again in the round after that', () {
      final stack = Stack(stealthRow(), 1);
      expect([for (var r = 0; r < 3; r++) stack.volleyFactor(r)], everyElement(stealthStrikeFactor), reason: 'never struck: never exposed');
      stack.struck(0);
      expect([for (var r = 0; r < 4; r++) stack.volleyFactor(r)], [1.0, 1.0, stealthStrikeFactor, stealthStrikeFactor],
          reason: 'struck in round 0: exposed in rounds 0 and 1, the factor again from round 2');
      expect([for (var r = 0; r < 3; r++) stack.exposedIn(r)], [true, true, false]);
      stack.struck(2);
      expect(stack.exposedIn(3), isTrue, reason: 'a strike in round 2 renews the exposure');
      // A stack with no stealth is never exposed and never has the factor.
      final plain = Stack(plainRow(), 1)..struck(0);
      expect((plain.exposedIn(0), plain.volleyFactor(0)), (false, 1.0));
    });

    test('a hunter finds a stealth unit from max(1, base range - signature) tiles, one without a range only next to it', () {
      final sub = stealthRow(), blind = plainRow(), hunter = plainRow().withStealth(detects: const {'submerged': 6});
      expect(detectionRange(6, 2), 4);
      expect(detectionRange(4, 4), 1, reason: 'never below 1: next to it');
      expect(detectionRange(1, 3), 1);
      expect(hunterRange(hunter, sub), 4);
      expect(hunterRange(blind, sub), 1);
      expect(hunterRange(hunter, plainRow()), 0, reason: 'a unit with no stealth needs no detection');
      expect(hunterRange(plainRow().withStealth(detects: const {'lowObservable': 8}), sub), 1, reason: 'another medium: next to it only');
    });

    test('a concealed stack out of every hunter\'s detection range takes no damage, and is struck as soon as it is found or exposed', () {
      // The hunter shoots from 6 tiles (15 attack, 4 actions, reach 3 + 6 = 9); the stealth stack (10 attack, signature 2) has range 1
      // and one action. They start max(9, 1) + 1 = 10 tiles apart.
      final hunter = UnitRow(UnitType.warship, CombatRole.warship, UnitDomain.water, 15, 6, 100, 6, 4, const {ResourceType.food: 500}, null);
      final sub = stealthRow(attack: 10, range: 1, actions: 1);
      expect(startDistance(hunter, sub), 10);
      // Round 0: the hunter cannot see the stack beyond 1 tile, so it walks its 4 tiles (10 -> 6) and the stack walks one (-> 5).
      // Round 1: the hunter would be in range (5 <= 6) but is blind: it walks next to the stack (-> 1) and has not struck; the stack
      // strikes from next to it with the stealth strike, round(7 x 1.25) = 9: the hunter keeps 91 of 100, the stack all of its 100.
      final blind = reachFight(hunter, 1, sub, 1, aFirst: true, matchup: flat, rounds: 2);
      expect((blind.forceA, blind.forceB), (0.91, 1.0));
      // The same stack without stealth is struck in round 1 from 5 tiles, in range: 15 of 100.
      final open = reachFight(hunter, 1, sub.withoutStealth(), 1, aFirst: true, matchup: flat, rounds: 2);
      expect((open.forceA, open.forceB), (1.0, 0.85));
      // A hunter with a detection range of 6 finds a signature 2 stack from 4 tiles: in round 1 it walks one tile (5 -> 4) and strikes.
      final sonar = hunter.withStealth(detects: const {'submerged': 6});
      expect(hunterRange(sonar, sub), 4);
      final found = reachFight(sonar, 1, sub, 1, aFirst: true, matchup: flat, rounds: 2);
      expect((found.forceA, found.forceB), (1.0, 0.85));
      // Left to play out, the blind hunter is struck as well: the stack that struck is exposed, and the hunter answers from its range.
      final long = reachFight(hunter, 1, sub, 1, aFirst: true, matchup: flat, rounds: 3);
      expect(long.forceB, lessThan(1.0));
    });

    test('a stack that strikes is exposed: the hunter that was blind strikes it from its attack range in the same round', () {
      // The stack (range 6, 3 actions: reach 8) and the hunter (reach 6) start 9 tiles apart. Round 0: the stack, moving first, cannot
      // strike yet (3 tiles to walk, 2 free) and walks to 6 tiles; the blind hunter walks 4 tiles to 2 away. Round 1: the stack
      // strikes from 2 tiles with the stealth strike, round(round(10 x (1 - 6 x 0.05)) x 1.25) = round(7 x 1.25) = 9, and is exposed, so
      // the hunter answers from its range of 3 without needing to be next to it: 15 of 100.
      final hunter = row(UnitType.warship), sub = stealthRow(attack: 10, range: 6, actions: 3);
      expect(startDistance(hunter, sub), 9);
      final fight = reachFight(hunter, 1, sub, 1, aFirst: false, matchup: flat, rounds: 2);
      expect((fight.forceA, fight.forceB), (0.91, 0.85));
      expect((fight.unansweredA, fight.unansweredB), (0, 1), reason: 'the stack\'s volley had no answer; the hunter\'s was an answer');
    });

    test('check (c): a detector that finds the unit from 2 tiles at its price or less, or a building, holds; the others are listed', () {
      final sub = stealthRow(cost: 560); // submerged, signature 2
      const destroyer = DetectorSource('destroyer', 'submerged', 6, cost: 540);
      const dear = DetectorSource('dear', 'submerged', 6, cost: 900);
      const short = DetectorSource('short', 'submerged', 3, cost: 100); // 3 - 2 = 1 tile
      const harbour = DetectorSource('harbour', 'submerged', 4, building: true); // 4 - 2 = 2 tiles
      const radar = DetectorSource('radar', 'lowObservable', 9, cost: 10);
      final all = stealthChecks([sub, plainRow()], units: [destroyer, dear, short, radar], buildings: [harbour]);
      expect(all, hasLength(1), reason: 'only a stealth unit has a check');
      final c = all.single;
      expect(c.holds, isTrue);
      expect(c.detectors.map((d) => d.name), ['destroyer', 'harbour']);
      expect(c.others.map((d) => d.name), ['dear', 'short'], reason: 'too dear and too short; the radar is another medium');
      expect(destroyer.rangeVs(2), 4);
      expect(harbour.rangeVs(4), 1);
      // Without a qualifying detector the check fails.
      expect(stealthChecks([sub], units: [dear, short]).single.holds, isFalse);
      expect(stealthChecks([sub]).single.holds, isFalse);
      // A signature of 4 against base 6 is 2 tiles: it holds; against a building of base 4 it is 1: it does not count.
      final quiet = stealthRow().withStealth(stealth: const RowStealth('submerged', 4));
      expect(stealthChecks([quiet], units: [destroyer]).single.holds, isTrue);
      expect(stealthChecks([quiet], buildings: [harbour]).single.holds, isFalse);
    });

    test('the report prints the detectors of every stealth unit and fails when check (c) does', () {
      final rows = [stealthRow(), plainRow().withStealth(detects: const {'submerged': 6})];
      final specs = passesOf('engagement', 3000);
      final checks = checksOf(rows, specs, added: const {});
      final good = stealthChecks(rows, units: unitDetectors(rows));
      final text = renderReport(rows, specs, checks, budget: 3000, stealth: good);
      expect(text, contains('## Stealth'));
      expect(text, contains('### Check (c)'));
      expect(text, contains('cruiser (submerged, signature 2, cost 560): warship (cost 500) from 4 tiles'));
      expect(text, contains('- stealth: (c) holds'));
      expect(text, endsWith('RESULT PASS\n'));
      final bad = stealthChecks(rows);
      final failing = renderReport(rows, specs, checks, budget: 3000, stealth: bad);
      expect(failing, contains('no detector finds it from 2 tiles at its price'));
      expect(failing, endsWith('RESULT FAIL\n'));
      final json = reportJson(rows, specs, checks, budget: 3000, stealth: good);
      expect(json['holds'], isTrue);
      expect(jsonDecode(jsonEncode(json))['c']['cruiser']['holds'], isTrue);
      expect(reportJson(rows, specs, checks, budget: 3000, stealth: bad)['holds'], isFalse);
    });

    test('a list with no stealth unit prints no stealth section: the report of stage 1 is unchanged', () {
      final rows = unitRows(only: {'cannon', 'fighter'});
      final specs = passesOf('engagement', 3000);
      final text = renderReport(rows, specs, checksOf(rows, specs), budget: 3000, stealth: stealthChecks(rows, units: unitDetectors(rows)));
      expect(text, isNot(contains('## Stealth')));
      expect(text, endsWith('RESULT PASS\n'));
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

    test('check (b) does not count the types of a role that the unit is a hard counter of: (a) gates that relation (D-50)', () {
      final rows = unitRows(only: {'cruiser', 'galleon', 'warship', 'knight', 'rider', 'pikeman'});
      Outcome firstAlwaysWins(UnitRow a, UnitRow b) => a.type.index < b.type.index ? const Outcome(0.9, 0.0, 3) : const Outcome(0.0, 0.9, 3);
      final beats = beatCounts(rows, firstAlwaysWins);
      // The pikeman (role pikeman) is a hard counter of the cavalry role (1.6): the knight and the rider are not counted among what it beats.
      final pike = beats.firstWhere((b) => b.unit.type == UnitType.pikeman);
      expect(isHardCounterOf(row(UnitType.pikeman), row(UnitType.knight)), isTrue);
      expect(isHardCounterOf(row(UnitType.knight), row(UnitType.pikeman)), isFalse);
      expect(pike.beaten, isEmpty, reason: 'no type of its own domain outside the cavalry that it beats here');
      // Types of the other roles still count: the knight beats the rider (cavalry on cavalry, no hard counter between them).
      final knight = beats.firstWhere((b) => b.unit.type == UnitType.knight);
      expect(knight.beaten.map((u) => u.type), contains(UnitType.rider));
      expect(knight.exempt, isEmpty);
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

    test('the stage 12 roster holds every check in every pass when only the seven units of the stage are gated, the reach pass at stride 1 and 2 included (slow: about 10 s)', () {
      const added = {
        UnitType.heavyTank, UnitType.rocketLauncher, UnitType.lightTank, UnitType.mechanizedInfantry, UnitType.selfPropelledGun, UnitType.marines,
        UnitType.carrier,
      };
      final rows = unitRows();
      final specs = passesOf('all', defaultBudget);
      final checks = checksOf(rows, specs, added: added);
      expect(checks.map((c) => c.name), ['engagement', 'reach stride 1', 'reach stride 2']);
      for (final c in checks) {
        expect([for (final r in c.relations) if (!r.holds) '${r.counter.name}>${r.target.name}'], isEmpty, reason: '${c.name}: check (a)');
        expect([for (final b in c.beats) if (!b.holds) b.unit.type.name], isEmpty, reason: '${c.name}: check (b)');
        // The units of the stage are gated in every pass, the reach pass at stride 1 and at stride 2 for the three units that win by
        // range or tempo: the rocket launcher and the self-propelled gun (range 5) and the light tank (9 actions).
        final gated = {for (final b in c.beats) b.unit.type};
        for (final t in [UnitType.selfPropelledGun, UnitType.rocketLauncher, UnitType.lightTank, UnitType.heavyTank, UnitType.mechanizedInfantry]) {
          expect(gated, contains(t), reason: '${c.name}: ${t.name} is gated by check (b)');
        }
      }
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
