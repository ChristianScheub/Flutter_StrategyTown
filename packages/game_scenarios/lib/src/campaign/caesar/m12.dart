import 'package:game_core/game_core.dart';

import '../mission_kit.dart';

/// 12. Ariovistus, 58 BC: find the camp of the Suebi in the fog, then take it.
final ariovistus = mission(
  id: 'caesar_12',
  title: 'Into the Unknown',
  rows: const [
    '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
    '~.................................~........~',
    '~.......................f........~~........~',
    '~...ss..I.............fffff.......~........~',
    '~......................ff........~.........~',
    '~.....................^..........~.........~',
    '~.............^^^^^^^^^.^.^............^.^.~',
    '~..........^^^^^^^^^^^^^^^^^^...^^..^^^^^^^~',
    '~..........^^^^^.......^^^^^^^^^^^^^^^^^^^^~',
    '~...........................^^^^^^^^^......~',
    '~............................f.............~',
    '~........................fffffff...........~',
    '~...........................f.^^...^.......~',
    '~..www......^.^^..............^^^^^^^..^...~',
    '~..www.....^^^^^^.....^..^^^^^^^^^^^^^^^^^^~',
    '~..www.....^^^^^^^^^^^^^^^^^^^.......^^^^^^~',
    '~................^^^^^^^^..................~',
    '~..........................................~',
    '~.................fffff....................~',
    '~..........................................~',
    '~..........................................~',
    '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
  ],
  fogOfWar: true,
  sides: [
    player([
      city(5, 10, level: 4), library(4, 10), farm(3, 13), farm(4, 13), farm(5, 13), farm(3, 14), farm(4, 14),
      unit(UnitType.rider, 8, 9), unit(UnitType.rider, 8, 12),
      legion(7, 9), legion(7, 10), legion(7, 11), legion(7, 12), legion(6, 9), legion(6, 11), bowman(6, 10), bowman(6, 12),
      unit(UnitType.commander, 6, 8),
    ], techs: romanTechs, stock: stock(wood: 500, stone: 300, iron: 300, food: 1500)),
    scripted('camp', 'Camp of the Suebi', SeatRole.guard, [
      tower(39, 18), troop(37, 17, 'camp'), troop(37, 18, 'camp'), troop(37, 19, 'camp'), troop(38, 17, 'camp'), bowman(40, 18, 'camp'), bowman(40, 19, 'camp'),
    ]),
    scripted('suebi', 'Suebi', SeatRole.assault),
  ],
  wars: warWith(['camp', 'suebi']),
  alliances: const [Alliance(['camp', 'suebi'])],
  objectives: Objectives(
    stages: const [
      Stage('search', [Goal('find', Units(area: Area(30, 15, 42, 20)))], triggers: [
        Trigger('wake', Units(area: Area(30, 15, 42, 20)), [
          Spawn('suebi', [(UnitType.soldierTroop, 41, 20), (UnitType.soldierTroop, 42, 20), (UnitType.soldierTroop, 42, 19), (UnitType.soldierTroop, 41, 19)], tag: 'wake'),
        ]),
      ]),
      Stage('strike', [Goal('camp', GroupBeaten('camp'))]),
    ],
    defeat: const [Not(HeldPlace(5, 10))],
    roundLimit: 45,
    stars: const [
      Goal('riders', LostAtMost(0, units: {UnitType.rider})),
      Goal('few', LostAtMost(3, units: {UnitType.rider, UnitType.legionary, UnitType.archer, UnitType.commander})),
    ],
    locks: noRecruits,
    hints: const [Hint('valleys', Not(Units(area: Area(30, 15, 42, 20))))],
  ),
);
