import 'package:game_core/game_core.dart';

import '../mission_kit.dart';

/// 11. The grain road, 58 BC: bring the carts over the river and round the ridge to the camp.
final bibracte = mission(
  id: 'caesar_11',
  title: 'The Grain Road',
  rows: const [
    '~~~~~~~~~~~~~~~~~~~~~~~~',
    '~............~.........~',
    '~............~.........~',
    '~.ss...................~',
    '~..s...................~',
    '~............~.........~',
    '~......^..^..~.........~',
    '~^^^^^^^^^^^^..^.......~',
    '~^^^^^^^^^^^^^^^.......~',
    '~...........^^^^.......~',
    '~......................~',
    '~......................~',
    '~........ffff..........~',
    '~......................~',
    '~~~~~~~~~~~~~~~~~~~~~~~~',
  ],
  sides: [
    player([
      unit(UnitType.farmer, 2, 11), unit(UnitType.farmer, 2, 12), unit(UnitType.farmer, 3, 11), unit(UnitType.farmer, 3, 12),
      legion(5, 11), legion(5, 12), legion(6, 11), legion(6, 12), legion(4, 10), bowman(4, 11), bowman(4, 12),
      unit(UnitType.commander, 5, 10),
      // Where the carts are headed: seen from the start of the road as the place to reach.
      fortress(7, 3),
    ], stock: stock(wood: 200, stone: 100, iron: 100, food: 1500)),
    scripted('helvetii', 'Helvetii', SeatRole.assault),
    scripted('blockade', 'Helvetian blockade', SeatRole.guard, [troop(15, 3), troop(15, 4), bowman(16, 2)]),
  ],
  wars: warWith(['helvetii', 'blockade']),
  alliances: const [Alliance(['helvetii', 'blockade'])],
  objectives: Objectives(
    stages: const [
      Stage('road', [Goal('camp', Units(types: {UnitType.farmer}, min: 3, area: Area(6, 2, 8, 4)))], triggers: [
        Trigger('rear', Units(types: {UnitType.farmer}, area: Area(9, 9, 22, 13)), [
          Spawn('helvetii', [(UnitType.soldierTroop, 2, 10), (UnitType.soldierTroop, 2, 13)], tag: 'rear'),
        ]),
        Trigger('flank', Units(types: {UnitType.farmer}, area: Area(16, 1, 22, 9)), [
          Spawn('helvetii', [(UnitType.soldierTroop, 21, 2), (UnitType.soldierTroop, 22, 2)], tag: 'flank'),
        ]),
      ]),
    ],
    defeat: const [Not(Units(types: {UnitType.farmer}, min: 3))],
    roundLimit: 40,
    stars: const [Goal('all', LostAtMost(0, units: {UnitType.farmer})), Goal('fast', ByRound(26))],
    locks: noRecruits,
    hints: const [Hint('road', Not(Units(types: {UnitType.farmer}, area: Area(9, 9, 22, 13))))],
  ),
);
