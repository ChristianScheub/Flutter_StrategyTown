import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'kit.dart';

/// The village behind the marsh.
const _village = (33, 12);

/// 3. The Saint-Gond marshes, September 1914: stop the columns on the causeways, then break the Guard and take the
/// village behind the marsh. Posts wait beyond the causeways: the army that runs after whoever is nearest strings out
/// over the marsh and runs into them one by one.
final saintGond = mission(
  id: 'foch_03',
  title: 'The Saint-Gond Marshes',
  rows: (Sketch(40, 26)
        ..water(18, 1, 22, 24)
        ..grass(18, 5, 22, 5)
        ..grass(18, 12, 22, 12)
        ..grass(18, 19, 22, 19)
        ..forest(2, 2, 5, 23))
      .rows,
  sides: [
    player([
      library(8, 12),
      unit(UnitType.commander, 10, 12, 'army'),
      ...army(UnitType.soldierTroop, 13, 4, 5, wide: 1),
      ...army(UnitType.soldierTroop, 13, 10, 5, wide: 1),
      ...army(UnitType.soldierTroop, 13, 17, 5, wide: 1),
      ...army(UnitType.machineGunTeam, 16, 5, 1), ...army(UnitType.machineGunTeam, 16, 11, 2, wide: 1),
      ...army(UnitType.machineGunTeam, 16, 19, 2, wide: 1),
      ...army(UnitType.cannon, 14, 8, 2, wide: 1), ...army(UnitType.cannon, 14, 15, 2, wide: 1),
      ...army(UnitType.dragoon, 9, 14, 3, wide: 3),
      // The enemy hits harder than it used to: more men for the player.
      for (final (x, y) in const [(13, 9), (14, 10)]) Piece.unit(UnitType.cannon, x, y, tag: 'army'),
    ], techs: ww1Techs, stock: stock(wood: 0, stone: 0, iron: 0, food: 4000)),
    // The columns attack as soon as they are there.
    directed('second', 'Second Army', const [], techs: ww1Techs, quietRounds: 0, otherwise: const Assault()),
    // The Guard attacks as soon as it is there.
    directed('guard', 'Guard division', const [], techs: ww1Techs, quietRounds: 0, otherwise: const Assault()),
    // Posts and garrison behind the marsh.
    directed('village', 'Village garrison', [
      house(_village.$1, _village.$2),
      // Posts where the causeways come out of the marsh: whoever runs over one of them runs into their fire.
      for (final y in const [5, 12, 19]) ...[
        ...block(UnitType.machineGunTeam, 28, y - 1, 2, wide: 1, tag: 'exits'),
        Piece.unit(UnitType.cannon, 29, y, tag: 'exits'),
      ],
      ...block(UnitType.soldierTroop, 31, 10, 4, wide: 1, tag: 'garrison'),
      ...block(UnitType.soldierTroop, 35, 11, 2, wide: 1, tag: 'garrison'),
      Piece.unit(UnitType.machineGunTeam, 32, 9, tag: 'garrison'), Piece.unit(UnitType.machineGunTeam, 32, 15, tag: 'garrison'),
    ], techs: ww1Techs),
  ],
  wars: warWith(['second', 'guard', 'village']),
  objectives: Objectives(
    places: const [
      NamedPlace('marsh_village', 33, 12, stages: {'village'}),
      NamedPlace('middle_causeway', 20, 12, stages: {'guard'}),
    ],
    stages: [
      const Stage('guard', [Goal('guard', GroupBeaten('guardDivision'))]),
      // Taking it counts, and so does shooting it down.
      Stage('village', [Goal('village', Not(HeldPlace(_village.$1, _village.$2, side: 'village')))]),
    ],
    triggers: [
      // The columns march in over the far edge, and more behind them.
      Trigger('first', const RoundReached(1), warning: 2, [
        Spawn('second', [
          ...wave(UnitType.soldierTroop, 37, 4, 4, wide: 2),
          ...wave(UnitType.soldierTroop, 37, 11, 4, wide: 2),
          ...wave(UnitType.soldierTroop, 37, 18, 4, wide: 2),
        ], tag: 'columns'),
      ]),
      Trigger('second', const RoundReached(3), warning: 2, [
        Spawn('second', [
          ...wave(UnitType.soldierTroop, 36, 5, 3, wide: 3),
          ...wave(UnitType.soldierTroop, 36, 18, 3, wide: 3),
          ...wave(UnitType.cannon, 37, 20, 2, wide: 2),
        ], tag: 'columns'),
      ]),
      // The Guard comes round the southern edge.
      Trigger('guardBreaks', const RoundReached(6), warning: 2, [
        Spawn('guard', [...wave(UnitType.soldierTroop, 14, 23, 9, wide: 5), ...wave(UnitType.dragoon, 11, 24, 3, wide: 3)],
            tag: 'guardDivision'),
      ]),
      // With the army at the marsh, German horse ride round through the western wood for the headquarters.
      Trigger('raid', const RoundReached(14), warning: 2, [Spawn('guard', wave(UnitType.dragoon, 1, 2, 4, wide: 2), tag: 'raid')]),
    ],
    orders: [
      // Shot at, the posts at the causeways come over.
      const Order('village', Assault(), groups: {'exits'}, when: GroupStruck({'exits'})),
      // Until then they stay where they are; the garrison of the village meets whoever comes near it.
      // Its two machine guns first close up to the village; a post that reaches them costs stars on the easy levels.
      const Order('village', Stand(), groups: {'exits'}),
      garrison('village', const Area(31, 10, 35, 13), groups: {'garrison'}, leash: 0),
    ],
    defeat: const [Not(GroupLeft({'army'}, min: 8)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 55,
    stars: const [Goal('fast', ByRound(32)), Goal('army', GroupLeft({'army'}, min: 16))],
    locks: ww1Locks,
    hints: const [Hint('reserve', InStage('guard'))],
  ),
);
