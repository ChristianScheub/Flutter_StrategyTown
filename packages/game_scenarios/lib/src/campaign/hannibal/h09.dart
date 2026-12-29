import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'hannibal_kit.dart';

/// 9. The Falernian valley, 217 BC: send the oxen up the other ridge and break out past Fabius.
final hannibalOxen = mission(
  id: 'hannibal_09',
  title: 'Fabius and the Oxen',
  rows: (Sketch(40, 22)
        ..mountain(1, 1, 38, 2)
        ..mountain(1, 19, 38, 20)
        ..mountain(26, 3, 28, 18)
        ..grass(26, 6, 28, 7) // the near pass
        ..grass(26, 16, 28, 16) // the far one
        ..food(8, 16, 12, 18)
        ..forest(3, 3, 6, 4))
      .rows,
  sides: [
    player([
      library(2, 4),
      unit(UnitType.commander, 3, 8),
      ...block(UnitType.soldierTroop, 8, 6, 16, width: 4), ...block(UnitType.rider, 13, 6, 8, width: 2),
      ...block(UnitType.archer, 6, 6, 4), ...block(UnitType.farmer, 8, 13, 4, width: 2, tag: 'oxen'),
    ], techs: punicTechs, stock: stock(food: 4400)),
    directed('rome', 'Men of Fabius', [
      library(36, 4), house(37, 11),
      ...block(UnitType.legionary, 26, 6, 6, width: 3, tag: 'pass'), ...block(UnitType.legionary, 30, 6, 8, width: 2, tag: 'pass'),
      ...block(UnitType.legionary, 29, 15, 6, width: 2, tag: 'second'),
    ], techs: romanTechs),
  ],
  wars: warWith(['rome']),
  objectives: Objectives(
    places: const [
      NamedPlace('beyond_pass', 34, 11, stages: {'out'}),
      NamedPlace('pass', 27, 6, stages: {'out'}),
      NamedPlace('oxen_way', 21, 16, stages: {'out'}),
    ],
    named: {'oxen'},
    stages: const [Stage('out', [Goal('out', Units(min: 16, area: Area(31, 3, 38, 18)))])],
    // Lights on the other ridge: the guards of the near pass go after them.
    triggers: const [Trigger('torches', GroupIn({'oxen'}, Area(17, 14, 25, 18), min: 2), [])],
    orders: const [
      Order('rome', Advance(Area(19, 14, 24, 18)), groups: {'pass'}, when: Fired('torches')),
      Order('rome', Hold(Area(26, 5, 32, 9)), groups: {'pass'}),
      Order('rome', Hold(Area(28, 14, 31, 17)), groups: {'second'}, id: 'secondStays', until: GroupStruck({'second'})),
    ],
    defeat: const [commanderLost, Not(Units(min: 16))],
    roundLimit: 50,
    stars: const [
      Goal('few', LostAtMost(3, units: {UnitType.soldierTroop, UnitType.archer, UnitType.rider})),
      Goal('fast', ByRound(25)),
    ],
    locks: antiquity,
    hints: const [Hint('oxen', Not(Fired('torches')), at: Position(x: 21, y: 16))],
  ),
);
