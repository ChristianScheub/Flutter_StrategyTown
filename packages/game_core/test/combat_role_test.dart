import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

Unit make(UnitType type) => UnitFactory.createUnit(type, const Position(x: 0, y: 0), ownerID: 'a');

/// Armed, as section 6.2.1 rule 7 of the arsenal concept defines it: the unit that `UnitFactory.createUnit`
/// makes has an attack above 0 (the knight, the soldier troop and the archer are hand-written classes whose
/// spec row says 0), except the commander and the virtual tower, which are named by type.
bool armed(UnitType type) =>
    type != UnitType.commander && type != UnitType.virtualTower && (make(type).combatCapability?.attackValue ?? 0) > 0;

void main() {
  group('CombatRole', () {
    test('there are 19 roles with these names', () {
      expect(CombatRole.values.map((r) => r.name).toSet(), {
        'footman', 'pikeman', 'ranged', 'machineGun', 'antiArmour', 'cavalry', 'siege', 'gas', 'armour', 'helicopter',
        'fighter', 'bomber', 'drone', 'warship', 'escort', 'submarine', 'infiltrator', 'missile', 'none',
      });
      expect(CombatRole.values, hasLength(19));
    });

    test('every unit type of today has the role of the table of section 6.3 (stage 0)', () {
      const expected = <CombatRole, List<UnitType>>{
        CombatRole.cavalry: [UnitType.knight, UnitType.rider, UnitType.dragoon],
        CombatRole.footman: [UnitType.soldierTroop, UnitType.mercenary, UnitType.paratrooper],
        CombatRole.ranged: [UnitType.archer, UnitType.musketeer],
        CombatRole.siege: [UnitType.ram, UnitType.cannon],
        CombatRole.armour: [UnitType.tank],
        CombatRole.warship: [UnitType.warship, UnitType.galleon, UnitType.cruiser, UnitType.flakCruiser],
        CombatRole.fighter: [UnitType.fighter],
        CombatRole.bomber: [UnitType.bomber, UnitType.patrolBomber],
        CombatRole.none: [
          UnitType.settler, UnitType.farmer, UnitType.lumberjack, UnitType.miner, UnitType.commander,
          UnitType.scoutBoat, UnitType.fishingBoat, UnitType.minelayer, UnitType.minesweeper, UnitType.scoutPlane,
          UnitType.transportPlane, UnitType.architect, UnitType.virtualTower,
        ],
      };
      final seen = <UnitType>{};
      expected.forEach((role, types) {
        for (final t in types) {
          expect(UnitSpecs.of(t).role, role, reason: t.name);
          expect(seen.add(t), isTrue, reason: '${t.name} is listed twice');
        }
      });
      expect(seen, UnitType.values.take(31).toSet(), reason: 'every one of the 31 types of today has a row');
    });

    test('the six units that stage 1 adds have the roles of the table of section 6.3', () {
      const expected = {
        UnitType.pikeman: CombatRole.pikeman,
        UnitType.machineGunTeam: CombatRole.machineGun,
        UnitType.antiTankGun: CombatRole.antiArmour,
        UnitType.tankDestroyer: CombatRole.antiArmour,
        UnitType.mobileFlak: CombatRole.ranged,
        UnitType.attackHelicopter: CombatRole.helicopter,
      };
      expected.forEach((type, role) => expect(UnitSpecs.of(type).role, role, reason: type.name));
      expect(UnitType.values.skip(31).toSet(), expected.keys.toSet());
    });

    test('a unit type of today has a role other than none exactly when it is armed', () {
      for (final t in UnitType.values) {
        expect(UnitSpecs.of(t).role != CombatRole.none, armed(t), reason: t.name);
      }
    });

    test('the roles that no unit type has yet are still values of the enum (and rows of the table)', () {
      final used = {for (final t in UnitType.values) UnitSpecs.of(t).role};
      final unused = CombatRole.values.toSet().difference(used);
      expect(unused.map((r) => r.name), unorderedEquals([
        'gas', 'drone', 'escort', 'submarine', 'infiltrator', 'missile',
      ]));
    });

    test('the default role of a spec is none', () {
      const spec = UnitSpec(name: 'x', emoji: 'x', color: 0, foodCost: 0);
      expect(spec.role, CombatRole.none);
    });
  });
}
