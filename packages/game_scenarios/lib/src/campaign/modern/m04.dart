import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import '../ww1/kit.dart';
import 'kit.dart';

/// 4. Silent depths: hunt the submarine pack, and sink the missile boat that surfaces by the port.
final depths = mission(
  id: 'varga_04',
  title: 'Silent Depths',
  fogOfWar: true,
  rows: (Sketch(34, 22)
        ..water(4, 1, 32, 20)
        ..grass(14, 6, 15, 8)
        ..grass(20, 13, 21, 15))
      .rows,
  sides: [
    player([
      library(2, 11), airbase(2, 8),
      unit(UnitType.commander, 2, 13, 'commander'),
      for (final y in const [6, 9, 12, 15]) Piece.unit(UnitType.destroyer, 7, y),
      for (final y in const [7, 10, 13, 16]) Piece.unit(UnitType.unmannedSubmarine, 8, y),
      Piece.unit(UnitType.attackHelicopter, 2, 8), Piece.unit(UnitType.attackHelicopter, 2, 7), Piece.unit(UnitType.attackHelicopter, 2, 9),
      Piece.unit(UnitType.cruiser, 6, 11),
      for (final y in const [8, 10, 12, 14]) Piece.unit(UnitType.fishingBoat, 5, y, tag: 'supply'),
    ], techs: modernTechs, stock: stock(wood: 0, stone: 0, iron: 0, food: 4000)),
    scripted('pack', 'Submarine pack', SeatRole.assault, const [], modernTechs, enemyFood),
    scripted('boomer', 'Missile sub', SeatRole.guard, const [], modernTechs, enemyFood),
    scripted('boats', 'Drone boats', SeatRole.assault, const [], modernTechs, enemyFood),
  ],
  wars: warWith(['pack', 'boomer', 'boats']),
  objectives: Objectives(
    stages: const [
      Stage('hunt', [Goal('hunt', AllOf([RoundReached(8), GroupBeaten('pack')]))]),
      Stage('missile', [Goal('missile', GroupBeaten('boomer')), Goal('drones', GroupBeaten('drones'))]),
    ],
    triggers: [
      // The pack comes in from the open sea, in the east.
      Trigger('first', const RoundReached(1), [Spawn('pack', wave(UnitType.submarine, 32, 4, 7, wide: 1), tag: 'pack')], warning: 2),
      Trigger('second', const RoundReached(6), [
        Spawn('pack', [...wave(UnitType.submarine, 32, 8, 3, wide: 1), ...wave(UnitType.unmannedSubmarine, 32, 11, 4, wide: 1)], tag: 'pack'),
      ], warning: 2),
      // The missile submarine comes in over the edge of the sea, and the drone boats with it.
      Trigger('surface', const RoundReached(16), [
        const Spawn('boomer', [(UnitType.missileSubmarine, 30, 1)], tag: 'boomer'),
        Spawn('boats', wave(UnitType.seaDrone, 32, 3, 12, wide: 1), tag: 'drones'),
      ], warning: 2),
    ],
    // It makes for the port; fired on, it goes after whoever shoots.
    orders: const [
      Order('boomer', Assault(), when: GroupStruck({'boomer'})),
      Order('boomer', Hold(Area(16, 3, 16, 3))),
    ],
    named: {'supply'},
    defeat: const [Not(GroupLeft({'supply'}, min: 2)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 55,
    stars: const [Goal('supply', GroupLeft({'supply'}, min: 4)), Goal('escorts', LostAtMost(5, units: [UnitType.destroyer, UnitType.unmannedSubmarine]))],
    locks: modernLocks,
    hints: const [Hint('sonar', InStage('hunt'))],
  ),
);
