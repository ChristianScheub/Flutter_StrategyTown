import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'prussian_kit.dart';

/// Rossbach, 1757: break the marching column before it reaches the far farm.
final frederickRossbach = mission(
  age: 3,
  id: 'frederick_08',
  title: 'Rossbach',
  rows: (Sketch(54, 22)
        ..mountain(12, 9, 28, 10)
        ..food(3, 3, 4, 4))
      .rows,
  sides: [
    player([
      library(3, 6), house(3, 8),
      unit(UnitType.commander, 10, 5),
      ...block(UnitType.musketeer, 14, 5, 8, width: 4), ...block(UnitType.dragoon, 18, 3, 12, width: 6),
      ...block(UnitType.rider, 26, 4, 6, width: 3), ...block(UnitType.cannon, 16, 7, 3, width: 3),
    ], techs: powderTechs, stock: stock(wood: 100, stone: 50, iron: 50, food: 3400)),
    scripted('column', 'French and Imperials', SeatRole.guard, [
      ...block(UnitType.musketeer, 3, 14, 26, width: 13, tag: 'column'), ...block(UnitType.dragoon, 9, 16, 8, width: 8, tag: 'column'),
      ...block(UnitType.cannon, 5, 17, 4, width: 4, tag: 'column'),
    ], const {}, hostFood),
    scripted('farm', 'Farm guard', SeatRole.guard, [house(51, 15)], const {}, hostFood),
  ],
  wars: warWith(['column']),
  objectives: Objectives(
    places: const [
      NamedPlace('farm', 51, 15, stages: {'column'}),
    ],
    stages: const [
      Stage('column', [Goal('column', GroupBroken({'column'}, fewerThan: 19))]),
    ],
    triggers: const [
      Trigger('rear', GroupBroken({'column'}, fewerThan: 32), []),
    ],
    orders: const [
      Order('column', Assault(), when: Fired('rear')),
      Order('column', Advance(Area(48, 13, 50, 18))),
    ],
    defeat: const [GroupIn({'column'}, Area(46, 12, 52, 20), min: 14), Not(Units(types: {UnitType.commander}))],
    roundLimit: 35,
    stars: const [
      Goal('few', LostAtMost(7, units: {UnitType.musketeer, UnitType.dragoon, UnitType.rider, UnitType.cannon})),
      Goal('fast', ByRound(26)),
    ],
    locks: powderAge,
    hints: const [Hint('head', RoundReached(1))],
  ),
);
