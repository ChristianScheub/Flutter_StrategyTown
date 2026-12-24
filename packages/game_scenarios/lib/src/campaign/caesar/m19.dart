import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';

/// 19. Gergovia, 52 BC: take the outwork and know when to go back.
final gergovia = mission(
  id: 'caesar_19',
  title: 'Gergovia',
  rows: (Sketch(30, 18)..mountain(19, 1, 27, 4)..mountain(19, 12, 27, 16)..mountain(27, 5, 28, 11)..forest(9, 2, 12, 4)..forest(9, 13, 12, 15)..food(1, 7, 1, 9)).rows,
  sides: [
    player([
      city(5, 8, level: 4), library(4, 8), farm(3, 7), farm(3, 8), farm(3, 9), barracks(5, 10),
      legion(8, 6), legion(8, 7), legion(8, 8), legion(8, 9), legion(8, 10), legion(7, 7), legion(7, 9),
      bowman(7, 8), bowman(7, 6), bowman(7, 10), unit(UnitType.rider, 9, 7), unit(UnitType.commander, 6, 8),
    ], techs: romanTechs, stock: stock(wood: 500, stone: 300, iron: 400, food: 1200)),
    scripted('heights', 'Arverni of the heights', SeatRole.guard,
        [tower(20, 8), troop(19, 7), troop(19, 9), bowman(21, 8), city(25, 8, level: 3), wall(23, 7), wall(23, 8), wall(23, 9), troop(24, 7), troop(24, 9)]),
    scripted('flank', 'Arverni of the flank', SeatRole.assault),
  ],
  wars: warWith(['heights', 'flank']),
  alliances: const [Alliance(['heights', 'flank'])],
  objectives: Objectives(
    stages: const [
      Stage('outwork', [Goal('take', Not(HeldPlace(20, 8, side: 'heights')))], triggers: [
        Trigger('flank', RoundReached(8), [
          Spawn('flank', [(UnitType.soldierTroop, 16, 2), (UnitType.soldierTroop, 16, 3), (UnitType.soldierTroop, 16, 15), (UnitType.soldierTroop, 16, 14)], tag: 'flank'),
        ]),
      ]),
      Stage('back', [Goal('home', Units(min: 6, area: Area(1, 1, 10, 16)))]),
    ],
    defeat: const [Not(HeldPlace(5, 8)), Not(Units(min: 6))],
    roundLimit: 40,
    stars: const [Goal('army', Units(min: 10)), Goal('commander', LostAtMost(0, units: {UnitType.commander}))],
    locks: Locks(techs: laterTechs),
    hints: const [Hint('return', Not(HeldPlace(20, 8, side: 'heights')))],
  ),
);
