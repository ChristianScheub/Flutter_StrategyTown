import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import '../ww1/kit.dart';
import 'kit.dart';

/// 1. Night raid: drone boats, then a submarine behind the line and a raiding party behind the base.
final nightRaid = mission(
  id: 'varga_01',
  title: 'Night Raid',
  fogOfWar: true,
  rows: (Sketch(32, 22)
        ..water(10, 1, 30, 20)
        ..grass(1, 1, 9, 20)
        ..water(1, 20, 9, 20))
      .rows,
  sides: [
    player([
      library(2, 10), airbase(4, 12), tower(8, 10),
      unit(UnitType.commander, 3, 10, 'commander'),
      for (final y in const [6, 10, 14]) Piece.unit(UnitType.destroyer, 11, y),
      Piece.unit(UnitType.warship, 12, 12),
      Piece.unit(UnitType.attackHelicopter, 4, 12), Piece.unit(UnitType.attackHelicopter, 4, 13),
      ...army(UnitType.marines, 6, 6, 8, wide: 2),
      Piece.unit(UnitType.samLauncher, 8, 9), Piece.building(BuildingType.harbour, 9, 16), Piece.unit(UnitType.samLauncher, 7, 11),
    ], techs: modernTechs, stock: stock(wood: 600, stone: 0, iron: 600, food: 5000)),
    scripted('league', 'Drone boats', SeatRole.assault, const [], modernTechs, enemyFood),
  ],
  wars: warWith(['league']),
  objectives: Objectives(
    places: const [
      NamedPlace('radar_tower', 8, 10, stages: {'boats', 'sub'}),
    ],
    stages: [
      const Stage('boats', [Goal('boats', AllOf([RoundReached(4), GroupBeaten('boats')]))]),
      // The raiding party has to be beaten too, however early the submarine went down.
      const Stage('sub', [Goal('sub', GroupBeaten('sub')), Goal('raid', GroupBeaten('raid'))], triggers: [
        // It comes in over the northern edge of the sea.
        Trigger('surface', InStage('sub'), [Spawn('league', [(UnitType.submarine, 22, 1)], tag: 'sub')], warning: 2),
      ]),
    ],
    triggers: [
      // Both waves come in from the open sea.
      Trigger('wave1', const RoundReached(1), [Spawn('league', wave(UnitType.seaDrone, 29, 6, 5, wide: 2), tag: 'boats')], warning: 2),
      Trigger('wave2', const RoundReached(2), [Spawn('league', wave(UnitType.seaDrone, 20, 20, 4), tag: 'boats')], warning: 2),
      // The raiding party lands on the western shore, behind the base, while the drone boats draw everybody east.
      Trigger('raid', const RoundReached(3), [Spawn('league', wave(UnitType.motorizedInfantry, 1, 9, 6, wide: 1), tag: 'raid')], warning: 2),
    ],
    defeat: const [Not(HeldPlace(8, 10)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 45,
    stars: const [Goal('marines', LostAtMost(2, units: [UnitType.marines])), Goal('fast', ByRound(24))],
    locks: modernLocks,
    hints: const [Hint('helicopters', InStage('boats'))],
  ),
);
