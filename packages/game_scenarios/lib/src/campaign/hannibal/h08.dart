import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'hannibal_kit.dart';

/// The watch posts above the road.
const _west = Position(x: 12, y: 7), _middle = Position(x: 22, y: 7), _east = Position(x: 32, y: 7);

/// 8. Lake Trasimene, 217 BC: take the posts in the fog, close the road behind the column and destroy it.
final hannibalTrasimene = mission(
  id: 'hannibal_08',
  title: 'Lake Trasimene',
  fogOfWar: true,
  rows: (Sketch(46, 22)
        ..water(1, 16, 44, 20)
        ..mountain(1, 1, 44, 2)
        ..forest(9, 5, 15, 8)
        ..forest(19, 5, 25, 8)
        ..forest(29, 5, 35, 8))
      .rows,
  sides: [
    player([
      library(2, 9),
      unit(UnitType.commander, 7, 3),
      ...block(UnitType.soldierTroop, 9, 3, 6, width: 6), ...block(UnitType.soldierTroop, 19, 4, 6, width: 6),
      ...block(UnitType.soldierTroop, 29, 3, 6, width: 6), ...block(UnitType.archer, 16, 4, 3, width: 3),
      ...block(UnitType.archer, 26, 4, 3, width: 3), ...block(UnitType.rider, 2, 5, 8, width: 2),
    ], techs: punicTechs, stock: stock(food: 5200)),
    directed('rome', 'Army of Flaminius', [
      library(43, 4), tower(_west.x, _west.y), tower(_middle.x, _middle.y), tower(_east.x, _east.y),
      ...block(UnitType.legionary, 3, 12, 14, width: 7, tag: 'column'),
      ...block(UnitType.soldierTroop, 11, 12, 6, width: 3, tag: 'column'), ...block(UnitType.rider, 15, 12, 4, width: 2, tag: 'column'),
    ], techs: romanTechs, quietRounds: 0, otherwise: const Stand()),
  ],
  wars: warWith(['rome']),
  objectives: Objectives(
    places: const [
      NamedPlace('tower_west', 12, 7, stages: {'posts'}),
      NamedPlace('tower_middle', 22, 7, stages: {'posts'}),
      NamedPlace('tower_east', 32, 7, stages: {'posts'}),
      NamedPlace('road_block', 5, 12, stages: {'close'}),
    ],
    stages: [
      Stage('posts', [
        Goal('posts', AllOf([
          Not(HeldPlace(_west.x, _west.y, side: 'rome')),
          Not(HeldPlace(_middle.x, _middle.y, side: 'rome')),
          Not(HeldPlace(_east.x, _east.y, side: 'rome')),
        ])),
      ]),
      const Stage('close', [Goal('road', AnyOf([Units(min: 4, area: Area(1, 9, 10, 15)), Fired('break')]))]),
      const Stage('destroy', [Goal('column', Fired('break'))]),
    ],
    triggers: const [
      Trigger('seen', Units(area: Area(1, 10, 44, 15)), []),
      Trigger('escaped', GroupIn({'column'}, Area(41, 9, 44, 15)), []),
      Trigger('break', GroupBroken({'column'}, fewerThan: 10), [Rout({'column'})]),
    ],
    orders: const [
      Order('rome', Assault(), groups: {'column'}, when: Fired('seen')),
      Order('rome', Advance(Area(41, 11, 44, 14)), groups: {'column'}),
    ],
    defeat: const [commanderLost, Not(Units(min: 12))],
    roundLimit: 60,
    stars: const [
      Goal('fast', ByRound(25)),
      Goal('none', Not(Fired('escaped'))),
    ],
    locks: antiquity,
    hints: const [Hint('wait', InStage('posts'))],
  ),
);
