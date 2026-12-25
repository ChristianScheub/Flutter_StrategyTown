import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'hannibal_kit.dart';

/// 5. The Alps, 218 BC: up to the pass and down into Italy, through three ambushes.
final hannibalAlps = mission(
  id: 'hannibal_05',
  title: 'The Alps',
  rows: (Sketch(46, 24)
        ..mountain(1, 1, 44, 22)
        ..grass(1, 9, 10, 15) // the valley of the march
        ..grass(11, 11, 22, 12) // the short, narrow way
        ..grass(8, 4, 9, 8) // the long way round
        ..grass(10, 4, 25, 5)
        ..grass(24, 6, 25, 9)
        ..grass(22, 10, 27, 13) // the pass
        ..grass(28, 11, 34, 13)
        ..grass(34, 7, 44, 18)) // the plain of Italy
      .rows,
  sides: [
    player([
      library(1, 15),
      unit(UnitType.commander, 2, 12),
      ...block(UnitType.soldierTroop, 5, 10, 12, width: 3), ...block(UnitType.rider, 8, 10, 4), ...block(UnitType.archer, 4, 10, 3),
      ...block(UnitType.warElephant, 2, 14, 4, width: 4), ...block(UnitType.farmer, 2, 9, 2, width: 2),
    ], techs: punicTechs, stock: stock(food: 5200)),
    scripted('tribes', 'Tribes of the mountains', SeatRole.assault, [house(24, 10)]),
    scripted('town', 'Taurini', SeatRole.guard, [house(42, 12)]),
  ],
  wars: warWith(['tribes']),
  objectives: Objectives(
    stages: const [
      Stage('pass', [Goal('pass', Units(min: 1, area: Area(22, 10, 27, 13)))]),
      Stage('italy', [Goal('italy', Units(min: 10, area: Area(36, 7, 44, 18)))]),
    ],
    triggers: const [
      Trigger('first', Units(area: Area(12, 11, 14, 12)), [
        Spawn('tribes', [(UnitType.soldierTroop, 18, 11), (UnitType.soldierTroop, 18, 12), (UnitType.soldierTroop, 19, 11),
          (UnitType.soldierTroop, 19, 12), (UnitType.archer, 20, 11), (UnitType.archer, 20, 12)], tag: 'first'),
      ]),
      Trigger('long', Units(area: Area(11, 4, 14, 5)), [
        Spawn('tribes', [(UnitType.soldierTroop, 21, 4), (UnitType.soldierTroop, 21, 5), (UnitType.soldierTroop, 22, 4),
          (UnitType.archer, 23, 4)], tag: 'long'),
      ]),
      Trigger('second', Units(area: Area(23, 10, 27, 13)), [
        Spawn('tribes', [(UnitType.soldierTroop, 30, 11), (UnitType.soldierTroop, 30, 12), (UnitType.soldierTroop, 30, 13),
          (UnitType.soldierTroop, 31, 11), (UnitType.archer, 32, 12), (UnitType.archer, 32, 13)], tag: 'second'),
      ]),
      Trigger('third', Units(area: Area(33, 11, 35, 13)), [
        Spawn('tribes', [(UnitType.soldierTroop, 37, 8), (UnitType.soldierTroop, 37, 9), (UnitType.soldierTroop, 37, 16),
          (UnitType.soldierTroop, 37, 17), (UnitType.archer, 38, 8), (UnitType.archer, 38, 17)], tag: 'third'),
      ]),
    ],
    defeat: const [commanderLost, Not(Units(min: 10))],
    roundLimit: 70,
    stars: const [Goal('elephants', Units(types: {UnitType.warElephant}, min: 2, area: Area(36, 7, 44, 18))), Goal('fast', ByRound(40))],
    locks: antiquity,
    hints: const [Hint('way', InStage('pass'), at: Position(x: 8, y: 8))],
  ),
);
