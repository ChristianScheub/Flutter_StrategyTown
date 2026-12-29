import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import '../ww1/kit.dart';
import 'kit.dart';

/// 1. Night raid: drone boats, then a submarine behind the line and a raiding party behind the base.
final nightRaid = mission(
  // (a new id since the island grew: the places of an old save would not fit this map)
  id: 'varga_01b',
  title: 'Night Raid',
  fogOfWar: true,
  rows: (Sketch(36, 22)
        ..water(14, 1, 34, 20)
        ..grass(1, 1, 13, 20)
        ..water(1, 20, 13, 20))
      .rows,
  sides: [
    player([
      library(6, 10), airbase(8, 12), Piece.building(BuildingType.defensiveTower, 12, 10, level: 2),
      // Two steps back from the western shore: the raiding party goes for him first.
      unit(UnitType.commander, 9, 10, 'commander'),
      for (final y in const [6, 10, 14]) Piece.unit(UnitType.destroyer, 15, y),
      Piece.unit(UnitType.warship, 16, 12),
      Piece.unit(UnitType.attackHelicopter, 8, 12), Piece.unit(UnitType.attackHelicopter, 8, 13),
      ...army(UnitType.marines, 10, 6, 8, wide: 2),
      Piece.unit(UnitType.samLauncher, 12, 9), Piece.building(BuildingType.harbour, 13, 16), Piece.unit(UnitType.samLauncher, 11, 11),
    ], techs: modernTechs, stock: stock(wood: 600, stone: 0, iron: 600, food: 5000)),
    // Whatever arrives attacks as soon as it is there.
    directed('league', 'Drone boats', const [], techs: modernTechs, quietRounds: 0, otherwise: const Assault()),
  ],
  wars: warWith(['league']),
  objectives: Objectives(
    places: const [
      NamedPlace('radar_tower', 12, 10, stages: {'boats', 'sub'}),
    ],
    stages: [
      const Stage('boats', [Goal('boats', AllOf([RoundReached(4), GroupBeaten('boats')]))]),
      // The raiding party has to be beaten too, however early the submarine went down.
      const Stage('sub', [Goal('sub', GroupBeaten('sub')), Goal('raid', GroupBeaten('raid'))], triggers: [
        // It comes in over the northern edge of the sea.
        Trigger('surface', InStage('sub'), [Spawn('league', [(UnitType.submarine, 26, 1)], tag: 'sub')], warning: 2),
      ]),
    ],
    triggers: [
      // Both waves come in from the open sea.
      Trigger('wave1', const RoundReached(1), [Spawn('league', wave(UnitType.seaDrone, 33, 6, 4, wide: 2), tag: 'boats')], warning: 2),
      Trigger('wave2', const RoundReached(2), [Spawn('league', wave(UnitType.seaDrone, 24, 20, 3), tag: 'boats')], warning: 2),
      // The raiding party lands on the western shore, behind the base, while the drone boats draw everybody east.
      Trigger('raid', const RoundReached(3), [Spawn('league', wave(UnitType.marines, 1, 9, 6, wide: 1), tag: 'raid')], warning: 2),
    ],
    defeat: const [Not(HeldPlace(12, 10)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 45,
    stars: const [Goal('marines', LostAtMost(2, units: [UnitType.marines])), Goal('fast', ByRound(24))],
    locks: modernLocks,
    hints: const [Hint('helicopters', InStage('boats'))],
  ),
);
