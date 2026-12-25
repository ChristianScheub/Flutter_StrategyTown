import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'steppe_kit.dart';

/// Dalan Balzhut, about 1187: get the people through the gorge alive.
final genghisGorge = mission(
  id: 'genghis_02',
  title: 'Thirteen Camps',
  rows: (Sketch(48, 20)
        ..mountain(31, 1, 34, 18)
        ..grass(31, 9, 34, 9)
        ..grass(31, 17, 34, 17))
      .rows,
  sides: [
    player([
      library(11, 9),
      unit(UnitType.commander, 13, 9, 'tribe'),
      ...block(UnitType.rider, 14, 7, 6, width: 2, tag: 'tribe'), ...block(UnitType.archer, 12, 10, 5, width: 5, tag: 'tribe'),
      ...block(UnitType.soldierTroop, 12, 8, 2, width: 2, tag: 'tribe'),
    ], techs: steppeTechs, stock: stock(wood: 100, stone: 50, iron: 50, food: 1300)),
    scripted('jamukha', 'Jamukha', SeatRole.assault, [
      ...block(UnitType.rider, 2, 5, 14, width: 2, tag: 'jamukha'), ...block(UnitType.archer, 4, 6, 8, width: 2, tag: 'jamukha'),
      ...block(UnitType.knight, 6, 8, 3, tag: 'jamukha'),
    ]),
    scripted('ambush', "Jamukha's ambush", SeatRole.guard),
  ],
  wars: warWith(['jamukha', 'ambush']),
  alliances: const [Alliance(['jamukha', 'ambush'])],
  objectives: Objectives(
    stages: const [
      Stage('retreat', [Goal('through', GroupIn({'tribe'}, Area(35, 1, 46, 18), min: 8))]),
    ],
    triggers: const [
      Trigger('ambush', AnyOf([GroupIn({'tribe'}, Area(31, 9, 34, 9)), GroupIn({'tribe'}, Area(31, 17, 34, 17))]), [
        Spawn('ambush', [
          (UnitType.rider, 38, 7), (UnitType.rider, 38, 8), (UnitType.rider, 38, 9), (UnitType.rider, 38, 10), (UnitType.rider, 38, 11), (UnitType.rider, 39, 9),
          (UnitType.soldierTroop, 37, 8), (UnitType.soldierTroop, 37, 9), (UnitType.soldierTroop, 37, 10), (UnitType.soldierTroop, 37, 11),
        ], tag: 'ambush'),
      ]),
    ],
    defeat: const [Not(Units(min: 8))],
    roundLimit: 30,
    stars: const [
      Goal('eleven', Units(min: 11)),
      Goal('guard', LostAtMost(0, units: {UnitType.commander, UnitType.soldierTroop})),
    ],
    locks: antiquity,
    hints: const [Hint('gorge', Not(RoundReached(4)))],
  ),
);
