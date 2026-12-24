import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';

/// 10. The Rival: take Varnheim.
final rivalHouse = mission(
  id: 'foundations_10',
  title: 'The Rival',
  rows: (Sketch(34, 22)
        ..mountain(17, 1, 17, 7)
        ..mountain(17, 14, 17, 20)
        ..forest(5, 3, 8, 5)
        ..forest(25, 16, 28, 18)
        ..stone(4, 16, 6, 17)
        ..stone(27, 4, 29, 5)
        ..iron(11, 18, 12, 19)
        ..iron(21, 2, 22, 3)
        // A field for each house: a farm is built on wheat only.
        ..food(4, 12, 6, 13)
        ..food(27, 13, 29, 14))
      .rows,
  sides: [
    player([
      city(7, 10, level: 3), library(6, 10), farm(5, 9), farm(5, 10), farm(5, 11), barracks(9, 10),
      unit(UnitType.settler, 8, 12), unit(UnitType.commander, 10, 10), unit(UnitType.soldierTroop, 10, 11),
    ], techs: {'tools', 'writing'}, stock: stock(wood: 800, stone: 400, iron: 200, food: 600)),
    rival('varn', 'House Varn', 'medium', [
      city(26, 11, level: 3), library(27, 11), farm(29, 10), farm(29, 11), farm(29, 12), barracks(24, 11),
      unit(UnitType.settler, 25, 9), unit(UnitType.soldierTroop, 23, 11),
    ], style: 'balanced', techs: {'tools', 'writing'}),
  ],
  wars: warWith(['varn']),
  objectives: const Objectives(
    stages: [
      Stage('war', [Goal('varnheim', Not(HeldPlace(26, 11, side: 'varn')))]),
    ],
    defeat: [Not(HeldPlace(7, 10))],
    stars: [Goal('fast', ByRound(60)), Goal('learned', LostAtMost(0, buildings: {BuildingType.library}))],
    hints: [Hint('free', HeldPlace(26, 11, side: 'varn'))],
  ),
);
