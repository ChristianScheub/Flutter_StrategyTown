import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';

/// 15. The Rhine, 55 BC: hold the bridgehead and come back.
final rhineCrossing = mission(
  id: 'caesar_15',
  title: 'The Rhine Crossing',
  rows: (Sketch(28, 16)..water(12, 1, 14, 14)..grass(12, 7, 14, 8)..forest(18, 2, 23, 4)..forest(18, 11, 23, 13)..forest(2, 2, 4, 4)..food(5, 3, 7, 3)).rows,
  sides: [
    player([
      city(6, 7, level: 4), library(5, 7), farm(3, 6), farm(3, 7), farm(3, 8), barracks(6, 9), tower(15, 7),
      legion(15, 8), legion(16, 7), legion(16, 8), bowman(15, 6), bowman(16, 9), unit(UnitType.commander, 10, 7),
      legion(10, 8),
    ], techs: romanTechs, stock: stock(wood: 600, stone: 300, iron: 400, food: 900)),
    scripted('germans', 'Germans', SeatRole.guard, [tower(24, 7), troop(23, 7), troop(23, 8), bowman(24, 8), troop(22, 6), troop(22, 9)]),
  ],
  wars: warWith(['germans']),
  objectives: Objectives(
    stages: const [
      Stage('bridgehead', [Goal('hold', StageAge(6))], triggers: [
        Trigger('attack', RoundReached(3), [
          Spawn('germans', [(UnitType.soldierTroop, 19, 6), (UnitType.soldierTroop, 19, 9)], tag: 'probe'),
        ]),
      ]),
      Stage('return', [Goal('back', AllOf([Not(Units(area: Area(12, 1, 27, 14))), Units()]))]),
    ],
    defeat: const [Not(HeldPlace(6, 7)), Not(HeldPlace(15, 7))],
    roundLimit: 40,
    stars: const [Goal('raze', Not(HeldPlace(24, 7, side: 'germans'))), Goal('fast', ByRound(25))],
    locks: Locks(techs: laterTechs),
    hints: const [Hint('guard', Not(RoundReached(7)))],
  ),
);
