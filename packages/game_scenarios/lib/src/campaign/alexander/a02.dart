import 'package:game_core/game_core.dart';

import '../caesar/life_kit.dart';
import '../mission_kit.dart';
import '../sketch.dart';

/// The Granicus, 334 BC: cross at the fords, beat the Persian horse, take the camp.
final alexanderGranicus = mission(
  id: 'alexander_02',
  title: 'The Granicus',
  rows: (Sketch(34, 22)
        ..water(14, 1, 15, 4)
        ..water(14, 7, 15, 9)
        ..water(14, 12, 15, 14)
        ..water(14, 17, 15, 20)
        ..mountain(22, 1, 23, 5)
        ..mountain(22, 16, 23, 20))
      .rows,
  sides: [
    player([
      library(2, 10),
      unit(UnitType.commander, 8, 11), ...block(UnitType.pikeman, 11, 5, 10), ...block(UnitType.rider, 10, 7, 8),
      ...block(UnitType.archer, 9, 9, 4), ...block(UnitType.archer, 7, 5, 2), ...block(UnitType.pikeman, 6, 5, 4), ...block(UnitType.rider, 8, 14, 2),
    ], techs: macedonTechs, stock: stock(wood: 200, stone: 100, iron: 100, food: 3800)),
    // The horse waits behind the river until it is hit; the camp's guard stays at the camp.
    directed('persians', 'Persian satraps', [
      ...block(UnitType.rider, 18, 4, 7, tag: 'horse'), ...block(UnitType.rider, 18, 12, 7, tag: 'horse'),
      ...block(UnitType.archer, 19, 8, 6, tag: 'horse'),
      ...block(UnitType.mercenary, 28, 6, 5, tag: 'camp'), ...block(UnitType.mercenary, 28, 12, 5, tag: 'camp'),
      // Without shooters of its own the camp could be worn down by archers who step back after each shot.
      unit(UnitType.archer, 29, 8, 'camp'), unit(UnitType.archer, 29, 14, 'camp'),
      fortress(30, 11),
    ]),
  ],
  wars: warWith(['persians']),
  objectives: Objectives(
    places: const [
      NamedPlace('ford_north', 14, 5, stages: {'cross'}),
      NamedPlace('ford_middle', 14, 10, stages: {'cross'}),
      NamedPlace('ford_south', 14, 15, stages: {'cross'}),
      NamedPlace('far_bank', 17, 10, stages: {'cross'}),
      NamedPlace('persian_camp', 30, 11, stages: {'camp'}),
    ],
    stages: const [
      Stage('cross', [Goal('cross', Units(min: 8, area: Area(16, 1, 32, 20)))]),
      Stage('horse', [Goal('horse', GroupBroken({'horse'}, fewerThan: 5))]),
      Stage('camp', [Goal('camp', Not(HeldPlace(30, 11, side: 'persians')))]),
    ],
    triggers: const [Trigger('across', Units(area: Area(16, 1, 32, 20)), [])],
    orders: [
      const Order('persians', Assault(), groups: {'horse'}, when: Fired('across')),
      const Order('persians', Hold(Area(18, 4, 19, 18)), groups: {'horse'}, id: 'horseStands', until: GroupStruck({'horse'})),
      garrison('persians', Area(28, 6, 31, 16), groups: {'camp'}, leash: 2),
    ],
    defeat: const [commanderLost, Not(Units(min: 8))],
    roundLimit: 60,
    stars: const [Goal('riders', LostAtMost(4, units: {UnitType.rider})), Goal('fast', ByRound(25))],
    locks: antiquity,
    hints: const [Hint('ford', InStage('cross'))],
  ),
);
