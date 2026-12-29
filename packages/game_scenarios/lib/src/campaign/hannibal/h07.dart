import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'hannibal_kit.dart';

/// 7. Trebia, 218 BC: lure Sempronius over the cold river, where Mago waits in the gully.
final hannibalTrebia = mission(
  id: 'hannibal_07',
  title: 'The Trebia',
  rows: (Sketch(44, 24)
        ..water(22, 1, 23, 22)
        ..grass(22, 5, 23, 7)
        ..grass(22, 11, 23, 14)
        ..forest(25, 19, 31, 21)
        ..food(3, 17, 7, 19)
        ..mountain(1, 1, 8, 3))
      .rows,
  sides: [
    player([
      city(6, 11, level: 2), library(5, 11), barracks(6, 9), farm(3, 17), farm(4, 17), farm(5, 17), farm(6, 17), farm(7, 17),
      unit(UnitType.commander, 8, 11),
      ...block(UnitType.soldierTroop, 14, 9, 12, width: 2), ...block(UnitType.rider, 17, 4, 6, width: 2),
      ...block(UnitType.archer, 13, 10, 4), ...block(UnitType.archer, 11, 9, 3), ...block(UnitType.warElephant, 16, 11, 4),
    ], techs: punicTechs, stock: stock(food: 6500)),
    directed('rome', 'Army of Sempronius', [
      library(40, 4), house(38, 11),
      ...block(UnitType.legionary, 30, 8, 18, width: 3, tag: 'rome'), ...block(UnitType.archer, 34, 8, 6, width: 1, tag: 'rome'),
      ...block(UnitType.rider, 30, 3, 6, width: 3, tag: 'rome'),
    ], techs: romanTechs),
  ],
  wars: warWith(['rome']),
  objectives: Objectives(
    stages: const [
      Stage('lure', [Goal('lure', AnyOf([GroupIn({'rome'}, Area(1, 1, 21, 22), min: 10), Fired('break')]))]),
      Stage('destroy', [Goal('army', Fired('break'))]),
    ],
    triggers: const [
      // Sempronius does not wait: sooner or later he comes over, sooner if riders sting him.
      Trigger('march', AnyOf([RoundReached(8), Units(area: Area(24, 1, 34, 18))]), []),
      Trigger('mago', GroupIn({'rome'}, Area(1, 1, 21, 22), min: 6), [
        Spawn(you, [
          (UnitType.soldierTroop, 26, 19), (UnitType.soldierTroop, 27, 19), (UnitType.soldierTroop, 28, 19),
          (UnitType.soldierTroop, 26, 20), (UnitType.soldierTroop, 27, 20), (UnitType.soldierTroop, 28, 20),
          (UnitType.rider, 29, 19), (UnitType.rider, 30, 19), (UnitType.rider, 29, 20), (UnitType.rider, 30, 20),
        ], tag: 'mago'),
      ]),
      Trigger('break', GroupBroken({'rome'}, fewerThan: 18), [Rout({'rome'})]),
    ],
    // Mago and his men in the gully.
    waiting: const [
      Waiting('mago', UnitType.soldierTroop, 26, 19, goal: 'lure'), Waiting('mago', UnitType.soldierTroop, 27, 19, goal: 'lure'),
      Waiting('mago', UnitType.soldierTroop, 28, 19, goal: 'lure'), Waiting('mago', UnitType.soldierTroop, 26, 20, goal: 'lure'),
      Waiting('mago', UnitType.soldierTroop, 27, 20, goal: 'lure'), Waiting('mago', UnitType.soldierTroop, 28, 20, goal: 'lure'),
      Waiting('mago', UnitType.rider, 29, 19, goal: 'lure'), Waiting('mago', UnitType.rider, 30, 19, goal: 'lure'),
      Waiting('mago', UnitType.rider, 29, 20, goal: 'lure'), Waiting('mago', UnitType.rider, 30, 20, goal: 'lure'),
    ],
    orders: const [Order('rome', Assault(), when: Fired('march'))],
    defeat: const [commanderLost, Not(Buildings(BuildingType.cityCenter)), Not(Units(min: 10))],
    roundLimit: 60,
    stars: const [Goal('elephants', LostAtMost(0, units: {UnitType.warElephant})), Goal('fast', ByRound(30))],
    locks: antiquity,
    hints: const [Hint('lure', InStage('lure'))],
  ),
);
