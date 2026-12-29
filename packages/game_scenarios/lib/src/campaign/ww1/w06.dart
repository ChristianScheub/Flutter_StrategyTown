import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'kit.dart';

/// The village between the two lines, where the British are pinned.
const _village = Area(21, 10, 27, 16);

/// 6. The Somme, September 1916: break through to the British and their new tanks, then beat the counter-attack.
final somme = mission(
  id: 'foch_06',
  title: 'The Somme',
  rows: (Sketch(44, 26)
        ..forest(17, 3, 19, 6)
        ..forest(17, 19, 19, 22)
        ..forest(29, 3, 31, 6)
        ..forest(29, 19, 31, 22))
      .rows,
  sides: [
    player([
      library(3, 13),
      unit(UnitType.commander, 6, 13, 'army'),
      ...army(UnitType.soldierTroop, 8, 8, 20, wide: 2),
      ...army(UnitType.cannon, 6, 7, 5, wide: 1),
      ...army(UnitType.howitzer, 5, 15, 4, wide: 1),
      ...army(UnitType.dragoon, 8, 19, 2, wide: 2),
      // The enemy hits harder than it used to: more men for the player.
      for (final (x, y) in const [(5, 6)]) Piece.unit(UnitType.cannon, x, y, tag: 'army'),
    ], techs: ww1Techs, stock: stock(wood: 0, stone: 0, iron: 0, food: 7000)),
    // Pinned in the village until the army arrives.
    directed('british', 'British Fourth Army', [
      house(24, 13),
      ...block(UnitType.soldierTroop, 22, 11, 13, wide: 5),
      Piece.unit(UnitType.cannon, 24, 15), Piece.unit(UnitType.cannon, 26, 15),
    ], techs: ww1Techs, quietRounds: 0, otherwise: const Stand()),
    // The first line stays behind its wire.
    directed('first', 'First line', [
      tower(15, 9), tower(15, 17),
      ...wallLine(14, 4, 22, gaps: {11, 15}),
      for (final y in const [7, 10, 16, 19]) Piece.unit(UnitType.machineGunTeam, 16, y, tag: 'first'),
      ...block(UnitType.soldierTroop, 17, 8, 7, wide: 1, tag: 'first'), ...block(UnitType.soldierTroop, 18, 13, 7, wide: 1, tag: 'first'),
    ], techs: ww1Techs, otherwise: const Stand(), near: 3),
    // The ring presses the village and the counter-attack attacks as soon as it is there.
    directed('second', 'Second Army', [
      ...block(UnitType.soldierTroop, 34, 7, 14, wide: 2, tag: 'ring'),
      ...block(UnitType.machineGunTeam, 36, 8, 2, wide: 1, tag: 'ring'),
      Piece.unit(UnitType.cannon, 37, 12), Piece.unit(UnitType.cannon, 37, 15),
    ], techs: ww1Techs, quietRounds: 0, otherwise: const Assault()),
  ],
  wars: const [
    War([you, 'first']), War([you, 'second']), War(['british', 'first']), War(['british', 'second']),
  ],
  alliances: const [Alliance([you, 'british']), Alliance(['first', 'second'])],
  objectives: Objectives(
    places: const [
      NamedPlace('british', 24, 13, stages: {'reach'}),
    ],
    stages: [
      const Stage('reach', [Goal('reach', GroupIn({'army'}, _village, min: 6))], triggers: [
        Trigger('tanks', GroupIn({'army'}, _village, min: 6), [
          Spawn('british', [(UnitType.tank, 23, 14), (UnitType.tank, 25, 14)], tag: 'tanks'),
        ]),
      ]),
      Stage('back', const [Goal('back', GroupBeaten('counter'))], triggers: [
        // The counter-attack comes in behind the army, from the north, on the way it has just taken.
        Trigger('counter', const InStage('back'), warning: 2, [
          Spawn('second', [
            ...wave(UnitType.soldierTroop, 12, 1, 8, wide: 8),
            ...wave(UnitType.machineGunTeam, 42, 17, 1),
            ...wave(UnitType.cannon, 42, 20, 1),
          ], tag: 'counter'),
        ]),
      ]),
    ],
    triggers: [
      // Once the army has reached the British, German horse strikes at the start line from the north.
      Trigger('raid', const Fired('tanks'), warning: 2, [Spawn('second', wave(UnitType.dragoon, 1, 1, 6, wide: 6), tag: 'raid')]),
    ],
    orders: [
      const Order('british', Hold(_village)),
      Order('first', const Assault(), when: gunsAlone('first', const Area(11, 1, 42, 24))),
    ],
    // The British tanks, seen where they will be handed over.
    waiting: const [Waiting('tanks', UnitType.tank, 23, 14, goal: 'reach'), Waiting('tanks', UnitType.tank, 25, 14, goal: 'reach')],
    defeat: const [Not(GroupLeft({'army'}, min: 12)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 65,
    stars: const [Goal('tanks', GroupLeft({'tanks'}, min: 2)), Goal('army', GroupLeft({'army'}, min: 16))],
    locks: ww1Locks,
    hints: const [Hint('walls', InStage('reach'))],
  ),
);
