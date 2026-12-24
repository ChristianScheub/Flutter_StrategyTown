import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';

/// 1. The First Houses: found a city, train workers, feed them.
final firstHouses = mission(
  id: 'foundations_01',
  title: 'The First Houses',
  rows: (Sketch(20, 14)..forest(3, 3, 6, 5)..stone(13, 4, 14, 4)..food(9, 9, 10, 10)..water(16, 1, 18, 12)).rows,
  sides: [player([unit(UnitType.settler, 8, 7)])],
  objectives: const Objectives(
    stages: [
      Stage('found', [Goal('city', Buildings(BuildingType.cityCenter))]),
      Stage('feed', [Goal('farm', Buildings(BuildingType.farm)), Goal('lumber', Buildings(BuildingType.lumberCamp))]),
    ],
    stars: [Goal('fast', ByRound(10)), Goal('harvest', Happened(Counter.harvested))],
    hints: [Hint('found', Not(Buildings(BuildingType.cityCenter))), Hint('workers', Not(Buildings(BuildingType.farm)))],
  ),
);
