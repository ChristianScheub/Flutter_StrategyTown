import 'package:game_core/game_core.dart';

import '../mission_kit.dart';

/// 17. Cicero's camp, 54 BC: reach the besieged legion before its camp falls.
final winterCamp = mission(
  id: 'caesar_17',
  title: 'Cicero\'s Camp',
  rows: const [
    '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
    '~...........^^...............~',
    '~..........^^^...............~',
    '~............^^.....f........~',
    '~..................fff.......~',
    '~.....ffff...................~',
    '~.............^^.............~',
    '~..........^^^^^^^^..........~',
    '~.w.........^^.^.............~',
    '~.w.....^.^^^^^^^^...........~',
    '~.w....^^^^^^^^^^^^^.........~',
    '~......^^^^^^^^^^^^^^........~',
    '~.......^^^^^^^^^^^^.........~',
    '~........^^^^^^^^^^..........~',
    '~............^..^............~',
    '~............................~',
    '~......ff....................~',
    '~....ffffff........f.........~',
    '~........f...^...ffff........~',
    '~...........^................~',
    '~...........^................~',
    '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
  ],
  sides: [
    player([
      legion(3, 9), legion(3, 10), legion(3, 11), legion(3, 12), legion(4, 9), legion(4, 10), legion(4, 11), legion(4, 12),
      bowman(2, 11), bowman(2, 12), unit(UnitType.rider, 5, 10), unit(UnitType.rider, 5, 11), unit(UnitType.commander, 3, 13),
    ], stock: stock(wood: 200, stone: 100, iron: 200, food: 1200)),
    scripted('cicero', 'Cicero', SeatRole.guard, [
      city(25, 11, level: 3), wall(23, 9), wall(23, 10), wall(23, 11), wall(23, 12), wall(23, 13),
      wall(24, 9), wall(25, 9), wall(26, 9), wall(27, 9), wall(24, 13), wall(25, 13), wall(26, 13), wall(27, 13),
      legion(24, 10), legion(24, 12), bowman(24, 11), bowman(26, 10),
    ]),
    scripted('eburones', 'Eburones', SeatRole.assault, [
      troop(21, 9, 'siege'), troop(21, 11, 'siege'), troop(21, 13, 'siege'), troop(22, 10, 'siege'), troop(22, 12, 'siege'),
      unit(UnitType.ram, 22, 11, 'siege'), unit(UnitType.ram, 22, 9, 'siege'), troop(22, 13, 'siege'), troop(21, 10, 'siege'),
      troop(21, 12, 'siege'), troop(22, 8, 'siege'), troop(22, 14, 'siege'),
    ]),
  ],
  wars: warWith(['eburones']) + [const War(['cicero', 'eburones'])],
  alliances: const [Alliance([you, 'cicero'])],
  objectives: Objectives(
    stages: const [
      Stage('relief', [Goal('siege', GroupBeaten('siege')), Goal('second', GroupBeaten('second'))], triggers: [
        Trigger('ambush', Units(area: Area(8, 1, 16, 5)), [
          Spawn('eburones', [(UnitType.soldierTroop, 18, 2), (UnitType.soldierTroop, 18, 3), (UnitType.soldierTroop, 19, 3)], tag: 'ambush'),
        ]),
        Trigger('wave', RoundReached(7), [
          Spawn('eburones', [(UnitType.soldierTroop, 26, 19), (UnitType.soldierTroop, 27, 19), (UnitType.soldierTroop, 28, 19), (UnitType.soldierTroop, 27, 18), (UnitType.ram, 26, 18)], tag: 'second'),
        ]),
      ]),
    ],
    defeat: const [Not(HeldPlace(25, 11, side: 'cicero'))],
    roundLimit: 30,
    stars: const [Goal('walls', LostAtMost(3, buildings: {BuildingType.wall}, side: 'cicero')), Goal('fast', ByRound(20))],
    locks: noRecruits,
    hints: const [Hint('paths', Not(RoundReached(5)))],
  ),
);
