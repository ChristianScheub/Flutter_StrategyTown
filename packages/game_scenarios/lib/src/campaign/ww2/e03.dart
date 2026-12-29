import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import '../ww1/kit.dart';
import 'kit.dart';

/// The ridge and everything behind it.
const _ridge = Area(1, 1, 16, 24);

/// 3. Kasserine, February 1943: fall back to the ridge, then strike back with the reinforcements.
final kasserine = mission(
  id: 'ike_03',
  title: 'Kasserine',
  rows: (Sketch(44, 26)
        ..mountain(16, 1, 16, 24)
        ..grass(16, 6, 16, 8)
        ..grass(16, 17, 16, 19)
        ..mountain(32, 1, 34, 9)
        ..mountain(32, 17, 34, 24))
      .rows,
  sides: [
    player([
      library(4, 13),
      unit(UnitType.commander, 25, 13, 'army'),
      ...army(UnitType.motorizedInfantry, 29, 10, 16, wide: 2),
      ...army(UnitType.tank, 26, 10, 6, wide: 2),
      ...army(UnitType.antiTankGun, 24, 8, 4, wide: 2),
      ...army(UnitType.howitzer, 23, 16, 2, wide: 2),
      ...army(UnitType.selfPropelledGun, 24, 18, 1),
    ], techs: ww2Techs, stock: stock(wood: 0, stone: 0, iron: 0, food: 8000)),
    // The reinforcements attack as soon as they are there.
    directed('british', 'British reinforcements', const [], techs: ww2Techs, quietRounds: 0, otherwise: const Assault()),
    // The army advances as soon as it is there.
    directed('africa', 'Panzer Army Africa', const [], techs: ww2Techs, quietRounds: 0, otherwise: const Assault()),
  ],
  wars: const [War([you, 'africa']), War(['british', 'africa'])],
  alliances: const [Alliance([you, 'british'])],
  objectives: Objectives(
    places: const [
      NamedPlace('ridge', 15, 12, stages: {'back'}),
      NamedPlace('gap_north', 16, 7, stages: {'back'}),
      NamedPlace('gap_south', 16, 18, stages: {'back'}),
    ],
    stages: [
      const Stage('back', [Goal('back', GroupIn({'army'}, _ridge, min: 14))]),
      Stage('turn', const [Goal('turn', GroupBroken({'panzer'}, fewerThan: 5))], triggers: [
        Trigger('relief', const InStage('turn'), [
          Spawn('british', [
            ...wave(UnitType.motorizedInfantry, 1, 13, 8, wide: 2), ...wave(UnitType.tank, 1, 18, 4, wide: 2),
            ...wave(UnitType.howitzer, 1, 11, 2, wide: 1),
          ], tag: 'relief'),
        ], warning: 2),
      ]),
    ],
    triggers: [
      // Rommel's army comes through from the east, seen from the first round.
      Trigger('rommel', const RoundReached(1), [
        Spawn('africa', [...wave(UnitType.motorizedInfantry, 40, 6, 16, wide: 3), ...wave(UnitType.howitzer, 40, 16, 3, wide: 3)], tag: 'columns'),
        Spawn('africa', wave(UnitType.tank, 40, 12, 12, wide: 3), tag: 'panzer'),
      ], warning: 2),
    ],
    defeat: const [
      AllOf([InStage('back'), Not(GroupLeft({'army'}, min: 14))]),
      Not(Units(types: {UnitType.commander})),
    ],
    roundLimit: 55,
    stars: const [Goal('army', GroupLeft({'army'}, min: 16)), Goal('fast', ByRound(20))],
    locks: ww2Locks,
    hints: const [Hint('ridge', InStage('back'))],
  ),
);
