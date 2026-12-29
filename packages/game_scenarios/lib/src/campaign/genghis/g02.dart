import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'steppe_kit.dart';

/// Dalan Balzhut, about 1187: get the people through the gorge alive.
final genghisGorge = mission(
  age: 2,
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
      ...block(UnitType.soldierTroop, 12, 8, 2, width: 2, tag: 'tribe'), ...block(UnitType.soldierTroop, 12, 6, 2, width: 2, tag: 'tribe'),
    ], techs: steppeTechs, stock: stock(wood: 100, stone: 50, iron: 50, food: 1300)),
    directed('jamukha', 'Jamukha', [
      ...block(UnitType.rider, 2, 5, 14, width: 2, tag: 'jamukha'), ...block(UnitType.archer, 4, 6, 8, width: 2, tag: 'jamukha'),
      ...block(UnitType.knight, 6, 8, 3, tag: 'jamukha'),
    ], quietRounds: 0, otherwise: const Assault()),
    // They hold the far end of the gorge, in sight from the start.
    directed('ambush', "Jamukha's ambush", [
      ...[for (var y = 7; y <= 11; y++) unit(UnitType.rider, 38, y, 'ambush')], unit(UnitType.rider, 39, 9, 'ambush'),
      ...[for (var y = 8; y <= 11; y++) unit(UnitType.soldierTroop, 37, y, 'ambush')],
    ]),
  ],
  wars: warWith(['jamukha', 'ambush']),
  alliances: const [Alliance(['jamukha', 'ambush'])],
  objectives: Objectives(
    places: const [
      NamedPlace('gorge_exit', 35, 9, stages: {'retreat'}),
    ],
    stages: const [
      Stage('retreat', [Goal('through', GroupIn({'tribe'}, Area(35, 1, 46, 18), min: 8))]),
    ],
    // The ambush holds the far end until it is hit.
    orders: const [Order('ambush', Hold(Area(37, 7, 39, 11)), id: 'ambushStays', until: GroupStruck({'ambush'}))],
    defeat: const [Not(Units(min: 8))],
    roundLimit: 30,
    stars: const [
      Goal('eleven', Units(min: 11)),
      Goal('guard', LostAtMost(1, units: {UnitType.soldierTroop})),
    ],
    locks: steppeAge,
    hints: const [Hint('gorge', Not(RoundReached(4)))],
  ),
);
