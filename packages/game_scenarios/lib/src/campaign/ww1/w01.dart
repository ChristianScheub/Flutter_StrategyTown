import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'kit.dart';

/// Where the player's army has to be when it has got back over the river.
const _home = Area(1, 1, 7, 22);

/// The crossing, and the ground before it where a rearguard stands.
const _ford = Area(8, 11, 9, 12);
const _rear = Area(10, 8, 16, 16);

/// 1. Lorraine, August 1914: the attack on the machine guns, and the way out when a corps comes out of the wood.
///
/// A river with one crossing lies behind the player. The ridge is wire (walls) with machine guns behind it; when the
/// first of them is gone the flank corps is on its way through the wood from the northern edge, and the army has to get
/// back over the crossing. A rearguard before the crossing draws the corps upon itself; without one the corps takes the
/// crossing and holds it.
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
      ...block(UnitType.soldierTroop, 32, 7, 10, wide: 2, tag: 'ridge'),
      Piece.unit(UnitType.cannon, 34, 10, tag: 'ridge'), Piece.unit(UnitType.cannon, 34, 13, tag: 'ridge'),
    ], ww1Techs, enemyFood),
    scripted('flank', 'Flank corps', SeatRole.assault, const [], ww1Techs, enemyFood),
  ],
  wars: warWith(['ridge', 'flank']),
  objectives: Objectives(
    places: const [
      NamedPlace('mg_wall', 31, 10, stages: {'guns'}),
      NamedPlace('over_crossing', 6, 11, stages: {'out'}),
    ],
    stages: [
      Stage('guns', const [Goal('guns', GroupBeaten('mg'))], triggers: [
        // The corps comes through the wood, over the northern edge.
        Trigger('flank', const GroupBroken({'mg'}, fewerThan: 3), warning: 2, [
          Spawn('flank', [...wave(UnitType.soldierTroop, 17, 1, 12, wide: 5), ...wave(UnitType.dragoon, 25, 1, 4, wide: 2)], tag: 'corps'),
        ]),
      ]),
      const Stage('out', [Goal('out', GroupIn({'army'}, _home, min: 12))]),
    ],
    triggers: const [
      // Nobody watches the crossing once the corps is there: it makes for the crossing and closes it. Not before: the notice
      // is the time to send a rearguard.
      Trigger('cut', AllOf([GroupLeft({'corps'}), Not(Units(min: 3, area: _rear))]), []),
    ],
    orders: [
      // Shot at by guns that no troops cover, the ridge guard comes out after them.
      Order('ridge', const Assault(), when: gunsAlone('ridge', const Area(20, 1, 38, 22))),
      // Else the role applies: it storms the nearest.
      const Order('flank', Hold(_ford), groups: {'corps'}, when: Fired('cut')),
    ],
    defeat: const [Not(GroupLeft({'army'}, min: 12)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 45,
    stars: const [Goal('army', GroupLeft({'army'}, min: 18)), Goal('fast', ByRound(36))],
    locks: ww1Locks,
    hints: const [Hint('flank', Not(InStage('out')))],
  ),
);
