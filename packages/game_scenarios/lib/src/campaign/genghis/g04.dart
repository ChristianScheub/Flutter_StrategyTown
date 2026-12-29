import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'steppe_kit.dart';

/// Jer Qabchiqai, 1203: a night strike on Toghrul's tent before the valley wakes.
final genghisNight = mission(
  age: 2,
  id: 'genghis_04',
  title: "The Khan's Tent",
  rows: (Sketch(40, 18)
        ..mountain(1, 1, 38, 2)
        ..grass(3, 1, 36, 2)
        ..forest(3, 1, 36, 2)
        ..mountain(6, 3, 33, 4)
        ..mountain(1, 14, 38, 16))
      .rows,
  sides: [
    player([
      library(2, 10),
      unit(UnitType.commander, 3, 9),
      ...block(UnitType.rider, 4, 7, 4, width: 2), ...block(UnitType.archer, 3, 10, 6, width: 3), ...block(UnitType.knight, 6, 9, 6, width: 2),
      ...block(UnitType.archer, 1, 5, 4),
    ], techs: steppeTechs, stock: stock(wood: 100, stone: 50, iron: 50, food: 1600)),
    directed('camps', 'Kereit camps', [
      house(14, 12), ...block(UnitType.rider, 13, 11, 3, width: 3, tag: 'campA'), unit(UnitType.soldierTroop, 16, 11, 'campA'),
      house(21, 6), ...block(UnitType.rider, 20, 7, 3, width: 3, tag: 'campB'), unit(UnitType.soldierTroop, 23, 7, 'campB'),
      house(27, 12), ...block(UnitType.rider, 26, 11, 2, width: 2, tag: 'campC'), ...block(UnitType.soldierTroop, 28, 11, 2, width: 2, tag: 'campC'),
    ]),
    directed('kereit', "Toghrul's guard", [
      house(36, 8),
      ...block(UnitType.knight, 34, 7, 3, width: 1, tag: 'guard'), ...block(UnitType.soldierTroop, 35, 7, 3, width: 1, tag: 'guard'),
      ...block(UnitType.archer, 37, 7, 3, tag: 'guard'),
    ]),
  ],
  wars: warWith(['camps', 'kereit']),
  alliances: const [Alliance(['camps', 'kereit'])],
  objectives: Objectives(
    places: const [
      NamedPlace('toghrul_camp', 36, 8, stages: {'tent'}),
      NamedPlace('camp_a', 14, 12, stages: {'tent'}),
      NamedPlace('camp_b', 21, 6, stages: {'tent'}),
      NamedPlace('camp_c', 27, 12, stages: {'tent'}),
    ],
    stages: const [
      Stage('tent', [Goal('guard', GroupBeaten('guard'))]),
    ],
    triggers: const [
      Trigger('wakeA', Units(area: Area(9, 8, 19, 13)), []),
      Trigger('wakeB', AnyOf([Units(area: Area(17, 5, 27, 10)), Units(area: Area(11, 9, 18, 13))]), []),
      Trigger('wakeC', AnyOf([Units(area: Area(23, 8, 31, 13)), Units(area: Area(18, 5, 24, 9))]), []),
      Trigger('alarm', Units(area: Area(24, 5, 38, 13)), []),
    ],
    orders: const [
      Order('camps', Assault(), groups: {'campA'}, when: Fired('wakeA')),
      Order('camps', Assault(), groups: {'campB'}, when: Fired('wakeB')),
      Order('camps', Assault(), groups: {'campC'}, when: Fired('wakeC')),
      Order('kereit', Assault(), groups: {'guard'}, when: Fired('alarm')),
    ],
    defeat: const [commanderLost],
    roundLimit: 30,
    stars: const [
      Goal('fast', ByRound(20)),
      Goal('few', LostAtMost(6, units: {UnitType.rider, UnitType.archer, UnitType.knight})),
    ],
    locks: steppeAge,
    hints: const [Hint('camps', Not(Fired('alarm')))],
  ),
);
