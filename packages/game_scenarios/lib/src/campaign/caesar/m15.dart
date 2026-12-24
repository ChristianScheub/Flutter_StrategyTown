import 'package:game_core/game_core.dart';

import '../mission_kit.dart';

/// 15. The Rhine, 55 BC: over the ford, burn the watch posts, come back.
final rhineCrossing = mission(
  id: 'caesar_15',
  title: 'Across the Rhine',
  rows: const [
    '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
    '~............~~~~............~',
    '~..^^^^^^^...~~~~............~',
    '~.fff.......~~~~........fff..~',
    '~..f........~~~~.............~',
    '~...........~~~~.............~',
    '~...........~~~~.............~',
    '~...........~~~~.............~',
    '~............................~',
    '~............................~',
    '~............................~',
    '~............~~~~.....ff.....~',
    '~............~~~~.....f......~',
    '~..www.......~~~~............~',
    '~............~~~~.......fffff~',
    '~...........~~~~.............~',
    '~...........~~~~.............~',
    '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
  ],
  sides: [
    player([
      city(5, 9, level: 3), library(4, 9), farm(3, 13), farm(4, 13), farm(5, 13),
      legion(9, 8), legion(9, 9), legion(9, 10), legion(10, 8), legion(10, 9), legion(10, 10), bowman(8, 8), bowman(8, 10),
      unit(UnitType.ram, 9, 7), unit(UnitType.ram, 9, 11), unit(UnitType.commander, 8, 9),
    ], techs: {...romanTechs, 'siege_engineering'}, stock: stock(wood: 500, stone: 200, iron: 300, food: 1200)),
    scripted('germans', 'German watch posts', SeatRole.guard, [
      tower(21, 4), tower(24, 9), tower(20, 14), troop(20, 5), troop(23, 8), troop(19, 13),
    ]),
    scripted('warband', 'German war band', SeatRole.assault),
  ],
  wars: warWith(['germans', 'warband']),
  alliances: const [Alliance(['germans', 'warband'])],
  objectives: Objectives(
    stages: const [
      Stage('posts', [
        Goal('north', Not(HeldPlace(21, 4, side: 'germans'))),
        Goal('east', Not(HeldPlace(24, 9, side: 'germans'))),
        Goal('south', Not(HeldPlace(20, 14, side: 'germans'))),
      ], triggers: [
        Trigger('band', Not(HeldPlace(24, 9, side: 'germans')), [
          Spawn('warband', [(UnitType.soldierTroop, 27, 7), (UnitType.soldierTroop, 27, 8), (UnitType.soldierTroop, 27, 10), (UnitType.soldierTroop, 27, 11)], tag: 'band'),
        ]),
      ]),
      Stage('back', [Goal('home', AllOf([Units(min: 6, area: Area(1, 1, 11, 16)), Not(Units(area: Area(16, 1, 28, 16)))]))]),
    ],
    defeat: const [Not(Units(min: 6))],
    roundLimit: 30,
    stars: const [Goal('legions', LostAtMost(0, units: {UnitType.legionary})), Goal('fast', ByRound(22))],
    locks: noRecruits,
    hints: const [Hint('posts', Not(RoundReached(5)))],
  ),
);
