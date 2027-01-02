import 'package:game_core/game_core.dart';

import '../caesar/life_kit.dart';
import '../mission_kit.dart';
import '../sketch.dart';

/// The Persian Gates, 330 BC: a shepherd's path leads round the wall.
final alexanderGates = mission(
  id: 'alexander_05',
  title: 'The Persian Gates',
  rows: (Sketch(36, 22)
        ..mountain(14, 1, 18, 3)
        ..mountain(14, 7, 18, 8)
        ..mountain(14, 12, 18, 20)
        ..forest(12, 4, 13, 6)
        ..forest(19, 3, 21, 7))
      .rows,
  fogOfWar: true,
  sides: [
    player([
      library(2, 10),
      unit(UnitType.commander, 6, 10), ...block(UnitType.pikeman, 9, 5, 10), ...block(UnitType.soldierTroop, 8, 8, 4),
      ...block(UnitType.rider, 7, 8, 4), ...block(UnitType.archer, 5, 8, 3),
    ], techs: macedonTechs, stock: stock(wood: 200, stone: 100, iron: 100, food: 3800)),
    // A garrison: it shut the pass and stays at it, at the gate as at Persepolis.
    directed('gates', 'Persian defenders', [
      wall(16, 9), wall(16, 10), wall(16, 11), tower(19, 10),
      ...block(UnitType.soldierTroop, 18, 9, 3, tag: 'gatehouse'), ...block(UnitType.soldierTroop, 20, 9, 3, tag: 'gatehouse'), ...block(UnitType.archer, 21, 9, 4, tag: 'gatehouse'),
      city(31, 10, level: 1), ...block(UnitType.soldierTroop, 30, 8, 2, tag: 'town'), ...block(UnitType.soldierTroop, 30, 12, 2, tag: 'town'),
    ]),
  ],
  wars: warWith(['gates']),
  objectives: Objectives(
    orders: [
      // The gatehouse garrison stays behind its wall and meets whoever comes to it; the town's covers the town itself.
      garrison('gates', const Area(18, 9, 21, 12), groups: {'gatehouse'}, leash: 0),
      garrison('gates', const Area(30, 8, 32, 13), groups: {'town'}, leash: 2),
    ],
    places: const [
      NamedPlace('behind_gate', 23, 4, stages: {'path'}, hidden: true),
      NamedPlace('shepherd_path', 16, 5, stages: {'path'}, hidden: true),
      NamedPlace('gate_tower', 19, 10, stages: {'gate'}),
    ],
    cityNames: const [CityName(31, 10, 'Persepolis')],
    stages: const [
      Stage('path', [Goal('path', Units(min: 4, area: Area(19, 1, 27, 8)))]),
      Stage('gate', [Goal('gate', Not(HeldPlace(19, 10, side: 'gates')))]),
      Stage('persepolis', [Goal('persepolis', Not(HeldPlace(31, 10, side: 'gates')))]),
    ],
    defeat: const [commanderLost, Not(Units(min: 6))],
    roundLimit: 60,
    stars: const [
      Goal('fighters', LostAtMost(4, units: {UnitType.pikeman, UnitType.soldierTroop, UnitType.rider, UnitType.archer})),
      Goal('fast', ByRound(30)),
    ],
    locks: antiquity,
    hints: const [Hint('path', InStage('path'))],
  ),
);
