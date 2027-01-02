import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import '../ww1/kit.dart';
import 'kit.dart';

const _relay = (20, 6);

/// 6. Blind sky: no drones until the relay tower is taken; then they come back, and an armoured brigade with them.
final blindSky = mission(
  id: 'varga_06',
  title: 'Blind Sky',
  fogOfWar: true,
  rows: (Sketch(38, 24)
        ..forest(12, 3, 18, 10)
        ..forest(12, 14, 18, 21)
        ..mountain(28, 1, 29, 9)
        ..mountain(28, 15, 29, 22))
      .rows,
  sides: [
    player([
      library(2, 12), airbase(4, 12),
      unit(UnitType.commander, 4, 14, 'commander'),
      ...army(UnitType.motorizedInfantry, 7, 6, 14, wide: 2),
      ...army(UnitType.marines, 7, 15, 6, wide: 2),
      ...army(UnitType.mainBattleTank, 9, 9, 6, wide: 2),
      ...army(UnitType.antiTankGun, 6, 8, 4, wide: 1),
      // The enemy hits harder than it used to: more men for the player.
      Piece.unit(UnitType.marines, 6, 14, tag: 'army'),
    ], techs: modernTechs, stock: stock(wood: 0, stone: 0, iron: 0, food: 11000)),
    // Holds its place; whatever moves has an order.
    directed('ambush', 'Ambush teams', [
      tower(_relay.$1, _relay.$2),
      ...block(UnitType.motorizedInfantry, 17, 4, 5, wide: 1, tag: 'ambushers'),
      ...block(UnitType.motorizedInfantry, 17, 15, 5, wide: 1, tag: 'ambushers'),
      ...block(UnitType.antiTankGun, 21, 5, 4, wide: 2, tag: 'ambushers'),
    ], techs: modernTechs, otherwise: const Stand()),
    // Holds its place; whatever moves has an order.
    directed('jammer', 'Jamming post', [
      ...block(UnitType.motorizedInfantry, 33, 10, 6, wide: 2, tag: 'post'),
      ...block(UnitType.samLauncher, 34, 13, 2, wide: 1, tag: 'post'),
      ...block(UnitType.mobileRadar, 35, 11, 2, wide: 1, tag: 'post'),
    ], techs: modernTechs, otherwise: const Stand()),
    // Attacks as soon as it is there.
    directed('brigade', 'Armoured brigade', const [], techs: modernTechs, quietRounds: 0, otherwise: const Assault()),
  ],
  wars: warWith(['ambush', 'jammer', 'brigade']),
  objectives: Objectives(
    places: const [
      NamedPlace('relay_tower', 20, 6, stages: {'relay'}),
      NamedPlace('jamming_post', 34, 11, stages: {'post'}, hidden: true),
    ],
    stages: [
      // Taking the tower counts, and so does bringing it down.
      Stage('relay', [Goal('relay', Not(HeldPlace(_relay.$1, _relay.$2, side: 'ambush')))]),
      Stage('post', const [Goal('post', AllOf([GroupBeaten('post'), GroupBeaten('brigadeGroup')]))], triggers: [
        // The engineers put a strip behind the taken tower: from there the drones reach the whole far side.
        const Trigger('strip', InStage('post'), [Lay(20, 7, level: 4)]),
        Trigger('eyes', const InStage('post'), [
          Spawn('you', [...wave(UnitType.reconDrone, 1, 6, 5, wide: 1), ...wave(UnitType.combatDrone, 1, 15, 6, wide: 1)], tag: 'drones'),
          Spawn('brigade', [
            ...wave(UnitType.mainBattleTank, 36, 1, 12, wide: 1), ...wave(UnitType.motorizedInfantry, 36, 13, 11, wide: 1),
            ...wave(UnitType.howitzer, 37, 11, 2, wide: 1), ...wave(UnitType.rocketLauncher, 37, 5, 2, wide: 1),
          ], tag: 'brigadeGroup'),
          // While everybody looks east, a party makes for the headquarters itself, from the western edge.
          Spawn('brigade', wave(UnitType.motorizedInfantry, 1, 14, 3, wide: 1), tag: 'west'),
        ], warning: 2),
      ]),
    ],
    orders: const [
      Order('brigade', Hold(Area(4, 14, 4, 14)), groups: {'west'}),
      Order('jammer', Assault(), groups: {'post'}, when: GroupStruck({'post'})),
      Order('ambush', Assault(), groups: {'ambushers'}, when: AnyOf([GroupIn({'army'}, Area(12, 1, 24, 22)), GroupStruck({'ambushers'})])),
    ],
    defeat: const [Not(Units(min: 12)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 65,
    stars: const [Goal('army', LostAtMost(24, units: [UnitType.motorizedInfantry, UnitType.marines, UnitType.mainBattleTank, UnitType.antiTankGun])), Goal('fast', ByRound(46))],
    locks: modernLocks,
    notices: const [Notice('strip', Fired('strip'), at: Position(x: 20, y: 7))],
    hints: const [Hint('blind', InStage('relay'))],
  ),
);
