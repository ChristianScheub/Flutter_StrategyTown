import 'dart:io';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import '../tool/counter_matrix.dart';
import '../tool/counter_matrix_checks.dart';
import '../tool/counter_matrix_passes.dart';
import '../tool/counter_matrix_stealth.dart';

/// The submarine, the destroyer and the technologies `submarines` and `sonar` (arsenal concept 6.3, stage 2, PR 2.1): the first stealth unit and
/// its hunter, trained at the harbour. The perception of a concealed unit is PR 2.2.
Unit make(UnitType t) => UnitFactory.createUnit(t, const Position(x: 0, y: 0), ownerID: 'a');

UnitRow row(UnitType t) => unitRows(only: {t.name}).single;

int total(Map<ResourceType, int> price) => price.values.fold(0, (a, b) => a + b);

void main() {
  group('the submarine and the destroyer', () {
    test('have the numbers of 6.3: 18 / 4 / 90, range 2, 4 actions, and 13 / 7 / 110, range 3, 5 actions, ships that take no building', () {
      final sub = make(UnitType.submarine).combatCapability!;
      expect((sub.attackValue, sub.defenseValue, sub.maxHealth, sub.attackRange, make(UnitType.submarine).maxActions), (18, 4, 90, 2, 4));
      final destroyer = make(UnitType.destroyer).combatCapability!;
      expect((destroyer.attackValue, destroyer.defenseValue, destroyer.maxHealth, destroyer.attackRange, make(UnitType.destroyer).maxActions), (13, 7, 110, 3, 5));
      for (final t in [UnitType.submarine, UnitType.destroyer]) {
        final spec = UnitSpecs.of(t);
        expect(spec.domain, UnitDomain.water, reason: t.name);
        expect(spec.captures, isFalse, reason: t.name);
        expect(spec.buildingDamage, 0, reason: t.name);
        expect(spec.capacity, 0, reason: 'no cargo (6.2.2 rule 12)');
        expect(spec.hitsAir, isFalse, reason: t.name);
        expect(spec.builtFromSpec, isTrue, reason: t.name);
      }
      expect(UnitSpecs.of(UnitType.submarine).role, CombatRole.submarine);
      expect(UnitSpecs.of(UnitType.destroyer).role, CombatRole.escort);
    });

    test('the submarine is the stealth unit of the water: submerged, signature 2; the destroyer detects submerged units from 6 (base)', () {
      expect(UnitSpecs.of(UnitType.submarine).stealth!.medium, StealthMedium.submerged);
      expect(UnitSpecs.of(UnitType.submarine).stealth!.signature, 2);
      expect(UnitSpecs.of(UnitType.submarine).detects, isEmpty);
      expect(UnitSpecs.of(UnitType.destroyer).stealth, isNull);
      expect(UnitSpecs.of(UnitType.destroyer).detects, {StealthMedium.submerged: 6});
      // Pin the stealth roster independently of technology unlocks.
      expect([for (final t in UnitType.values) if (UnitSpecs.of(t).stealth != null) t],
          [UnitType.submarine, UnitType.stealthFighter, UnitType.stealthBomber, UnitType.specialForces, UnitType.nuclearSubmarine, UnitType.partisan,
            UnitType.reconDrone, UnitType.combatDrone, UnitType.unmannedSubmarine, UnitType.spy, UnitType.missileSubmarine]);
      expect({for (final t in UnitType.values) if (UnitSpecs.of(t).detects.isNotEmpty) t},
          {UnitType.destroyer, UnitType.patrolBomber, UnitType.attackHelicopter, UnitType.awacs, UnitType.mobileRadar, UnitType.aswHelicopter});
      expect(UnitSpecs.of(UnitType.attackHelicopter).detects, {StealthMedium.submerged: 4});
      expect(UnitSpecs.of(UnitType.patrolBomber).detects, {StealthMedium.submerged: 6});
    });

    test('are trained at the harbour after the types of today, for about a cruiser (420, D-50) and about a warship x1.3 (400), and by no other building', () {
      final harbour = Building.create(BuildingType.harbour, const Position(x: 0, y: 0), ownerID: 'a') as UnitTrainer;
      expect(harbour.trainableUnits.take(8), [
        UnitType.scoutBoat, UnitType.fishingBoat, UnitType.warship, UnitType.cruiser, UnitType.minelayer, UnitType.minesweeper, UnitType.galleon, UnitType.flakCruiser,
      ], reason: 'the types of today come first, in their order (the picker builds its fleet list from it)');
      expect(harbour.trainableUnits.skip(8), [UnitType.submarine, UnitType.destroyer, UnitType.nuclearSubmarine, UnitType.carrier, UnitType.galley, UnitType.seaDrone, UnitType.unmannedSubmarine, UnitType.missileSubmarine]);
      expect(total(harbour.getTrainingCost(UnitType.submarine)), 420);
      expect(total(harbour.getTrainingCost(UnitType.submarine)), total(harbour.getTrainingCost(UnitType.cruiser)), reason: 'about a cruiser');
      expect(total(harbour.getTrainingCost(UnitType.destroyer)), 400);
      expect(harbour.getTrainingCost(UnitType.submarine)[ResourceType.food], UnitSpecs.of(UnitType.submarine).foodCost);
      expect(harbour.getTrainingCost(UnitType.destroyer)[ResourceType.food], UnitSpecs.of(UnitType.destroyer).foodCost);
      for (final b in [BuildingType.airfield, BuildingType.cityCenter, BuildingType.fortress]) {
        final trainer = Building.create(b, const Position(x: 1, y: 0), ownerID: 'a') as UnitTrainer;
        expect(trainer.trainableUnits, isNot(contains(UnitType.submarine)), reason: b.name);
        expect(trainer.trainableUnits, isNot(contains(UnitType.destroyer)), reason: b.name);
      }
      expect(Barracks(id: 'b', position: const Position(x: 1, y: 0), level: 3, ownerID: 'a').trainableUnits, isNot(contains(UnitType.submarine)));
    });

    test('`submarines` (era IV, naval, after naval_mines and steel_hulls) unlocks the submarine and `sonar` (era V, after submarines) the destroyer, with +2 on submerged detection', () {
      final subs = TechTree.standard.byId('submarines')!, sonar = TechTree.standard.byId('sonar')!;
      expect((subs.era, subs.branch), (4, TechBranch.naval));
      expect(subs.requires, ['naval_mines', 'steel_hulls']);
      expect(subs.unlocksUnits, [UnitType.submarine]);
      expect((sonar.era, sonar.branch), (5, TechBranch.naval));
      expect(sonar.requires, ['submarines']);
      expect(sonar.unlocksUnits, [UnitType.destroyer]);
      expect(sonar.detectionBonus, {StealthMedium.submerged: 2});
      expect(subs.detectionBonus, isEmpty);
      for (final t in [subs, sonar]) {
        expect(t.turns, inInclusiveRange(EraRules.info(t.era).minTurns, EraRules.info(t.era).maxTurns), reason: t.id);
        for (final r in t.requires) {
          expect(TechTree.standard.byId(r), isNotNull, reason: '${t.id} requires $r');
        }
        for (final other in TechTree.standard.technologies.where((x) => x.id != t.id)) {
          for (final u in t.unlocksUnits) {
            expect(other.unlocksUnits, isNot(contains(u)), reason: '${other.id} unlocks ${u.name} too');
          }
        }
      }
      GameState stateWith(Set<String> done) => GameState.empty().copyWith(research: {'a': PlayerResearch(completed: done)});
      expect(ResearchRules.canTrain(stateWith({}), 'a', UnitType.submarine), isFalse);
      expect(ResearchRules.canTrain(stateWith({'naval_mines', 'steel_hulls', 'submarines'}), 'a', UnitType.submarine), isTrue);
      expect(ResearchRules.canTrain(stateWith({'naval_mines', 'steel_hulls', 'submarines'}), 'a', UnitType.destroyer), isFalse);
      expect(ResearchRules.canTrain(stateWith({'sonar'}), 'a', UnitType.destroyer), isTrue);
    });

    test('are in the navy line and the navy group of the army overview, and the mastery line holds them', () {
      for (final t in [UnitType.submarine, UnitType.destroyer]) {
        expect(MasteryRules.lineOf(t), MasteryLine.navy, reason: t.name);
        expect(VeteranRules.groupOf(t), ArmyGroup.navy, reason: t.name);
        expect(UnitFactory.isCombatUnit(t), isTrue);
      }
    });

    test('the submarine hunts big ships (x1.6), the destroyer hunts it (x1.8) and the warship is poor against it (x0.5); the stealth strike comes on top, not in the table', () {
      double m(UnitType a, UnitType d) => CounterTable.matchup(UnitSpecs.of(a), UnitSpecs.of(d));
      expect(m(UnitType.submarine, UnitType.warship), 1.6);
      expect(m(UnitType.submarine, UnitType.galleon), 1.6);
      expect(m(UnitType.destroyer, UnitType.submarine), 1.8);
      expect(m(UnitType.warship, UnitType.submarine), 0.5);
      expect(m(UnitType.submarine, UnitType.destroyer), 0.7);
      expect(m(UnitType.submarine, UnitType.soldierTroop), 1.0, reason: 'no entry: a land unit on the coast takes the plain damage');
    });

    test('a unit of each is made with an id and nothing exposed', () {
      for (final t in [UnitType.submarine, UnitType.destroyer]) {
        expect(make(t).combatCapability!.exposedRound, 0);
      }
    });
  });

  group('the counter_matrix tool with the stealth data of the units (PR 2.1)', () {
    test('the rows carry the stealth and the detection ranges of the unit table', () {
      expect(row(UnitType.submarine).stealth!.medium, 'submerged');
      expect(row(UnitType.submarine).stealth!.signature, 2);
      expect(row(UnitType.destroyer).stealth, isNull);
      expect(row(UnitType.destroyer).detects, {'submerged': 6});
      expect(row(UnitType.tank).stealth, isNull);
      expect(row(UnitType.tank).detects, isEmpty);
      expect(row(UnitType.submarine).cost, 420);
      expect(row(UnitType.destroyer).cost, 400);
    });

    test('check (c) for the submarine: the destroyer finds it from 4 tiles at a price below its own, the helicopter from 2, the harbour and the lighthouse stand anyway', () {
      final rows = unitRows();
      final check = stealthChecks(rows, units: unitDetectors(rows), buildings: buildingDetectors()).singleWhere((c) => c.unit.type == UnitType.submarine);
      expect(check.unit.type, UnitType.submarine);
      expect(check.holds, isTrue);
      expect({for (final d in check.detectors) d.name}, {'destroyer', 'attackHelicopter', 'aswHelicopter', 'harbour', 'lighthouse'});
      expect(check.others.map((d) => d.name), ['patrolBomber'], reason: 'it finds it from 4 tiles but costs 430, above the submarine\'s 420 (a building or a unit at the price or below counts)');
      expect(check.detectors.firstWhere((d) => d.name == 'destroyer').rangeVs(2), 4);
      expect(check.detectors.firstWhere((d) => d.name == 'attackHelicopter').rangeVs(2), 2);
      expect(check.detectors.firstWhere((d) => d.name == 'harbour').rangeVs(2), 2);
    });

    test('check (a) holds for the submarine against the warship role and for the destroyer against it, check (b) does not count a hard counter\'s targets (D-50)', () {
      final rows = unitRows();
      final pass = passChecks('engagement', rows, (a, b) => engagement(a, b), added: {UnitType.submarine, UnitType.destroyer});
      final sub = pass.relations.firstWhere((r) => r.counter == CombatRole.submarine && r.target == CombatRole.warship);
      expect(sub.kind, 'hard');
      expect(sub.holds, isTrue);
      expect(sub.meanForce, greaterThanOrEqualTo(forceToWin));
      final escort = pass.relations.firstWhere((r) => r.counter == CombatRole.escort && r.target == CombatRole.submarine);
      expect(escort.holds, isTrue);
      expect(escort.best.singleWhere((p) => p.target.type == UnitType.submarine).outcome.forceA, greaterThanOrEqualTo(forceToWin), reason: 'the destroyer beats a cost-equal stack of submarines with 60 % or more left');
      final beats = pass.beats.firstWhere((b) => b.unit.type == UnitType.submarine);
      expect(beats.beaten.map((row) => row.type), [UnitType.nuclearSubmarine, UnitType.unmannedSubmarine, UnitType.missileSubmarine]);
      expect(beats.exempt.map((u) => u.type), containsAll([UnitType.warship, UnitType.cruiser, UnitType.galleon, UnitType.flakCruiser]));
      expect(beats.holds, isTrue);
      expect(pass.holds, isTrue);
    });

    test('the report of the engagement pass for the two new types is RESULT PASS and prints the detector of the submarine', () {
      final file = File('${Directory.systemTemp.path}/submarine_test_${pid}_report.md');
      addTearDown(() {
        if (file.existsSync()) file.deleteSync();
      });
      expect(run(['--pass', 'engagement', '--new', 'submarine,destroyer', '--out', file.path]), 0);
      final text = file.readAsStringSync();
      expect(text, contains('### Check (c)'));
      expect(text, contains('- ok   submarine (submerged, signature 2, cost 420): '));
      expect(text, contains('destroyer (cost 400) from 4 tiles'));
      expect(text.trimRight(), endsWith('RESULT PASS'));
    });

    test('both reach passes hold as well (slow: about 10 s)', () {
      final rows = unitRows();
      for (final stride in const [1, 2]) {
        final pass = passChecks('reach', rows, (a, b) => reach(a, b, stride: stride), added: {UnitType.submarine, UnitType.destroyer});
        expect([for (final r in pass.relations) if (!r.holds) '${r.counter.name}>${r.target.name}'], isEmpty, reason: 'stride $stride, check (a)');
        expect([for (final b in pass.beats) if (!b.holds) b.unit.type.name], isEmpty, reason: 'stride $stride, check (b)');
      }
    }, tags: 'slow');
  });
}
