import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';

/// 12. Ariovistus, 58 BC: beat the Suebi on the plain and take their camp.
final ariovistus = mission(
  id: 'caesar_12',
  title: 'Ariovistus',
  rows: (Sketch(28, 16)..mountain(8, 1, 14, 2)..mountain(8, 13, 14, 14)..forest(20, 2, 23, 3)..stone(3, 12, 4, 13)..iron(6, 2, 7, 2)..food(4, 3, 6, 3)..food(26, 7, 26, 9)).rows,
  sides: [
    player([
      city(5, 7, level: 4), library(4, 7), farm(3, 6), farm(3, 7), farm(3, 8), farm(4, 9), barracks(7, 6), barracks(7, 8),
      legion(8, 6), legion(8, 7), legion(8, 8), legion(9, 7), bowman(8, 5), bowman(8, 9),
      unit(UnitType.rider, 9, 5), unit(UnitType.rider, 9, 9), unit(UnitType.commander, 7, 7),
    ], techs: romanTechs, stock: stock(wood: 700, stone: 400, iron: 500, food: 900)),
    rival('suebi', 'Suebi', 'medium',
        [city(22, 8, level: 3), library(23, 8), farm(24, 7), farm(24, 8), farm(24, 9), barracks(20, 8), troop(19, 7), troop(19, 9)],
        style: 'rusher', techs: {'bronze_weapons', 'writing'}),
  ],
  wars: warWith(['suebi']),
  objectives: Objectives(
    stages: const [
      Stage('camp', [Goal('take', Not(HeldPlace(22, 8, side: 'suebi')))]),
    ],
    defeat: const [Not(HeldPlace(5, 7))],
    stars: const [Goal('fast', ByRound(30)), Goal('horse', LostAtMost(0, units: {UnitType.rider, UnitType.knight}))],
    locks: Locks(techs: laterTechs),
    hints: const [Hint('giants', HeldPlace(22, 8, side: 'suebi'))],
  ),
);
