import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// Central research and training only. No scenario overrides (section 6.10).
const rows = [
  ('American Civil War', 4, [UnitType.musketeer, UnitType.machineGunTeam, UnitType.cannon, UnitType.howitzer, UnitType.dragoon, UnitType.cruiser, UnitType.minelayer, UnitType.airship],
    [CombatRole.ranged, CombatRole.machineGun, CombatRole.siege, CombatRole.cavalry, CombatRole.warship, CombatRole.bomber]),
  ('First World War', 5, [UnitType.tank, UnitType.armouredCar, UnitType.motorizedInfantry, UnitType.machineGunTeam, UnitType.howitzer, UnitType.gasArtillery, UnitType.airship, UnitType.submarine, UnitType.scoutPlane, UnitType.fighter, UnitType.bomber],
    [CombatRole.armour, CombatRole.footman, CombatRole.machineGun, CombatRole.siege, CombatRole.gas, CombatRole.bomber, CombatRole.submarine, CombatRole.fighter]),
  ('Europe 2020', 2, [UnitType.soldierTroop, UnitType.archer, UnitType.rider, UnitType.ram, UnitType.legionary, UnitType.galley],
    [CombatRole.footman, CombatRole.ranged, CombatRole.cavalry, CombatRole.siege, CombatRole.warship]),
  ('Rome and Hannibal', 2, [UnitType.soldierTroop, UnitType.archer, UnitType.rider, UnitType.knight, UnitType.ram, UnitType.legionary, UnitType.warElephant, UnitType.catapult, UnitType.galley, UnitType.pikeman],
    [CombatRole.footman, CombatRole.ranged, CombatRole.cavalry, CombatRole.siege, CombatRole.pikeman, CombatRole.warship]),
  ('Medieval Europe', 2, [UnitType.knight, UnitType.soldierTroop, UnitType.archer, UnitType.mercenary, UnitType.rider, UnitType.ram, UnitType.pikeman, UnitType.catapult, UnitType.galley],
    [CombatRole.cavalry, CombatRole.footman, CombatRole.ranged, CombatRole.pikeman, CombatRole.siege, CombatRole.warship]),
  ('Napoleon', 4, [UnitType.musketeer, UnitType.dragoon, UnitType.cannon, UnitType.knight, UnitType.rider, UnitType.warship, UnitType.galleon, UnitType.partisan],
    [CombatRole.ranged, CombatRole.cavalry, CombatRole.siege, CombatRole.warship, CombatRole.infiltrator]),
  ('Jet age', 5, [UnitType.jetFighter, UnitType.jetBomber, UnitType.heavyBomber, UnitType.strikeFighter, UnitType.aswHelicopter, UnitType.transportHelicopter],
    [CombatRole.fighter, CombatRole.bomber, CombatRole.escort, CombatRole.none]),
  ('Iraq 2003', 6, [UnitType.mainBattleTank, UnitType.attackHelicopter, UnitType.combatDrone, UnitType.reconDrone, UnitType.stealthBomber, UnitType.cruiseMissile, UnitType.specialForces, UnitType.awacs, UnitType.samLauncher, UnitType.mobileRadar, UnitType.tankDestroyer],
    [CombatRole.armour, CombatRole.helicopter, CombatRole.drone, CombatRole.bomber, CombatRole.missile, CombatRole.infiltrator, CombatRole.ranged, CombatRole.antiArmour]),
  ('Modern Europe', 6, [UnitType.mainBattleTank, UnitType.attackHelicopter, UnitType.combatDrone, UnitType.stealthFighter, UnitType.specialForces, UnitType.spy, UnitType.awacs, UnitType.cruiseMissile, UnitType.samLauncher, UnitType.mobileRadar, UnitType.tank, UnitType.howitzer, UnitType.rocketLauncher],
    [CombatRole.armour, CombatRole.helicopter, CombatRole.drone, CombatRole.fighter, CombatRole.infiltrator, CombatRole.missile, CombatRole.siege, CombatRole.ranged]),
  ('Modern world powers', 6, [UnitType.droneSwarm, UnitType.combatDrone, UnitType.seaDrone, UnitType.unmannedSubmarine, UnitType.stealthFighter, UnitType.stealthBomber, UnitType.nuclearSubmarine, UnitType.missileSubmarine, UnitType.carrier, UnitType.cruiseMissile, UnitType.ballisticMissile, UnitType.icbm, UnitType.nuclearWarhead, UnitType.mainBattleTank, UnitType.samLauncher, UnitType.awacs],
    [CombatRole.drone, CombatRole.submarine, CombatRole.missile, CombatRole.armour, CombatRole.fighter, CombatRole.bomber, CombatRole.warship, CombatRole.ranged]),
];

void main() {
  final tree = {for (final tech in TechTree.standard.technologies) tech.id: tech};
  for (final (name, era, units, roles) in rows) {
    test(name, () {
      final seed = EraPresets.techsFor(era);
      for (final type in units) {
        final closure = <String>{};
        void visit(String id) {
          if (!closure.add(id)) return;
          final tech = tree[id]!;
          for (final prerequisite in tech.requires) {
            visit(prerequisite);
          }
          expect(tech.era, lessThanOrEqualTo(era), reason: '$type requires $id via $closure');
        }
        for (final tech in tree.values.where((t) => t.unlocksUnits.contains(type))) {
          visit(tech.id);
        }
        final state = GameState.empty().copyWith(research: {'p': PlayerResearch(completed: {...seed, ...closure})});
        expect(ResearchRules.canTrain(state, 'p', type), isTrue, reason: '$type needs ${closure.where((id) => !seed.contains(id))}');
      }
      expect(units.map((t) => UnitSpecs.of(t).role), containsAll(roles));
    });
  }
}
