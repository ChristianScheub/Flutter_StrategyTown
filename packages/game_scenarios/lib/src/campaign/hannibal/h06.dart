import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'hannibal_kit.dart';

/// 6. Ticinus, 218 BC: beat the Roman horse, then take the ford the consul came over.
final hannibalTicinus = mission(
  id: 'hannibal_06',
  title: 'Ticinus',
  rows: (Sketch(36, 20)
        ..water(24, 1, 26, 18)
        ..grass(24, 9, 26, 10)
        ..forest(12, 2, 15, 3)
        ..forest(10, 16, 14, 17))
      .rows,
  sides: [
    player([
      library(2, 10),
      unit(UnitType.commander, 4, 10),
      ...block(UnitType.rider, 8, 7, 8, width: 2), ...block(UnitType.soldierTroop, 6, 7, 6), ...block(UnitType.archer, 5, 8, 2),
    ], techs: punicTechs, stock: stock(food: 2400)),
    scripted('rome', 'Riders of Scipio', SeatRole.guard, [
      library(33, 4), tower(28, 8),
      ...block(UnitType.rider, 17, 6, 8, width: 2, tag: 'horse'), ...block(UnitType.archer, 19, 8, 4, width: 2, tag: 'foot'),
      ...block(UnitType.legionary, 22, 8, 3, tag: 'foot'),
    ], romanTechs),
  ],
  wars: warWith(['rome']),
  objectives: Objectives(
    stages: const [
      Stage('horse', [Goal('horse', GroupBeaten('horse'))]),
      Stage('ford', [Goal('ford', Units(min: 4, area: Area(24, 8, 28, 11)))]),
    ],
    // The Numidians come in from the side once the riders are at it.
    triggers: const [
      Trigger('numidians', AnyOf([RoundReached(5), GroupBroken({'horse'}, fewerThan: 6)]), [
        Spawn(you, [(UnitType.rider, 18, 16), (UnitType.rider, 19, 16), (UnitType.rider, 18, 17), (UnitType.rider, 19, 17)],
            tag: 'numidians'),
      ]),
    ],
    orders: const [
      Order('rome', Assault(), groups: {'horse'}),
      Order('rome', Hold(Area(20, 7, 24, 12)), groups: {'foot'}),
    ],
    defeat: const [commanderLost, Not(Units(min: 6))],
    roundLimit: 40,
    stars: const [Goal('riders', LostAtMost(3, units: {UnitType.rider})), Goal('fast', ByRound(20))],
    locks: antiquity,
    hints: const [Hint('side', InStage('horse'))],
  ),
);
