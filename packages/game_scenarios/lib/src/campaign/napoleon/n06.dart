import 'package:game_core/game_core.dart';

import '../army_kit.dart';
import '../mission_kit.dart';
import '../powder_kit.dart';
import '../sketch.dart';

/// Jena, 1806: beat the first corps before the second joins it.
final napoleonJena = mission(
  age: 3,
  id: 'napoleon_06',
  title: 'Jena',
  rows: (Sketch(58, 26)
        ..mountain(26, 11, 32, 12)
        ..water(1, 23, 56, 24))
      .rows,
  sides: [
    player([
      library(3, 8), house(3, 10),
      unit(UnitType.commander, 6, 9),
      ...block(UnitType.musketeer, 9, 3, 28, width: 2), ...block(UnitType.dragoon, 12, 4, 10),
      ...block(UnitType.cannon, 8, 6, 4),
    ], techs: powderTechs, stock: stock(wood: 100, stone: 50, iron: 50, food: 7200)),
    scripted('first', 'First Prussian corps', SeatRole.assault, [
      ...block(UnitType.musketeer, 24, 2, 16, width: 2, tag: 'first'), ...block(UnitType.dragoon, 26, 3, 5, tag: 'first'),
      ...block(UnitType.cannon, 27, 3, 3, tag: 'first'),
    ], const {}, hostFood),
    scripted('second', 'Second Prussian corps', SeatRole.guard, [
      ...block(UnitType.musketeer, 52, 16, 14, width: 4, tag: 'second'), ...block(UnitType.dragoon, 50, 16, 4, tag: 'second'),
      ...block(UnitType.cannon, 51, 16, 3, tag: 'second'),
    ], const {}, hostFood),
    scripted('ruechel', "Ruechel's corps", SeatRole.assault, const [], const {}, hostFood),
  ],
  wars: warWith(['first', 'second', 'ruechel']),
  alliances: const [Alliance(['first', 'second', 'ruechel'])],
  objectives: Objectives(
    stages: const [
      Stage('first', [Goal('first', GroupBroken({'first'}, fewerThan: 7))]),
      Stage('second', [Goal('second', GroupBroken({'second'}, fewerThan: 7))], triggers: [
        Trigger('ruechel', StageAge(0), [
          Spawn('ruechel', [
          (UnitType.musketeer, 30, 22), (UnitType.musketeer, 31, 22), (UnitType.musketeer, 32, 22), (UnitType.musketeer, 33, 22), (UnitType.musketeer, 34, 22), (UnitType.musketeer, 35, 22),
          (UnitType.dragoon, 30, 24), (UnitType.dragoon, 31, 24), (UnitType.dragoon, 32, 24), (UnitType.dragoon, 33, 24),
        ], tag: 'ruechel'),
        ], warning: 2),
      ]),
    ],
    orders: const [
      Order('second', Advance(Area(20, 2, 24, 8))),
    ],
    defeat: const [AllOf([GroupIn({'second'}, Area(18, 1, 28, 10), min: 14), InStage('first')]), commanderLost],
    roundLimit: 50,
    stars: const [Goal('fast', ByRound(30)), Goal('few', LostAtMost(24, units: {UnitType.musketeer, UnitType.dragoon, UnitType.cannon}))],
    locks: powderAge,
    hints: const [Hint('first', InStage('first'))],
  ),
);
