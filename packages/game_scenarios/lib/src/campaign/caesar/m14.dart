import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';

/// 14. The Veneti, 56 BC: build a fleet and take their harbour town.
final veneti = mission(
  id: 'caesar_14',
  title: 'The Veneti',
  rows: (Sketch(30, 18)..water(11, 1, 19, 16)..grass(11, 1, 19, 2)..mountain(11, 1, 19, 1)..forest(2, 2, 5, 4)..forest(24, 13, 27, 15)..stone(2, 13, 3, 14)..iron(27, 2, 28, 3)..food(4, 7, 4, 9)..food(23, 7, 23, 9)).rows,
  sides: [
    player([
      city(8, 8, level: 4), library(7, 8), farm(5, 7), farm(5, 8), farm(5, 9), farm(6, 10), harbour(10, 8), harbour(10, 11), barracks(8, 10),
      legion(9, 7), legion(9, 9), legion(9, 8), legion(8, 9), legion(8, 7), bowman(9, 10),
      unit(UnitType.galley, 11, 8), unit(UnitType.galley, 11, 11),
    ], techs: {...romanTechs, 'sawmilling', 'seafaring'}, stock: stock(wood: 1200, stone: 400, iron: 500, food: 900)),
    rival('veneti', 'Veneti', 'medium', [
      city(20, 8, level: 2), library(21, 8), harbour(20, 11),
      unit(UnitType.galley, 18, 7), unit(UnitType.galley, 18, 10), troop(21, 9),
    ], style: 'skyAndSea', techs: {'sawmilling', 'seafaring'}, stock: stock(wood: 200, stone: 100, iron: 50, food: 40)),
  ],
  wars: warWith(['veneti']),
  objectives: Objectives(
    stages: const [
      Stage('fleet', [Goal('ships', Units(types: {UnitType.galley}, min: 2))]),
      Stage('storm', [Goal('town', Not(HeldPlace(20, 8, side: 'veneti')))]),
    ],
    defeat: const [Not(Buildings(BuildingType.harbour))],
    stars: const [Goal('sink', Not(LostAtMost(1, units: {UnitType.galley}, side: 'veneti'))), Goal('fast', ByRound(35))],
    locks: Locks(techs: laterTechs),
    hints: const [Hint('sail', Not(Units(types: {UnitType.galley}, min: 2)))],
  ),
);
