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
      // The airfield is on the islet: from the port the helicopters reach no submarine. More drone boats answer that.
      library(2, 11), airbase(15, 8),
      unit(UnitType.commander, 2, 13, 'commander'),
      for (final y in const [6, 9, 12, 15]) Piece.unit(UnitType.destroyer, 7, y),
      for (final y in const [7, 10, 13, 16]) Piece.unit(UnitType.unmannedSubmarine, 8, y),
      for (var i = 0; i < 3; i++) Piece.unit(UnitType.attackHelicopter, 15, 8),
      Piece.unit(UnitType.cruiser, 6, 11),
      for (final y in const [8, 10, 12, 14]) Piece.unit(UnitType.fishingBoat, 5, y, tag: 'supply'),
      // The enemy hits harder than it used to: more men for the player.
      Piece.unit(UnitType.destroyer, 6, 5),
      Piece.unit(UnitType.destroyer, 6, 8),
    ], techs: modernTechs, stock: stock(wood: 0, stone: 0, iron: 0, food: 4000)),
    // Attacks as soon as it is there.
    directed('pack', 'Submarine pack', const [], techs: modernTechs, quietRounds: 0, otherwise: const Assault()),
    // Holds its place; whatever moves has an order.
    directed('boomer', 'Missile sub', const [], techs: modernTechs, otherwise: const Stand()),
    // Attacks as soon as it is there.
    directed('boats', 'Drone boats', const [], techs: modernTechs, quietRounds: 0, otherwise: const Assault()),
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
        Spawn('boats', wave(UnitType.seaDrone, 32, 3, 16, wide: 1), tag: 'drones'),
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
    notices: const [Notice('airfield', Not(RoundReached(2)), at: Position(x: 15, y: 8))],
    hints: const [Hint('sonar', InStage('hunt'))],
  ),
);
