import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';

/// 18. Avaricum, 52 BC: bring up the engines and take the town.
final avaricum = mission(
  id: 'caesar_18',
  title: 'Avaricum',
  rows: (Sketch(30, 18)..water(17, 1, 18, 6)..water(17, 11, 18, 16)..forest(2, 2, 5, 4)..stone(2, 13, 3, 14)..iron(8, 1, 9, 1)..food(24, 13, 26, 14)..food(2, 7, 2, 9)).rows,
  sides: [
    player([
      city(6, 8, level: 4), library(5, 8), farm(3, 7), farm(3, 8), farm(3, 9), farm(4, 10), barracks(8, 7), barracks(8, 9),
      legion(10, 7), legion(10, 8), legion(10, 9), legion(9, 8), bowman(9, 7), bowman(9, 9),
      unit(UnitType.ram, 9, 10), unit(UnitType.catapult, 8, 8), unit(UnitType.commander, 7, 8),
    ], techs: {...romanTechs, 'siege_engineering', 'siege_crews'}, stock: stock(wood: 900, stone: 500, iron: 600, food: 1200)),
    rival('bituriges', 'Bituriges', 'medium', [
      city(23, 8, level: 3), library(24, 8), farm(26, 7), farm(26, 8), farm(26, 9), barracks(23, 10),
      wall(21, 7), wall(21, 8), wall(21, 9), tower(22, 6), troop(22, 8), bowman(22, 9),
    ], style: 'turtle', techs: {'quarrying', 'masonry'}),
  ],
  wars: warWith(['bituriges']),
  objectives: Objectives(
    stages: const [
      Stage('siege', [Goal('town', Not(HeldPlace(23, 8, side: 'bituriges')))]),
    ],
    defeat: const [Not(HeldPlace(6, 8))],
    roundLimit: 50,
    stars: const [Goal('fast', ByRound(40)), Goal('granaries', LostAtMost(0, buildings: {BuildingType.farm}))],
    locks: Locks(techs: laterTechs),
    hints: const [Hint('engines', HeldPlace(21, 8, side: 'bituriges'))],
  ),
);
