import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';

/// 6. The Robbers' Keep: take or raze a walled tower.
final robbersKeep = mission(
  id: 'foundations_06',
  title: "The Robbers' Keep",
  rows: (Sketch(24, 14)..forest(3, 2, 5, 3)..forest(12, 9, 14, 11)..mountain(19, 1, 19, 4)..stone(3, 10, 4, 11)..iron(8, 2, 9, 2)..food(1, 6, 1, 8)).rows,
  sides: [
    player([
      city(5, 7, level: 3), library(4, 7), farm(3, 6), farm(3, 7), farm(3, 8), barracks(7, 7),
      unit(UnitType.commander, 8, 7), unit(UnitType.ram, 8, 6, 'ram'),
      unit(UnitType.soldierTroop, 9, 6), unit(UnitType.soldierTroop, 9, 7), unit(UnitType.soldierTroop, 9, 8),
    ], techs: {'bronze_weapons', 'writing', 'mathematics', 'siege_engineering'}, stock: stock(wood: 500, stone: 300, iron: 300, food: 600)),
    scripted('robbers', 'Robbers', SeatRole.guard, [
      tower(19, 7), wall(17, 6), wall(17, 7), wall(17, 8),
      unit(UnitType.soldierTroop, 18, 7, 'garrison'), unit(UnitType.archer, 19, 8, 'garrison'),
    ]),
  ],
  wars: warWith(['robbers']),
  objectives: const Objectives(
    stages: [
      Stage('storm', [Goal('keep', Not(HeldPlace(19, 7, side: 'robbers')))]),
    ],
    defeat: [Not(Buildings(BuildingType.cityCenter))],
    roundLimit: 40,
    stars: [Goal('take', HeldPlace(19, 7)), Goal('ram', Units(types: {UnitType.ram}))],
    hints: [Hint('ram', HeldPlace(17, 7, side: 'robbers'))],
  ),
);
