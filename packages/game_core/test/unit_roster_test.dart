import 'package:game_core/game_core.dart';
import 'package:test/test.dart';
import 'package:game_core/testing/unit_unlocker.dart' show free;

/// R-24 of the arsenal concept (roster integrity). Every unit type has
///  - a combat role (`UnitSpec.role`; the type system gives every row one),
///  - a trainer: a building class that lists it in `trainableUnits` and prices it above 0,
///  - a technology that unlocks it (`unit_unlocker_test.dart` has the list of the free types),
///  - and, when it is armed (and not expendable: no unit is, before stage 7), a role other than `none`,
///    a mastery line and a veteran group.
/// The exemption lists below are the whole set of exceptions; a new entry needs a comment that says why.

/// Types that no trainer lists.
const untrained = <UnitType, String>{
  UnitType.virtualTower: 'a stand-in of a tower in a fight, never trained and not created by `UnitFactory`',
};

/// Types that several trainers list: the fortress trains the line soldiers and knights of the barracks and what follows
/// them, priced as a barracks of level 3; a city hires the infantry after the mercenary.
const trainedAt = <UnitType, int>{
  UnitType.archer: 2,
  UnitType.soldierTroop: 2,
  UnitType.knight: 2,
  UnitType.tank: 2,
  UnitType.heavyTank: 2,
  UnitType.mainBattleTank: 2,
  UnitType.musketeer: 3,
  UnitType.machineGunTeam: 2,
  UnitType.motorizedInfantry: 3,
  UnitType.mechanizedInfantry: 3,
};

/// Armed (attack above 0 in the created unit) types without a mastery line or a veteran group: the definition of
/// "armed" (section 6.2.1 rule 7) already leaves out the commander and the virtual tower, so the list is empty.
const noLineOrGroup = <UnitType>{};

Unit make(UnitType type) => UnitFactory.createUnit(type, const Position(x: 0, y: 0), ownerID: 'a');

/// Every kind of building that trains units, with the level at which it lists all its types.
List<UnitTrainer> trainers() => [
      Building.create(BuildingType.cityCenter, const Position(x: 0, y: 0), ownerID: 'a') as UnitTrainer,
      Barracks(id: 'barracks', position: const Position(x: 1, y: 0), level: 3, ownerID: 'a'),
      Building.create(BuildingType.fortress, const Position(x: 2, y: 0), ownerID: 'a') as UnitTrainer,
      Building.create(BuildingType.harbour, const Position(x: 3, y: 0), ownerID: 'a') as UnitTrainer,
      Building.create(BuildingType.missileSilo, const Position(x: 5, y: 0), ownerID: 'a') as UnitTrainer,
      Building.create(BuildingType.airfield, const Position(x: 4, y: 0), ownerID: 'a') as UnitTrainer,
    ];

bool armed(UnitType type) =>
    type != UnitType.commander && type != UnitType.virtualTower && (make(type).combatCapability?.attackValue ?? 0) > 0;

void main() {
  group('unit roster (R-24)', () {
    test('every unit type has a role', () {
      for (final t in UnitType.values) {
        expect(CombatRole.values, contains(UnitSpecs.of(t).role), reason: t.name);
      }
    });

    test('every unit type has a trainer that prices it above 0, apart from the exempt list', () {
      final all = trainers();
      for (final t in UnitType.values) {
        final listing = [for (final tr in all) if (tr.trainableUnits.contains(t)) tr];
        if (untrained.containsKey(t)) {
          expect(listing, isEmpty, reason: '${t.name} is on the list of untrained types');
          continue;
        }
        expect(listing, isNotEmpty, reason: '${t.name} is listed by no trainer');
        expect(listing.length, trainedAt[t] ?? 1, reason: '${t.name}: ${listing.map((e) => e.runtimeType)}');
        for (final tr in listing) {
          expect(tr.canTrainUnit(t), isTrue, reason: '${t.name} at ${tr.runtimeType}');
          final cost = tr.getTrainingCost(t);
          expect(cost.values.any((v) => v > 0), isTrue, reason: '${t.name} at ${tr.runtimeType} costs nothing');
        }
      }
    });

    test('every unit type has a technology that unlocks it or is on the list of free types of unit_unlocker_test', () {
      for (final t in UnitType.values) {
        final unlocked = TechTree.standard.technologies.any((tech) => tech.unlocksUnits.contains(t));
        expect(unlocked, !free.containsKey(t), reason: t.name);
      }
    });

    test('every armed unit type has a role other than none, a mastery line and a veteran group', () {
      for (final t in UnitType.values) {
        if (UnitSpecs.of(t).expendable) {
          expect(UnitSpecs.of(t).role, CombatRole.missile);
          expect(MasteryRules.lineOf(t), isNull);
          continue;
        }
        if (!armed(t) || noLineOrGroup.contains(t)) continue;
        expect(UnitSpecs.of(t).role, isNot(CombatRole.none), reason: '${t.name} has no role');
        expect(MasteryRules.lineOf(t), isNotNull, reason: '${t.name} has no mastery line');
        expect(VeteranRules.groupOf(t), isNotNull, reason: '${t.name} has no veteran group');
      }
    });

    test('the other way round: a spy is the sole unarmed non-missile with a role', () {
      for (final t in UnitType.values) {
        if (UnitSpecs.of(t).role == CombatRole.none || UnitSpecs.of(t).expendable) continue;
        expect(armed(t), t != UnitType.spy, reason: t.name);
      }
    });
  });
}
