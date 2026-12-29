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
        ..stone(14, 6, 14, 13) // the line to fall back behind
        ..forest(12, 2, 15, 3)
        ..forest(10, 16, 14, 17))
      .rows,
  sides: [
    player([
      library(2, 10),
      unit(UnitType.commander, 4, 10),
      ...block(UnitType.rider, 8, 7, 8, width: 2), ...block(UnitType.rider, 3, 6, 4), ...block(UnitType.soldierTroop, 6, 7, 6), ...block(UnitType.archer, 5, 8, 2),
    ], techs: punicTechs, stock: stock(food: 2400)),
    directed('rome', "Scipio's riders", [
      library(33, 4), tower(28, 8),
      unit(UnitType.commander, 22, 12, 'consul'),
      ...block(UnitType.rider, 17, 6, 8, width: 2, tag: 'horse'), ...block(UnitType.archer, 19, 8, 4, width: 2, tag: 'foot'),
      ...block(UnitType.legionary, 22, 8, 3, tag: 'foot'),
    ], techs: romanTechs),
  ],
  wars: warWith(['rome']),
  objectives: Objectives(
    places: const [
      NamedPlace('stones', 14, 10, stages: {'draw'}),
      NamedPlace('crossing', 25, 9, stages: {'ford'}),
    ],
    stages: const [
      // The yielding line, before it counts at Cannae: let their riders come on.
      Stage('draw', [Goal('draw', AnyOf([GroupIn({'horse'}, Area(1, 1, 15, 18), min: 3), GroupBroken({'horse'}, fewerThan: 4)]))]),
      Stage('horse', [Goal('horse', GroupBeaten('horse'))]),
      Stage('ford', [Goal('ford', Units(min: 4, area: Area(24, 8, 28, 11)))]),
    ],
    // The Numidians ride in from the side once the riders are at it, by round 5 at the latest.
    triggers: const [
      Trigger('numidians', AnyOf([RoundReached(2), GroupBroken({'horse'}, fewerThan: 6)]), [
        Spawn(you, [(UnitType.rider, 18, 17), (UnitType.rider, 19, 17), (UnitType.rider, 18, 18), (UnitType.rider, 19, 18)],
            tag: 'numidians'),
      ], warning: 2),
    ],
    orders: const [
      Order('rome', Assault(), groups: {'horse'}),
      // The foot guards the crossing: free, holding until hit or sallying, it costs the star for few riders lost.
      Order('rome', Stand(), groups: {'foot'}),
      // Scipio gets away over the river once his horse is gone.
      Order('rome', Flee(Area(30, 8, 34, 11)), groups: {'consul'}, when: GroupBeaten('horse')),
      Order('rome', Hold(Area(20, 7, 24, 12)), groups: {'consul'}),
    ],
    defeat: const [commanderLost, Not(Units(min: 6))],
    roundLimit: 40,
    stars: const [Goal('riders', LostAtMost(3, units: {UnitType.rider})), Goal('fast', ByRound(20))],
    locks: antiquity,
    hints: const [Hint('side', Not(InStage('ford')))],
  ),
);
