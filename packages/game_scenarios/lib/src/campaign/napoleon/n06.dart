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
      unit(UnitType.musketeer, 1, 10), unit(UnitType.musketeer, 3, 12), unit(UnitType.musketeer, 1, 8), unit(UnitType.musketeer, 2, 11),
      unit(UnitType.musketeer, 2, 7), unit(UnitType.musketeer, 18, 9), unit(UnitType.musketeer, 2, 6), unit(UnitType.dragoon, 3, 5),
      unit(UnitType.dragoon, 3, 13), unit(UnitType.dragoon, 1, 11), unit(UnitType.cannon, 1, 7),
    ], techs: powderTechs, stock: stock(wood: 100, stone: 50, iron: 50, food: 8500)),
    directed('first', 'First Prussian corps', [
      ...block(UnitType.musketeer, 24, 2, 16, width: 2, tag: 'first'), ...block(UnitType.dragoon, 26, 3, 5, tag: 'first'),
      ...block(UnitType.cannon, 27, 3, 3, tag: 'first'),
    ], quietRounds: 0, otherwise: const Assault()),
    directed('second', 'Second Prussian corps', [
      ...block(UnitType.musketeer, 52, 16, 14, width: 4, tag: 'second'), ...block(UnitType.dragoon, 50, 16, 4, tag: 'second'),
      ...block(UnitType.cannon, 51, 16, 3, tag: 'second'),
    ]),
    directed('ruechel', "Ruechel's corps", const [], quietRounds: 0, otherwise: const Assault()),
  ],
  wars: warWith(['first', 'second', 'ruechel']),
  alliances: const [Alliance(['first', 'second', 'ruechel'])],
  objectives: Objectives(
    places: const [
      NamedPlace('your_camp', 3, 9, stages: {'first'}),
    ],
    stages: const [
      // Ruechel is coming up behind the army: whoever throws everything forward has not secured the camp.
      Stage('first', [
        Goal('first', GroupBroken({'first'}, fewerThan: 7)),
        Goal('camp', Units(min: 6, area: Area(2, 6, 5, 12)), at: Position(x: 3, y: 9)),
      ]),
      Stage('second', [Goal('second', GroupBroken({'second'}, fewerThan: 7))], triggers: [
        Trigger('ruechel', StageAge(0), [
          Spawn('ruechel', [
          (UnitType.musketeer, 2, 1), (UnitType.musketeer, 3, 1), (UnitType.musketeer, 4, 1), (UnitType.musketeer, 5, 1), (UnitType.musketeer, 6, 1), (UnitType.musketeer, 7, 1),
          (UnitType.dragoon, 2, 2), (UnitType.dragoon, 3, 2), (UnitType.dragoon, 4, 2), (UnitType.dragoon, 5, 2),
        ], tag: 'ruechel'),
        ], warning: 2),
      ]),
    ],
    triggers: const [Trigger('ruechelThere', GroupIn({'ruechel'}, Area(4, 7, 8, 11)), [])],
    orders: const [
      Order('second', Advance(Area(20, 2, 24, 8))),
      // Ruechel makes for the camp; once there he falls on whoever is nearest.
      Order('ruechel', Advance(Area(5, 8, 7, 10)), when: Not(Fired('ruechelThere'))),
    ],
    defeat: const [AllOf([GroupIn({'second'}, Area(18, 1, 28, 10), min: 14), InStage('first')]), commanderLost],
    roundLimit: 50,
    stars: const [Goal('fast', ByRound(30)), Goal('few', LostAtMost(24, units: {UnitType.musketeer, UnitType.dragoon, UnitType.cannon}))],
    locks: powderAge,
    hints: const [Hint('first', InStage('first')), Hint('ruechel', InStage('second'))],
  ),
);
