import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import '../ww1/kit.dart';
import 'kit.dart';

/// 3. Eyes and swarms: two armoured columns come down the valleys, and a third one breaks out while the drones are
/// far away.
final swarms = mission(
  id: 'varga_03',
  title: 'Eyes and Swarms',
  fogOfWar: true,
  rows: (Sketch(36, 24)
        ..mountain(14, 7, 30, 8)
        ..mountain(14, 15, 30, 16)
        ..food(2, 9, 3, 14))
      .rows,
  sides: [
    player([
      // The airfields lie well forward: from behind the city the drones hardly reach the columns.
      city(5, 12, level: 4), library(4, 12), barracks(5, 10), airbase(10, 12), airbase(10, 15), farm(2, 10), farm(2, 12), farm(2, 13),
      unit(UnitType.commander, 8, 12, 'commander'),
      ...block(UnitType.reconDrone, 7, 3, 4, wide: 4),
      ...block(UnitType.combatDrone, 7, 17, 8, wide: 4),
      ...block(UnitType.droneSwarm, 7, 19, 8, wide: 4),
      ...army(UnitType.motorizedInfantry, 10, 8, 10, wide: 2),
      ...army(UnitType.mainBattleTank, 9, 12, 4, wide: 1),
      ...army(UnitType.antiTankGun, 12, 10, 4, wide: 1),
    ], techs: modernTechs, stock: stock(wood: 600, stone: 600, iron: 600, food: 6000)),
    // Attacks as soon as it is there.
    directed('ridge', 'First column', const [], techs: modernTechs, quietRounds: 0, otherwise: const Assault()),
    // Attacks as soon as it is there.
    directed('ford', 'Second column', const [], techs: modernTechs, quietRounds: 0, otherwise: const Assault()),
    // Attacks as soon as it is there.
    directed('third', 'Third column', const [], techs: modernTechs, quietRounds: 0, otherwise: const Assault()),
  ],
  wars: warWith(['ridge', 'ford', 'third']),
  objectives: Objectives(
    stages: [
      const Stage('columns', [Goal('columns', AllOf([GroupBeaten('ridgeColumn'), GroupBeaten('fordColumn')]))]),
      Stage('breakout', const [Goal('breakout', GroupBeaten('breakout'))], triggers: [
        Trigger('out', const InStage('breakout'), [
          Spawn('third', [
            ...wave(UnitType.mainBattleTank, 34, 6, 3, wide: 1), ...wave(UnitType.motorizedInfantry, 34, 9, 4, wide: 1),
            ...wave(UnitType.howitzer, 34, 13, 2, wide: 1), ...wave(UnitType.mobileFlak, 34, 4, 2, wide: 1),
          ], tag: 'breakout'),
        ], warning: 2),
        // The column was not alone: while everybody looks east, a raiding party comes in at the western edge, next to
        // the city. An army that is all out after the columns cannot get back in time.
        Trigger('raid', const AllOf([InStage('breakout'), StageAge(1)]), [
          Spawn('third', wave(UnitType.motorizedInfantry, 1, 9, 8, wide: 1), tag: 'raid'),
        ], warning: 2),
      ]),
    ],
    triggers: [
      // Both columns drive in over the eastern edge.
      Trigger('ridge', const RoundReached(1), [
        Spawn('ridge', [...wave(UnitType.mainBattleTank, 34, 3, 5, wide: 1), ...wave(UnitType.motorizedInfantry, 34, 5, 4, wide: 1)], tag: 'ridgeColumn'),
      ], warning: 2),
      Trigger('ford', const RoundReached(4), [
        Spawn('ford', [
          ...wave(UnitType.mainBattleTank, 33, 17, 5, wide: 1), ...wave(UnitType.motorizedInfantry, 34, 19, 4, wide: 1),
          ...wave(UnitType.mobileFlak, 34, 15, 2, wide: 1),
        ], tag: 'fordColumn'),
      ], warning: 2),
    ],
    defeat: const [Not(HeldPlace(5, 12)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 55,
    stars: const [Goal('drones', LostAtMost(8, units: [UnitType.reconDrone, UnitType.combatDrone, UnitType.droneSwarm])), Goal('fast', ByRound(40))],
    locks: modernLocks,
    notices: const [Notice('airfields', Not(RoundReached(2)), at: Position(x: 10, y: 12))],
    hints: const [Hint('flak', InStage('columns'))],
  ),
);
