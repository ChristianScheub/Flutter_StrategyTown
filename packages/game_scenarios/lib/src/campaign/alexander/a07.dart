import 'package:game_core/game_core.dart';

import '../caesar/life_kit.dart';
import '../mission_kit.dart';
import '../sketch.dart';

/// The Jaxartes, 329 BC: the catapults answer over the river, then the riders turn back through the ford.
final alexanderJaxartes = mission(
  id: 'alexander_07',
  title: 'The Jaxartes',
  rows: (Sketch(34, 24)
        ..water(15, 1, 16, 17)
        ..water(15, 20, 16, 22))
      .rows,
  sides: [
    player([
      library(2, 10),
      unit(UnitType.commander, 6, 10), ...block(UnitType.pikeman, 11, 7, 8), ...block(UnitType.rider, 9, 12, 6),
      ...block(UnitType.archer, 12, 8, 6), ...block(UnitType.catapult, 4, 8, 4), ...block(UnitType.archer, 5, 7, 3),
    ], techs: {...macedonTechs, 'siege_engineering', 'siege_crews'}, stock: stock(wood: 300, stone: 100, iron: 100, food: 4200)),
    // The riders and archers at the bank come to the water to whoever stands on the other side, and never cross: there
    // the catapults reach them. They turn for the ford when enough of them have fallen. The riders farther out wait for
    // that turn unless they are hit.
    directed('scythians', 'Scythians', [
      ...block(UnitType.rider, 18, 6, 10, tag: 'bank'), ...block(UnitType.archer, 19, 6, 10, tag: 'bank'),
      ...block(UnitType.rider, 28, 6, 8, tag: 'far'),
    ]),
  ],
  wars: warWith(['scythians']),
  objectives: Objectives(
    places: const [
      NamedPlace('river_bank', 13, 10, stages: {'guns'}),
      NamedPlace('other_bank', 18, 10, stages: {'bank'}),
    ],
    stages: const [
      Stage('guns', [Goal('guns', Units(types: {UnitType.catapult}, min: 3, area: Area(12, 4, 14, 17)))], triggers: [
        // Riders who crossed lower down go for the catapults on the way.
        Trigger('raid', RoundReached(1), [
          Spawn('scythians', [(UnitType.rider, 8, 21), (UnitType.rider, 8, 22), (UnitType.rider, 9, 22), (UnitType.rider, 10, 22)], tag: 'raid'),
        ], warning: 2),
      ]),
      Stage('bank', [Goal('bank', GroupBroken({'bank'}, fewerThan: 8))]),
      Stage('turn', [Goal('turn', GroupBroken({'bank', 'far'}, fewerThan: 6))], triggers: [
        Trigger('turn', StageAge(1), []),
      ]),
    ],
    orders: [
      Order('scythians', Assault(), groups: {'raid'}),
      Order('scythians', Assault(), groups: {'bank', 'far'}, when: Fired('turn')),
      Order('scythians', Flee(Area(26, 4, 31, 20)), groups: {'bank'}, when: InStage('turn')),
      garrison('scythians', Area(18, 6, 19, 15), groups: {'bank'}),
      Order('scythians', Hold(Area(28, 6, 28, 13)), groups: {'far'}, id: 'farWaits', until: GroupStruck({'far'})),
    ],
    defeat: const [
      commanderLost,
      AllOf([InStage('guns'), Not(Units(types: {UnitType.catapult}, min: 3))]),
      Not(Units(min: 8)),
    ],
    roundLimit: 60,
    stars: const [Goal('catapults', LostAtMost(0, units: {UnitType.catapult})), Goal('fast', ByRound(30))],
    locks: antiquity,
    hints: const [Hint('reach', InStage('bank'))],
  ),
);
