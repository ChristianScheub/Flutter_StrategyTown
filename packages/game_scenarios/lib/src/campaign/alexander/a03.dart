import 'package:game_core/game_core.dart';

import '../caesar/life_kit.dart';
import '../mission_kit.dart';
import '../sketch.dart';

/// Issus, 333 BC: through the narrows between sea and mountains to the royal tent.
final alexanderIssus = mission(
  id: 'alexander_03',
  title: 'Issus',
  rows: (Sketch(36, 20)
        ..water(1, 1, 34, 4)
        ..mountain(1, 16, 34, 18)
        ..water(17, 5, 18, 7)
        ..water(17, 10, 18, 12)
        ..water(17, 15, 18, 15))
      .rows,
  sides: [
    player([
      library(2, 10),
      unit(UnitType.commander, 8, 10), ...block(UnitType.pikeman, 12, 5, 9), ...block(UnitType.pikeman, 13, 5, 9),
      ...block(UnitType.soldierTroop, 11, 7, 6), ...block(UnitType.rider, 10, 6, 8), ...block(UnitType.archer, 9, 8, 4), ...block(UnitType.archer, 6, 7, 3),
    ], techs: macedonTechs, stock: stock(wood: 200, stone: 100, iron: 100, food: 5000)),
    // The line waits and pushes forward until it is hit; then it fights as it sees fit. The guard keeps round the tent
    // and comes out two tiles, so that an archer cannot shoot it for free. It has no bows: the fortress behind it does.
    directed('darius', 'Darius', [
      ...block(UnitType.soldierTroop, 22, 5, 11, tag: 'line'), ...block(UnitType.soldierTroop, 23, 5, 11, tag: 'line'),
      ...block(UnitType.archer, 24, 5, 10, tag: 'line'), ...block(UnitType.rider, 25, 5, 10, tag: 'line'),
      fortress(31, 9), ...block(UnitType.mercenary, 30, 7, 3, tag: 'guard'), ...block(UnitType.mercenary, 32, 9, 3, tag: 'guard'),
    ]),
  ],
  wars: warWith(['darius']),
  objectives: Objectives(
    places: const [
      NamedPlace('narrows', 18, 9, stages: {'narrows'}),
      NamedPlace('royal_tent', 31, 9, stages: {'tent'}),
    ],
    stages: const [
      Stage('narrows', [Goal('narrows', GroupBroken({'line'}, fewerThan: 20))]),
      Stage('tent', [Goal('tent', Not(HeldPlace(31, 9, side: 'darius')))]),
    ],
    orders: [
      Order('darius', Advance(Area(19, 5, 21, 14)), groups: {'line'}, when: RoundReached(3), id: 'lineComes', until: GroupStruck({'line'})),
      Order('darius', Hold(Area(22, 5, 25, 15)), groups: {'line'}, id: 'lineStands', until: GroupStruck({'line'})),
      garrison('darius', Area(30, 7, 32, 11), groups: {'guard'}, leash: 2),
    ],
    defeat: const [commanderLost, Not(Units(min: 10))],
    roundLimit: 60,
    stars: const [Goal('pikes', LostAtMost(5, units: {UnitType.pikeman})), Goal('fast', ByRound(25))],
    locks: antiquity,
    hints: const [Hint('narrow', InStage('narrows'))],
  ),
);
