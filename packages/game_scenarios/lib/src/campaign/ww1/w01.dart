import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'kit.dart';

/// Where the player's army has to be when it has got back over the river.
const _home = Area(1, 1, 7, 22);

/// The wood where the flank corps hides.
const _wood = Area(15, 1, 27, 4);

/// 1. Lorraine, August 1914: the attack on the machine guns, and the way out when a corps breaks out of the wood.
///
/// A river with one crossing lies behind the player. The ridge is wire (walls) with machine guns behind it; when two
/// of them are gone the flank corps storms out of the wood, and the army has to get back over the crossing.
final lorraine = mission(
  id: 'foch_01',
  title: 'Lorraine',
  rows: (Sketch(40, 24)
        ..water(8, 1, 9, 22)
        ..grass(8, 11, 9, 12)
        ..forest(15, 1, 27, 4)
        ..forest(22, 19, 27, 22))
      .rows,
  sides: [
    player([
      unit(UnitType.commander, 15, 12, 'army'),
      library(2, 12),
      ...army(UnitType.soldierTroop, 11, 8, 14),
      ...army(UnitType.cannon, 11, 13, 5, wide: 5),
      ...army(UnitType.dragoon, 11, 16, 3, wide: 3),
    ], techs: ww1Techs, stock: stock(wood: 0, stone: 0, iron: 0, food: 3000)),
    scripted('ridge', 'Ridge guard', SeatRole.guard, [
      ...wallLine(29, 5, 18, gaps: {11, 12}),
      for (final y in const [8, 10, 13, 15]) Piece.unit(UnitType.machineGunTeam, 31, y, tag: 'mg'),
      ...block(UnitType.soldierTroop, 32, 7, 10, wide: 2),
      Piece.unit(UnitType.cannon, 34, 10), Piece.unit(UnitType.cannon, 34, 13),
    ], ww1Techs, enemyFood),
    scripted('flank', 'Flank corps', SeatRole.assault, [
      ...block(UnitType.soldierTroop, 17, 2, 10, wide: 5, tag: 'corps'),
      ...block(UnitType.dragoon, 25, 3, 2, wide: 2, tag: 'corps'),
    ], ww1Techs, enemyFood),
  ],
  wars: warWith(['ridge', 'flank']),
  objectives: Objectives(
    stages: [
      Stage('guns', const [Goal('guns', GroupBeaten('mg'))], triggers: [
        // The corps waiting in the wood storms out.
        const Trigger('flank', GroupBroken({'mg'}, fewerThan: 3), []),
      ]),
      const Stage('out', [Goal('out', GroupIn({'army'}, _home, min: 12))]),
    ],
    orders: const [Order('flank', Hold(_wood), groups: {'corps'}, when: Not(AnyOf([Fired('flank'), GroupStruck({'corps'})])))],
    defeat: const [Not(GroupLeft({'army'}, min: 12)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 45,
    stars: const [Goal('army', GroupLeft({'army'}, min: 18)), Goal('fast', ByRound(36))],
    locks: ww1Locks,
    hints: const [Hint('flank', Not(InStage('out')))],
  ),
);
