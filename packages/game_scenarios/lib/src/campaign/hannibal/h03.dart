import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'hannibal_kit.dart';

/// The house of the chief of the second valley.
const _chief = Position(x: 22, y: 17);

/// 3. Gaul, 218 BC: fight one tribe or win the other over, and get to the Rhone.
final hannibalGaul = mission(
  id: 'hannibal_03',
  title: 'Through Gaul',
  rows: (Sketch(40, 22)
        ..mountain(10, 9, 28, 11)
        ..forest(14, 2, 18, 4)
        ..forest(12, 19, 16, 20)
        ..forest(30, 8, 32, 13)
        ..water(37, 1, 38, 20))
      .rows,
  sides: [
    player([
      library(2, 2),
      unit(UnitType.commander, 3, 11),
      ...block(UnitType.soldierTroop, 5, 7, 8, width: 2), ...block(UnitType.rider, 7, 9, 4), ...block(UnitType.archer, 4, 8, 3),
      ...block(UnitType.warElephant, 4, 13, 2),
    ], techs: punicTechs, stock: stock(food: 3800)),
    directed('hostile', 'Upper valley tribe', [
      house(24, 4), ...block(UnitType.soldierTroop, 22, 5, 8, width: 4, tag: 'tribe'),
    ], otherwise: const Stand()),
    directed('friend', 'Lower valley tribe', [
      house(_chief.x, _chief.y), ...block(UnitType.soldierTroop, 24, 16, 8, width: 4, tag: 'allies'),
    ], otherwise: const Stand()),
  ],
  wars: warWith(['hostile']),
  objectives: Objectives(
    places: const [
      NamedPlace('hostile_tribe', 24, 4, stages: {'passage'}),
      NamedPlace('rhone', 34, 11, stages: {'river'}),
      NamedPlace('chief', 22, 17, stages: {'passage', 'river'}),
    ],
    stages: const [
      Stage('passage', [Goal('tribe', GroupBeaten('tribe'))]),
      Stage('river', [Goal('rhone', Units(min: 10, area: Area(32, 1, 36, 20)))]),
    ],
    triggers: const [
      Trigger('friendship', Units(types: {UnitType.commander}, area: Area(20, 15, 23, 19)), [ChangeSide('friend')]),
    ],
    orders: const [Order('friend', Assault(), when: Fired('friendship'))],
    defeat: const [commanderLost, Not(Units(min: 10))],
    roundLimit: 60,
    stars: const [
      Goal('ally', Fired('friendship')),
      Goal('elephants', LostAtMost(0, units: {UnitType.warElephant})),
    ],
    locks: antiquity,
    hints: const [Hint('chief', Not(Fired('friendship')), at: _chief)],
  ),
);
