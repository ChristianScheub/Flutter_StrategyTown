import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'hannibal_kit.dart';

/// 4. The Rhone, 218 BC: Hanno goes round by the upper ford, then the army strikes and the elephants cross.
final hannibalRhone = mission(
  id: 'hannibal_04',
  title: 'The Rhone',
  rows: (Sketch(36, 24)
        ..water(16, 1, 19, 22)
        ..grass(16, 3, 19, 4)
        ..grass(16, 14, 19, 14)
        ..forest(10, 1, 13, 2)
        ..forest(28, 18, 31, 21))
      .rows,
  sides: [
    player([
      library(3, 12),
      unit(UnitType.commander, 6, 14),
      ...block(UnitType.soldierTroop, 11, 11, 8, width: 2), ...block(UnitType.rider, 9, 3, 4, width: 2),
      ...block(UnitType.archer, 13, 12, 3), ...block(UnitType.warElephant, 7, 16, 4, width: 2),
    ], techs: punicTechs, stock: stock(food: 4600)),
    directed('volcae', 'Volcae', [
      house(28, 13),
      ...block(UnitType.soldierTroop, 21, 11, 14, width: 2, tag: 'bank'), ...block(UnitType.archer, 23, 11, 2, tag: 'shore'), ...block(UnitType.archer, 23, 16, 2, tag: 'shore'),
      ...block(UnitType.soldierTroop, 25, 10, 6, tag: 'rear'),
    ]),
  ],
  wars: warWith(['volcae']),
  objectives: Objectives(
    places: const [
      NamedPlace('far_bank', 20, 14, stages: {'across'}),
      NamedPlace('upper_ford', 16, 3, stages: {'across'}),
    ],
    stages: const [
      Stage('across', [
        Goal('elephants', AllOf([
          Units(types: {UnitType.warElephant}, area: Area(20, 1, 34, 22)),
          Not(Units(types: {UnitType.warElephant}, area: Area(1, 1, 19, 22))),
        ])),
        Goal('volcae', AnyOf([GroupBroken({'bank', 'shore', 'rear'}, fewerThan: 8), Fired('gone')])),
      ]),
    ],
    triggers: const [
      // Hanno is over: the rear turns on them.
      Trigger('flank', Units(min: 2, area: Area(20, 1, 34, 8)), []),
      Trigger('gone', GroupBroken({'bank', 'shore', 'rear'}, fewerThan: 8), [Rout({'bank', 'shore', 'rear'})]),
    ],
    orders: [
      const Order('volcae', Assault(), groups: {'rear'}, when: Fired('flank')),
      // The spearmen hold the bank where they stand: when they all move, they pile up at the ford and the model
      // solution loses. Their archers, at both ends of the line, answer for them along the water's edge, no further.
      const Order('volcae', Stand(), groups: {'bank'}),
      garrison('volcae', const Area(21, 10, 23, 18), groups: {'shore'}, leash: 0),
    ],
    defeat: const [commanderLost, Not(Units(types: {UnitType.warElephant}))],
    roundLimit: 60,
    stars: const [
      Goal('keepElephants', LostAtMost(0, units: {UnitType.warElephant})),
      Goal('fast', ByRound(25)),
    ],
    locks: antiquity,
    hints: const [Hint('ford', Not(Fired('flank')), at: Position(x: 16, y: 3))],
  ),
);
