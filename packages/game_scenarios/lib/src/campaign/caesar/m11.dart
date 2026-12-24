import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';

/// 11. Bibracte, 58 BC: hold the hill against two columns.
final bibracte = mission(
  id: 'caesar_11',
  title: 'Bibracte',
  rows: (Sketch(26, 16)..mountain(3, 2, 5, 3)..mountain(3, 12, 5, 13)..forest(12, 2, 15, 3)..forest(12, 12, 15, 13)..food(1, 6, 1, 8)).rows,
  sides: [
    player([
      city(5, 7, level: 3), library(4, 7), farm(3, 6), farm(3, 7), farm(3, 8), barracks(5, 9), wall(9, 5), wall(9, 9),
      tower(8, 7), legion(8, 5), legion(8, 6), legion(8, 8), legion(8, 9), bowman(7, 6), bowman(7, 8),
      unit(UnitType.commander, 7, 7),
    ], techs: romanTechs, stock: stock(wood: 500, stone: 300, iron: 300, food: 700)),
    scripted('helvetii', 'Helvetii', SeatRole.assault, [
      troop(22, 4, 'north'), troop(22, 5, 'north'), troop(23, 4, 'north'), troop(23, 5, 'north'),
      troop(22, 10, 'south'), troop(22, 11, 'south'), troop(23, 10, 'south'), troop(23, 11, 'south'), bowman(23, 9, 'south'),
    ]),
  ],
  wars: warWith(['helvetii']),
  objectives: Objectives(
    stages: const [
      Stage('hold', [Goal('hold', RoundReached(14))]),
      Stage('break', [Goal('north', GroupBeaten('north')), Goal('south', GroupBeaten('south'))]),
    ],
    defeat: const [Not(HeldPlace(5, 7))],
    roundLimit: 40,
    stars: const [Goal('legions', LostAtMost(0, units: {UnitType.legionary})), Goal('fast', ByRound(20))],
    locks: Locks(techs: laterTechs),
    hints: const [Hint('hill', Not(RoundReached(8)))],
  ),
);
