import 'package:game_core/game_core.dart';

import '../mission_kit.dart';

/// 6. The Robbers' Keep: take or raze a walled tower.
final robbersKeep = mission(
  id: 'foundations_06',
  title: "The Robbers' Keep",
  rows: const [
    '~~~~~~~~~~~~~~~~~~~~~~~~',
    '~~....................~~',
    '~..fff..II.............~',
    '~..fff.......^^^^^^^^..~',
    '~............^^^^^^^^..~',
    '~www..........^^^^^^^..~',
    '~www................^..~',
    '~www................^..~',
    '~www...................~',
    '~.............^^^......~',
    '~..sss.......^^^^^^^^..~',
    '~..sss.......^^^^^^^^^^~',
    '~~....ffff..^^^^^^^^^^~~',
    '~~~~~~~~~~~~~~~~~~~~~~~~',
  ],
  sides: [
    player([
      city(5, 7, level: 3), library(4, 7), farm(3, 6), farm(3, 7), farm(3, 8), barracks(7, 7),
      unit(UnitType.commander, 8, 7), unit(UnitType.ram, 8, 6, 'ram'),
      unit(UnitType.soldierTroop, 9, 6), unit(UnitType.soldierTroop, 9, 7), unit(UnitType.soldierTroop, 9, 8),
    ], techs: {'bronze_weapons', 'writing', 'mathematics', 'siege_engineering'}, stock: stock(wood: 500, stone: 300, iron: 300, food: 600)),
    directed('robbers', 'Robbers', [
      tower(19, 7), wall(17, 6), wall(17, 7), wall(17, 8),
      unit(UnitType.soldierTroop, 18, 7, 'garrison'), unit(UnitType.archer, 19, 8, 'garrison'),
    ], otherwise: const Stand()),
  ],
  wars: warWith(['robbers']),
  objectives: const Objectives(
    places: [
      NamedPlace('robber_tower', 19, 7, stages: {'storm'}),
    ],
    stages: [
      Stage('storm', [Goal('keep', Not(HeldPlace(19, 7, side: 'robbers')))]),
    ],
    defeat: [Not(Buildings(BuildingType.cityCenter))],
    roundLimit: 80,
    stars: [Goal('take', HeldPlace(19, 7)), Goal('ram', Units(types: {UnitType.ram}))],
    hints: [Hint('ram', HeldPlace(17, 7, side: 'robbers'))],
  ),
);
