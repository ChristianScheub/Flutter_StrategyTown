import 'package:game_core/game_core.dart';

import '../mission_kit.dart';

/// 1. The First Houses: found a city, train workers, feed them.
final firstHouses = mission(
  id: 'foundations_01',
  title: 'The First Houses',
  rows: const [
    '~~~~~~~~~~~~~~~~~~~~',
    '~~~~...ffffff...~~~~',
    '~~.....fffffff....~~',
    '~......ffffff..ss..~',
    '~.......ffff...ss..~',
    '~.....^^^.........~~',
    '~....^^^.~~~......~~',
    '~........~~~~......~',
    '~..www....~~~~.....~',
    '~.wwwww....~~~.....~',
    '~.wwwww.....~~....~~',
    '~~.www...........~~~',
    '~~~~............~~~~',
    '~~~~~~~~~~~~~~~~~~~~',
  ],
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
