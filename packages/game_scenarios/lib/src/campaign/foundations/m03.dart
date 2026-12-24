import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';

/// 3. Smoke in the East: hold a town behind a pass against two waves.
final smokeInTheEast = mission(
  id: 'foundations_03',
  title: 'Smoke in the East',
  rows: (Sketch(24, 14)
        ..mountain(13, 1, 13, 5)
        ..mountain(13, 8, 13, 12)
        ..forest(3, 2, 5, 4)
        ..stone(3, 10, 5, 11)
        ..iron(9, 2, 9, 3)..food(2, 5, 2, 7))
      .rows,
  sides: [
    player([city(6, 6, level: 3), farm(4, 6), farm(4, 7), barracks(8, 8), unit(UnitType.commander, 8, 6, 'ida'), unit(UnitType.soldierTroop, 9, 6)],
        stock: stock(wood: 500, stone: 300, iron: 200, food: 500)),
    scripted('raiders', 'Raiders', SeatRole.assault),
  ],
  wars: warWith(['raiders']),
  objectives: const Objectives(
    stages: [
      Stage('hold', [Goal('hold', RoundReached(18))], triggers: [
        Trigger('wave1', RoundReached(5), [
          Spawn('raiders', [(UnitType.soldierTroop, 18, 6), (UnitType.soldierTroop, 18, 7), (UnitType.soldierTroop, 19, 6)], tag: 'wave1')
        ]),
        Trigger('wave2', RoundReached(9), [
          Spawn('raiders', [
            (UnitType.soldierTroop, 18, 6), (UnitType.soldierTroop, 18, 7), (UnitType.soldierTroop, 19, 6),
            (UnitType.soldierTroop, 19, 7), (UnitType.archer, 20, 6), (UnitType.archer, 20, 7),
          ], tag: 'wave2')
        ]),
      ]),
    ],
    defeat: [Not(Buildings(BuildingType.cityCenter))],
    stars: [Goal('walls', LostAtMost(0, buildings: BuildingType.values)), Goal('tower', Buildings(BuildingType.defensiveTower))],
    hints: [Hint('pass', Not(RoundReached(5)))],
  ),
);
