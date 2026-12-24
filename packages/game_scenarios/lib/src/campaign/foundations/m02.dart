import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';

/// 2. Full Stores: grow the village to level 3 without letting anyone starve.
final fullStores = mission(
  id: 'foundations_02',
  title: 'Full Stores',
  rows: (Sketch(20, 14)..forest(2, 2, 5, 4)..stone(13, 3, 15, 4)..iron(16, 9, 17, 10)..food(5, 10, 6, 11)).rows,
  sides: [
    player([city(9, 7), farm(7, 7), unit(UnitType.farmer, 11, 7), unit(UnitType.miner, 9, 9)],
        stock: stock(wood: 750, stone: 520, food: 120)),
  ],
  objectives: const Objectives(
    stages: [
      Stage('grow', [Goal('level3', Buildings(BuildingType.cityCenter, minLevel: 3)), Goal('balance', FoodBalanced())]),
    ],
    roundLimit: 40,
    stars: [Goal('fed', Not(Happened(Counter.unitStarved))), Goal('people', People(12))],
    hints: [Hint('housing', Not(Buildings(BuildingType.cityCenter, minLevel: 3)))],
  ),
);
