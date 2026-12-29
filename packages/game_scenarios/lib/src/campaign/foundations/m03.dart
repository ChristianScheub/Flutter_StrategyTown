import 'package:game_core/game_core.dart';

import '../mission_kit.dart';

/// 3. Smoke in the East: hold a town behind a pass against two waves.
final smokeInTheEast = mission(
  id: 'foundations_03',
  title: 'Smoke in the East',
  rows: const [
    '~~~~~~~~~~~~~~~~~~~~~~~~',
    '~~.......II.^^^......~~~',
    '~..ffff..II..^^.......~~',
    '~..fff.......^^^.......~',
    '~..ff........^^^.......~',
    '~..ww.........^^.......~',
    '~..ww..................~',
    '~..ww..................~',
    '~.............^^^......~',
    '~............^^^^^^^...~',
    '~..sss......^^^^^^^...~~',
    '~..sss.................~',
    '~~....................~~',
    '~~~~~~~~~~~~~~~~~~~~~~~~',
  ],
  sides: [
    player([city(6, 6, level: 3), farm(4, 6), farm(4, 7), barracks(8, 8), unit(UnitType.commander, 8, 6, 'ida'), unit(UnitType.soldierTroop, 9, 6)],
        stock: stock(wood: 500, stone: 300, iron: 200, food: 500)),
    // Raiders come to attack: they storm from the moment they appear.
    directed('raiders', 'Raiders', const [], quietRounds: 0, otherwise: const Assault()),
  ],
  wars: warWith(['raiders']),
  objectives: const Objectives(
    places: [
      NamedPlace('pass', 15, 7, stages: {'hold'}),
      NamedPlace('south_path', 16, 11, stages: {'hold'}),
    ],
    stages: [
      Stage('hold', [Goal('hold', RoundReached(18))], triggers: [
        Trigger('wave1', RoundReached(3), [
          Spawn('raiders', [(UnitType.soldierTroop, 21, 6), (UnitType.soldierTroop, 21, 7), (UnitType.soldierTroop, 22, 6)], tag: 'wave1')
        ], warning: 2),
        Trigger('wave2', RoundReached(7), [
          Spawn('raiders', [
            (UnitType.soldierTroop, 13, 11), (UnitType.soldierTroop, 13, 12), (UnitType.soldierTroop, 14, 11),
            (UnitType.soldierTroop, 14, 12), (UnitType.archer, 15, 11), (UnitType.archer, 15, 12),
          ], tag: 'wave2')
        ], warning: 2),
      ]),
    ],
    defeat: [Not(Buildings(BuildingType.cityCenter))],
    stars: [Goal('walls', LostAtMost(0, buildings: BuildingType.values)), Goal('tower', Buildings(BuildingType.defensiveTower))],
    hints: [Hint('pass', Not(RoundReached(5))), Hint('south', AllOf([RoundReached(5), Not(RoundReached(9))]))],
  ),
);
