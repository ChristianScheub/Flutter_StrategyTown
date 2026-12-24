import 'package:game_core/game_core.dart';

import '../mission_kit.dart';

/// 20. Alesia, 52 BC: close the ring round the town, then beat the army that comes to free it.
final alesia = mission(
  id: 'caesar_20',
  title: 'Alesia',
  rows: const [
    '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
    '~......................f.f.......~',
    '~..f...s..............ffffff.....~',
    'ffffff.s................f........~',
    '~..f...s.........................~',
    '~...........~~~........~~~~~~....~',
    '~...........~~~~~~~~~~~~~~~~~~~~~~',
    '~..............~~~~~~~~......~~~~~',
    '~................................~',
    '~............................^...~',
    '~............................^...~',
    '~.w..........................^^..~',
    '~.w..........................^...~',
    '~.w..............................~',
    '~................................~',
    '~................................~',
    '~................................~',
    '~...............~~~~~~~.......~~~~',
    '~...........~~~~~~~~~~~~~~~~~~~~~~',
    '~...........~~~~.......~~~~~~~...~',
    '~fffff...........................~',
    '~.f...................fffff......~',
    '~.......................f........~',
    '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
  ],
  sides: [
    player([
      city(9, 12, level: 4), library(8, 12), farm(2, 11), farm(2, 12), farm(2, 13),
      wall(18, 8), wall(18, 9), wall(18, 10), wall(18, 13), wall(18, 14), wall(18, 15), wall(18, 16),
      wall(5, 8), wall(5, 9), wall(5, 10), wall(5, 11), wall(5, 12), wall(5, 13), wall(5, 14), wall(5, 15), wall(5, 16),
      tower(17, 9), tower(17, 14),
      legion(16, 11), legion(16, 12), legion(15, 11), legion(15, 12), legion(7, 10), legion(7, 12), legion(7, 14), legion(8, 9),
      bowman(6, 9), bowman(6, 12), bowman(6, 15), bowman(15, 10), bowman(15, 14),
      unit(UnitType.architect, 16, 10), unit(UnitType.architect, 16, 13), unit(UnitType.commander, 10, 12),
    ], techs: {...romanTechs, 'quarrying', 'masonry'}, stock: stock(wood: 900, stone: 900, iron: 500, food: 2000)),
    scripted('alesia', 'Vercingetorix', SeatRole.guard, [
      city(26, 12, level: 3), troop(23, 11), troop(23, 12), troop(23, 13), bowman(25, 11), bowman(25, 13),
    ]),
    scripted('sortie', 'Sally from Alesia', SeatRole.assault),
    scripted('relief', 'The relief army', SeatRole.assault),
  ],
  wars: warWith(['alesia', 'sortie', 'relief']),
  alliances: const [Alliance(['alesia', 'sortie', 'relief'])],
  objectives: Objectives(
    stages: const [
      Stage('ring', [Goal('north', HeldPlace(18, 11)), Goal('south', HeldPlace(18, 12))]),
      Stage('relief', [Goal('relief', GroupBeaten('relief'))], triggers: [
        Trigger('relief', StageAge(1), [
          Spawn('relief', [
            (UnitType.soldierTroop, 2, 8), (UnitType.soldierTroop, 2, 9), (UnitType.soldierTroop, 2, 15), (UnitType.soldierTroop, 2, 16),
            (UnitType.soldierTroop, 3, 9), (UnitType.soldierTroop, 3, 15), (UnitType.archer, 1, 8), (UnitType.archer, 1, 16),
            (UnitType.soldierTroop, 2, 7), (UnitType.soldierTroop, 2, 17), (UnitType.soldierTroop, 3, 7), (UnitType.soldierTroop, 3, 17),
            (UnitType.ram, 1, 10), (UnitType.ram, 1, 14),
          ], tag: 'relief'),
          Spawn('sortie', [(UnitType.soldierTroop, 22, 11), (UnitType.soldierTroop, 22, 12), (UnitType.soldierTroop, 22, 13)], tag: 'sortie'),
        ]),
      ]),
    ],
    defeat: const [Not(HeldPlace(9, 12))],
    roundLimit: 40,
    stars: const [Goal('walls', LostAtMost(0, buildings: {BuildingType.wall})), Goal('fast', ByRound(28))],
    locks: noRecruits,
    hints: const [Hint('ring', AnyOf([Not(HeldPlace(18, 11)), Not(HeldPlace(18, 12))]))],
  ),
);
