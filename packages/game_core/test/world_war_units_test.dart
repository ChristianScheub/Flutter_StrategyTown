import 'package:game_core/game_core.dart';
import 'package:game_ai/internals.dart';
import 'package:test/test.dart';

/// The land units of stage 12 (arsenal concept, 6.3): the heavy tank, the rocket launcher, the light tank, the mechanised infantry, the
/// self-propelled gun and the marines, the carrier of the harbour, and the four technologies of era V that unlock them
/// (`heavy_armour`, `rocket_artillery`, `naval_aviation`, `amphibious_warfare`; the light tank, the mechanised infantry and the
/// self-propelled gun come with the existing `armoured_warfare`). The numbers are those of 6.3 except the two that the balance tool
/// changed (D-60); the test pins them so that a change is a decision. The hangar of the carrier and the landing of the marines have
/// their own tests (`carrier_hangar_test`, `marines_landing_test`).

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

int cost(UnitType t) => (Building.create(
          switch (UnitSpecs.of(t).domain) {
            UnitDomain.water => BuildingType.harbour,
            UnitDomain.air => BuildingType.airfield,
            UnitDomain.land => BuildingType.barracks,
          },
          const Position(x: 0, y: 0),
          ownerID: 'a',
        ) as UnitTrainer)
    .getTrainingCost(t)
    .values
    .fold(0, (a, b) => a + b);

void main() {
  const land = [
    UnitType.heavyTank,
    UnitType.rocketLauncher,
    UnitType.lightTank,
    UnitType.mechanizedInfantry,
    UnitType.selfPropelledGun,
    UnitType.marines,
  ];

  group('the seven units', () {
    test('their numbers (attack / defence / health, range, actions): 6.3 of the concept, the heavy tank as the balance tool left it (D-60)', () {
      const expected = {
        UnitType.heavyTank: (34, 13, 220, 1, 2), // 34/18/260 in the first draft
        UnitType.rocketLauncher: (14, 1, 60, 5, 1),
        UnitType.lightTank: (15, 5, 90, 2, 9),
        UnitType.mechanizedInfantry: (15, 9, 120, 1, 4),
        UnitType.selfPropelledGun: (18, 6, 110, 5, 3),
        UnitType.marines: (12, 7, 100, 1, 3),
        UnitType.carrier: (8, 10, 240, 2, 4),
      };
      expected.forEach((type, v) {
        final u = make(type);
        final cap = u.combatCapability!;
        expect((cap.attackValue, cap.defenseValue, cap.maxHealth, cap.attackRange, u.maxActions), v, reason: type.name);
        expect(UnitSpecs.of(type).builtFromSpec, isTrue, reason: type.name);
        expect(UnitFactory.isCombatUnit(type), isTrue, reason: type.name);
      });
    });

    test('their roles are those of 6.3 and 6.2.1 rule 11: no role is added, the armour units take the row of the tank', () {
      const roles = {
        UnitType.heavyTank: CombatRole.armour,
        UnitType.rocketLauncher: CombatRole.siege,
        UnitType.lightTank: CombatRole.armour,
        UnitType.mechanizedInfantry: CombatRole.armour,
        UnitType.selfPropelledGun: CombatRole.siege,
        UnitType.marines: CombatRole.footman,
        UnitType.carrier: CombatRole.warship,
      };
      roles.forEach((type, role) => expect(UnitSpecs.of(type).role, role, reason: type.name));
      expect(CombatRole.values, hasLength(19));
    });

    test('the domains, the buildings that attack buildings and the ones that capture them', () {
      for (final t in land) {
        expect(UnitSpecs.of(t).domain, UnitDomain.land, reason: t.name);
      }
      expect(UnitSpecs.of(UnitType.carrier).domain, UnitDomain.water);
      // The rocket launcher and the self-propelled gun are siege units (building damage 3 and 5, they never capture), like the cannon.
      expect(UnitSpecs.of(UnitType.rocketLauncher).buildingDamage, 3);
      expect(UnitSpecs.of(UnitType.selfPropelledGun).buildingDamage, 5);
      for (final t in [UnitType.rocketLauncher, UnitType.selfPropelledGun, UnitType.carrier]) {
        expect(UnitSpecs.of(t).captures, isFalse, reason: t.name);
      }
      // The armoured units and the marines take buildings over like the other combat units on foot (the light tank: K-27, Appendix C).
      for (final t in [UnitType.heavyTank, UnitType.lightTank, UnitType.mechanizedInfantry, UnitType.marines]) {
        expect(UnitSpecs.of(t).captures, isTrue, reason: t.name);
        expect(UnitSpecs.of(t).buildingDamage, 0, reason: t.name);
      }
    });

    test('the barracks trains the six land units at level 1 and the harbour the carrier, each with a price above 0; the fortress only what follows its own soldiers and knights', () {
      final barracks = Barracks(id: 'b', position: const Position(x: 0, y: 0), level: 1, ownerID: 'a');
      final harbour = Building.create(BuildingType.harbour, const Position(x: 2, y: 0), ownerID: 'a') as UnitTrainer;
      final fortress = Building.create(BuildingType.fortress, const Position(x: 1, y: 0), ownerID: 'a') as UnitTrainer;
      for (final t in land) {
        expect(barracks.trainableUnits, contains(t), reason: t.name);
        expect(barracks.getTrainingCost(t).values.every((v) => v > 0), isTrue, reason: t.name);
        expect(barracks.getTrainingCost(t)[ResourceType.food], UnitSpecs.of(t).foodCost, reason: '${t.name}: the food of the row is the food of the spec');
        final follows = t == UnitType.heavyTank || t == UnitType.mechanizedInfantry;
        expect(fortress.trainableUnits.contains(t), follows, reason: t.name);
      }
      expect(harbour.trainableUnits, contains(UnitType.carrier));
      expect(harbour.getTrainingCost(UnitType.carrier)[ResourceType.food], UnitSpecs.of(UnitType.carrier).foodCost);
      expect(barracks.trainableUnits, isNot(contains(UnitType.carrier)));
    });

    test('the prices keep to the cost classes of 6.3 (two tanks, a cannon x1.2, a tank x0.7 and x0.75, a cannon x1.9, a mercenary x1.4, a galleon x1.5)', () {
      expect(cost(UnitType.tank), 360);
      expect(cost(UnitType.heavyTank), 2 * cost(UnitType.tank)); // about 2 tanks
      expect(cost(UnitType.rocketLauncher), 395); // the cannon costs 330: x1.2
      expect(cost(UnitType.lightTank), 250); // x0.7 of 360 is 252
      expect(cost(UnitType.mechanizedInfantry), 270); // x0.75 (x0.7 in the first draft: D-60)
      expect(cost(UnitType.selfPropelledGun), 640); // about a howitzer x1.3 (a howitzer is a cannon x1.5)
      expect(cost(UnitType.marines), 200); // a mercenary is 140: x1.4 is 196
      expect(cost(UnitType.carrier), 750); // the galleon costs 500: x1.5
    });

    test('a carrier carries no land units and trains nothing; the marines are no boat', () {
      for (final t in [UnitType.carrier, UnitType.marines]) {
        expect(UnitSpecs.of(t).capacity, 0, reason: t.name);
      }
    });

    test('the mastery lines and the army groups follow the roles: armour, siege, infantry and navy', () {
      const lines = {
        UnitType.heavyTank: (MasteryLine.armour, ArmyGroup.armour),
        UnitType.lightTank: (MasteryLine.armour, ArmyGroup.armour),
        UnitType.mechanizedInfantry: (MasteryLine.armour, ArmyGroup.armour),
        UnitType.rocketLauncher: (MasteryLine.siege, ArmyGroup.siege),
        UnitType.selfPropelledGun: (MasteryLine.siege, ArmyGroup.siege),
        UnitType.marines: (MasteryLine.infantry, ArmyGroup.infantry),
        UnitType.carrier: (MasteryLine.navy, ArmyGroup.navy),
      };
      lines.forEach((type, v) {
        expect(MasteryRules.lineOf(type), v.$1, reason: type.name);
        expect(VeteranRules.groupOf(type), v.$2, reason: type.name);
      });
    });
  });

  group('the four technologies', () {
    test('heavy armour, rocket artillery, naval aviation and amphibious warfare (era V) unlock the units; armoured warfare unlocks three', () {
      final tree = TechTree.standard;
      final expected = {
        'heavy_armour': (TechBranch.land, ['armoured_warfare'], [UnitType.heavyTank]),
        'rocket_artillery': (TechBranch.land, ['heavy_ordnance', 'combustion'], [UnitType.rocketLauncher]),
        'naval_aviation': (TechBranch.naval, ['flight', 'naval_supremacy'], [UnitType.carrier]),
        'amphibious_warfare': (TechBranch.land, ['naval_supremacy', 'armoured_warfare'], [UnitType.marines]),
      };
      expected.forEach((id, v) {
        final t = tree.byId(id)!;
        expect(t.era, 5, reason: id);
        expect(t.branch, v.$1, reason: id);
        expect(t.requires, v.$2, reason: id);
        expect(t.unlocksUnits, v.$3, reason: id);
        expect(t.implemented, isTrue, reason: id);
      });
      expect(tree.byId('armoured_warfare')!.unlocksUnits, [UnitType.lightTank, UnitType.mechanizedInfantry, UnitType.selfPropelledGun]);
    });

    test('a unit cannot be trained before its technology and can after it (with what the technology requires)', () {
      const unlocker = {
        UnitType.heavyTank: 'heavy_armour',
        UnitType.rocketLauncher: 'rocket_artillery',
        UnitType.lightTank: 'armoured_warfare',
        UnitType.mechanizedInfantry: 'armoured_warfare',
        UnitType.selfPropelledGun: 'armoured_warfare',
        UnitType.marines: 'amphibious_warfare',
        UnitType.carrier: 'naval_aviation',
      };
      unlocker.forEach((type, tech) {
        expect(ResearchRules.canTrain(stateWith({}), 'a', type), isFalse, reason: '${type.name} without research');
        expect(ResearchRules.canTrain(stateWith(withClosure(tech)), 'a', type), isTrue, reason: '${type.name} with $tech');
      });
    });

    test('armoured warfare gives the light tank, the mechanised infantry and the heavy tank what it gives the tank', () {
      final t = TechTree.standard.byId('armoured_warfare')!;
      for (final u in [UnitType.lightTank, UnitType.mechanizedInfantry, UnitType.heavyTank]) {
        expect(t.attackBonus[u], t.attackBonus[UnitType.tank], reason: u.name);
        expect(t.defenceBonus[u], t.defenceBonus[UnitType.tank], reason: u.name);
        expect(t.healthBonus[u], t.healthBonus[UnitType.tank], reason: u.name);
      }
    });

    test('the four are appended at the end of the tree and cost and take what their era says', () {
      final tree = TechTree.standard;
      for (final id in ['heavy_armour', 'rocket_artillery', 'naval_aviation', 'amphibious_warfare']) {
        final t = tree.byId(id)!;
        expect(t.turns, inInclusiveRange(EraRules.info(t.era).minTurns, EraRules.info(t.era).maxTurns), reason: id);
        for (final c in t.cost.entries) {
          expect(c.value, t.baseCost[c.key]! * EraRules.info(t.era).costFactor, reason: id);
        }
        expect(tree.technologies.indexWhere((x) => x.id == id), greaterThanOrEqualTo(59), reason: '$id comes after the 59 of before the concept');
      }
    });

    test('the AI ranks them: after the technologies they build on, before era VI (K-20)', () {
      const priority = ResearchModule.priority;
      int at(String id) => priority.indexOf(id);
      expect(at('heavy_armour'), greaterThan(at('armoured_warfare')));
      expect(at('rocket_artillery'), greaterThan(at('heavy_ordnance')));
      expect(at('naval_aviation'), greaterThan(at('naval_supremacy')));
      expect(at('amphibious_warfare'), greaterThan(at('naval_supremacy')));
      for (final id in ['heavy_armour', 'rocket_artillery', 'naval_aviation', 'amphibious_warfare']) {
        expect(at(id), isNonNegative, reason: id);
        expect(at(id), lessThan(at('computers')), reason: id);
      }
    });
  });

  group('the counter table rows of the new units (6.2.1 rule 11)', () {
    double m(UnitType a, UnitType d) => CounterTable.matchup(UnitSpecs.of(a), UnitSpecs.of(d));

    test('the armour units take the row of the tank: the anti-armour units and the helicopter are their counters', () {
      for (final t in [UnitType.heavyTank, UnitType.lightTank, UnitType.mechanizedInfantry]) {
        expect(m(UnitType.antiTankGun, t), 1.8, reason: t.name);
        expect(m(UnitType.tankDestroyer, t), 1.8, reason: t.name);
        expect(m(UnitType.attackHelicopter, t), 1.6, reason: t.name);
        expect(m(t, UnitType.soldierTroop), m(UnitType.tank, UnitType.soldierTroop), reason: t.name);
      }
    });

    test('the marines are footmen: the machine-gun team and the armour are their counters, they are strong against siege and anti-armour', () {
      expect(m(UnitType.marines, UnitType.cannon), m(UnitType.soldierTroop, UnitType.cannon));
      expect(m(UnitType.machineGunTeam, UnitType.marines), 1.4);
      expect(m(UnitType.tank, UnitType.marines), 1.3);
    });

    test('the carrier is a warship: the submarine hunts it (x1.6) and it fears the submarine (x0.5)', () {
      expect(m(UnitType.submarine, UnitType.carrier), 1.6);
      expect(m(UnitType.carrier, UnitType.submarine), 0.5);
    });
  });
}
