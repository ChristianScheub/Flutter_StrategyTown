import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// The five land units that stage 1 adds (arsenal concept, 6.3): pikeman, machine-gun team, anti-tank gun, tank destroyer and mobile
/// flak, with the three technologies of eras II to V that unlock them (the helicopter and `rotorcraft` have their own test).
/// The numbers are proposals of 6.3; the test pins them so that a change is a decision (a stage file box, a decision row).

Unit make(UnitType t) => UnitFactory.createUnit(t, const Position(x: 0, y: 0), ownerID: 'a');

GameState stateWith(Set<String> done) => GameState.empty().copyWith(research: {'a': PlayerResearch(completed: done)});

/// The technologies of an unlocker with everything it requires (the closure under `requires`).
Set<String> withClosure(String id) {
  final out = <String>{};
  void walk(String t) {
    if (!out.add(t)) return;
    for (final r in TechTree.standard.byId(t)!.requires) {
      walk(r);
    }
  }

  walk(id);
  return out;
}

void main() {
  group('the five land units', () {
    test('their numbers (attack / defence / health, range, actions): 6.3 of the concept', () {
      const expected = {
        UnitType.pikeman: (6, 9, 90, 1, 3),
        UnitType.machineGunTeam: (18, 7, 90, 4, 2),
        UnitType.antiTankGun: (20, 4, 70, 3, 2),
        UnitType.tankDestroyer: (24, 8, 150, 2, 4),
        UnitType.mobileFlak: (8, 7, 110, 3, 4),
      };
      expected.forEach((type, v) {
        final u = make(type);
        final cap = u.combatCapability!;
        expect((cap.attackValue, cap.defenseValue, cap.maxHealth, cap.attackRange, u.maxActions), v, reason: type.name);
        expect(UnitSpecs.of(type).builtFromSpec, isTrue, reason: type.name);
        expect(UnitSpecs.of(type).domain, UnitDomain.land, reason: type.name);
        expect(UnitFactory.isCombatUnit(type), isTrue, reason: type.name);
      });
    });

    test('the mobile flak shoots at aircraft with the x2.5 of its air factor, nothing else of the five does', () {
      expect(UnitSpecs.of(UnitType.mobileFlak).hitsAir, isTrue);
      expect(UnitSpecs.of(UnitType.mobileFlak).strongAgainst, {UnitDomain.air: 2.5});
      for (final t in [UnitType.pikeman, UnitType.machineGunTeam, UnitType.antiTankGun, UnitType.tankDestroyer]) {
        expect(UnitSpecs.of(t).hitsAir, isFalse, reason: t.name);
      }
      expect(CounterTable.matchup(UnitSpecs.of(UnitType.mobileFlak), UnitSpecs.of(UnitType.fighter)), 2.5);
    });

    test('the barracks trains all five at level 1, each with a price above 0, and the fortress only the machine-gun team, which follows its musketeer', () {
      final barracks = Barracks(id: 'b', position: const Position(x: 0, y: 0), level: 1, ownerID: 'a');
      final fortress = Building.create(BuildingType.fortress, const Position(x: 1, y: 0), ownerID: 'a') as UnitTrainer;
      for (final t in [UnitType.pikeman, UnitType.machineGunTeam, UnitType.antiTankGun, UnitType.tankDestroyer, UnitType.mobileFlak]) {
        expect(barracks.trainableUnits, contains(t), reason: t.name);
        expect(barracks.getTrainingCost(t).values.every((v) => v > 0), isTrue, reason: t.name);
        expect(barracks.getTrainingCost(t)[ResourceType.food], UnitSpecs.of(t).foodCost, reason: '${t.name}: the food of the row is the food of the spec');
        expect(fortress.trainableUnits.contains(t), t == UnitType.machineGunTeam, reason: t.name);
      }
    });

    test('the prices keep to the cost classes of 6.3 (about a mercenary, a musketeer x1.2, a cannon, a tank x0.85 and a flak cruiser)', () {
      int cost(UnitType t) => Barracks(id: 'b', position: const Position(x: 0, y: 0), level: 1, ownerID: 'a')
          .getTrainingCost(t)
          .values
          .fold(0, (a, b) => a + b);
      expect(cost(UnitType.pikeman), 140); // the mercenary costs 60 food and 80 iron at the city centre
      expect(cost(UnitType.machineGunTeam), 220); // 170 x 1.3: stronger in all than the musketeer it follows
      expect(cost(UnitType.antiTankGun), 320); // the cannon costs 330
      expect(cost(UnitType.tankDestroyer), 310); // the tank costs 360
      expect(cost(UnitType.mobileFlak), 400); // the flak cruiser costs 440
    });
  });

  group('the technologies', () {
    test('pike formations (II), machine guns (IV) and anti-tank weapons (V) unlock the units; anti_air unlocks the mobile flak', () {
      final tree = TechTree.standard;
      final expected = {
        'pike_formations': (2, ['bronze_weapons', 'drill'], [UnitType.pikeman]),
        'machine_guns': (4, ['rifled_weapons'], [UnitType.machineGunTeam]),
        'anti_tank_weapons': (5, ['armoured_warfare'], [UnitType.antiTankGun, UnitType.tankDestroyer]),
      };
      expected.forEach((id, v) {
        final t = tree.byId(id)!;
        expect(t.era, v.$1, reason: id);
        expect(t.requires, v.$2, reason: id);
        expect(t.unlocksUnits, v.$3, reason: id);
        expect(t.branch, TechBranch.land, reason: id);
        expect(t.implemented, isTrue, reason: id);
      });
      expect(tree.byId('anti_air')!.unlocksUnits, [UnitType.mobileFlak]);
    });

    test('a unit cannot be trained before its technology and can after it (with what the technology requires)', () {
      const unlocker = {
        UnitType.pikeman: 'pike_formations',
        UnitType.machineGunTeam: 'machine_guns',
        UnitType.antiTankGun: 'anti_tank_weapons',
        UnitType.tankDestroyer: 'anti_tank_weapons',
        UnitType.mobileFlak: 'anti_air',
      };
      unlocker.forEach((type, tech) {
        expect(ResearchRules.canTrain(stateWith({}), 'a', type), isFalse, reason: '${type.name} without research');
        expect(ResearchRules.canTrain(stateWith(withClosure(tech)), 'a', type), isTrue, reason: '${type.name} with $tech');
      });
    });

    test('the new technologies are appended at the end of the tree and cost and take what their era says', () {
      final ids = [for (final t in TechTree.standard.technologies) t.id];
      // Those of eras I to V, in the order of the stages; the technologies of era VI (stage 3) stand after them.
      expect([for (final t in TechTree.standard.technologies.skip(59)) if (t.era <= 5) t.id].take(6),
          ['pike_formations', 'machine_guns', 'anti_tank_weapons', 'rotorcraft', 'submarines', 'sonar']);
      for (final id in ids.skip(59)) {
        final t = TechTree.standard.byId(id)!;
        expect(t.turns, inInclusiveRange(EraRules.info(t.era).minTurns, EraRules.info(t.era).maxTurns), reason: id);
        for (final c in t.cost.entries) {
          final ordinary = TechTree.standard.technologies.where((x) => x.era == t.era && x.chapterCostShare == 0);
          final base = t.chapterCostShare == 0 ? t.baseCost[c.key]! :
              ordinary.fold<int>(0, (v, x) => v + (x.baseCost[c.key] ?? 0)) * t.chapterCostShare;
          expect(c.value, base * EraRules.info(t.era).costFactor, reason: id);
        }
      }
    });
  });

  group('what the table says of the five', () {
    double m(UnitType a, UnitType d) => CounterTable.matchup(UnitSpecs.of(a), UnitSpecs.of(d));

    test('melee infantry that has reached the shooters is strong against them (D-122)', () {
      const shooters = [UnitType.archer, UnitType.musketeer, UnitType.mobileFlak, UnitType.samLauncher];
      for (final s in shooters) {
        expect(m(UnitType.pikeman, s), 2.0, reason: s.name);
        for (final f in [UnitType.soldierTroop, UnitType.mercenary, UnitType.legionary]) {
          expect(m(f, s), 1.6, reason: '${f.name} against ${s.name}');
        }
      }
      // The shooters keep their bonus when they shoot.
      for (final s in const [UnitType.archer, UnitType.musketeer]) {
        expect(m(s, UnitType.pikeman), 1.3, reason: s.name);
        expect(m(s, UnitType.soldierTroop), 1.2, reason: s.name);
      }
    });

    test('the pikeman holds off cavalry (x1.6 against it, the cavalry x0.6 against the pikeman)', () {
      for (final c in [UnitType.knight, UnitType.rider, UnitType.dragoon]) {
        expect(m(UnitType.pikeman, c), 1.6, reason: c.name);
        expect(m(c, UnitType.pikeman), 0.6, reason: c.name);
      }
    });

    test('the machine-gun team shreds infantry and cavalry and is useless against armour; the anti-armour units hit armour x1.8', () {
      expect(m(UnitType.machineGunTeam, UnitType.soldierTroop), 1.4);
      expect(m(UnitType.machineGunTeam, UnitType.knight), 1.4);
      expect(m(UnitType.machineGunTeam, UnitType.tank), 0.5);
      for (final t in [UnitType.antiTankGun, UnitType.tankDestroyer]) {
        expect(m(t, UnitType.tank), 1.8, reason: t.name);
        expect(m(UnitType.tank, t), 0.7, reason: t.name);
        expect(m(t, UnitType.mercenary), 0.8, reason: t.name);
        expect(m(UnitType.mercenary, t), 1.3, reason: t.name);
      }
    });

    test('the roles of the five are the roles of 6.3 and each has a mastery line and an army group', () {
      const lines = {
        UnitType.pikeman: (MasteryLine.infantry, ArmyGroup.infantry),
        UnitType.machineGunTeam: (MasteryLine.ranged, ArmyGroup.ranged),
        UnitType.antiTankGun: (MasteryLine.ranged, ArmyGroup.ranged),
        UnitType.tankDestroyer: (MasteryLine.armour, ArmyGroup.armour),
        UnitType.mobileFlak: (MasteryLine.ranged, ArmyGroup.ranged),
      };
      lines.forEach((t, v) {
        expect((MasteryRules.lineOf(t), VeteranRules.groupOf(t)), v, reason: t.name);
      });
    });
  });
}
