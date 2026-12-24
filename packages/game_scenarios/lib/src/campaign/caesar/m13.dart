import 'package:game_core/game_core.dart';

import '../mission_kit.dart';

/// 13. The Sabis, 57 BC: the Nervii come over the fords while the legions are still scattered.
final sabis = mission(
  id: 'caesar_13',
  title: 'The Sabis',
  rows: const [
    '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
    '~.................~~.........~',
    '~..s.....^^^^.....~~.........~',
    '~..s......................f..~',
    '~......................fffff.~',
    '~......................fffff.~',
    '~................~~....fffff.~',
    '~.................~~.........~',
    '~.................~~.........~',
    '~..w..............~~.........~',
    '~..w...............~~........~',
    '~..w.......ff.....~~.........~',
    '~...........f.....~~....f....~',
    '~.................~~...fffff.~',
    '~.....................fffffff~',
    '~......................fffff.~',
    '~.......................f....~',
    '~.................~~.........~',
    '~.................~~.........~',
    '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
  ],
  sides: [
    player([
      city(7, 10, level: 3), library(6, 10), house(4, 6), farm(3, 9), farm(3, 10), farm(3, 11),
      legion(4, 3), legion(5, 16), legion(12, 7), legion(13, 16), legion(9, 14), legion(13, 4),
      bowman(8, 9), bowman(6, 13), bowman(10, 6), unit(UnitType.commander, 8, 10),
    ], techs: romanTechs, stock: stock(wood: 300, stone: 200, iron: 200, food: 1200)),
    scripted('nervii', 'Nervii', SeatRole.assault),
  ],
  wars: warWith(['nervii']),
  objectives: Objectives(
    stages: const [
      Stage('stand', [Goal('north', GroupBeaten('north')), Goal('south', GroupBeaten('south'))], triggers: [
        Trigger('first', RoundReached(2), [
          Spawn('nervii', [
            (UnitType.soldierTroop, 21, 3), (UnitType.soldierTroop, 21, 4), (UnitType.soldierTroop, 22, 4), (UnitType.soldierTroop, 22, 5),
            (UnitType.soldierTroop, 21, 5), (UnitType.archer, 23, 4),
          ], tag: 'north'),
        ]),
        Trigger('second', RoundReached(5), [
          Spawn('nervii', [
            (UnitType.soldierTroop, 21, 14), (UnitType.soldierTroop, 21, 15), (UnitType.soldierTroop, 22, 15), (UnitType.soldierTroop, 22, 16),
            (UnitType.soldierTroop, 21, 16), (UnitType.archer, 23, 15),
          ], tag: 'south'),
        ]),
      ]),
    ],
    defeat: const [Not(HeldPlace(7, 10))],
    roundLimit: 30,
    stars: const [
      Goal('few', LostAtMost(3, units: {UnitType.legionary, UnitType.archer, UnitType.commander})),
      Goal('baggage', HeldPlace(4, 6)),
    ],
    locks: noRecruits,
    hints: const [Hint('gather', Not(RoundReached(5)))],
  ),
);
