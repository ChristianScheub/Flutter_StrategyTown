import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'steppe_kit.dart';

/// Zhongdu, 1215: no grain column may reach the gate.
final genghisGrain = mission(
  age: 2,
  id: 'genghis_08',
  title: 'The Hungry Capital',
  rows: (Sketch(44, 30)
        ..forest(6, 3, 9, 5)
        ..water(30, 22, 33, 24)
        ..food(3, 24, 4, 25))
      .rows,
  sides: [
    player([
      library(3, 14),
      unit(UnitType.commander, 5, 14),
      ...block(UnitType.rider, 8, 10, 10, width: 2), ...block(UnitType.archer, 11, 11, 8), ...block(UnitType.knight, 7, 16, 4, width: 2),
      ...block(UnitType.knight, 13, 6, 4),
    ], techs: steppeTechs, stock: stock(wood: 100, stone: 50, iron: 50, food: 3600)),
    directed('zhongdu', 'Zhongdu', [
      for (var x = 21; x <= 29; x++) wall(x, 10),
      for (var x = 21; x <= 29; x++) wall(x, 18),
      for (var y = 11; y <= 17; y++) wall(29, y),
      for (var y = 11; y <= 17; y++)
        if (y != 14) wall(21, y),
      tower(20, 13), tower(20, 15), house(26, 12), house(26, 16), house(27, 14),
      ...block(UnitType.soldierTroop, 23, 12, 4, tag: 'sally'), ...block(UnitType.soldierTroop, 24, 12, 4, tag: 'walls'),
      ...block(UnitType.archer, 27, 11, 3, tag: 'walls'), ...block(UnitType.archer, 27, 15, 3, tag: 'walls'), ...block(UnitType.archer, 22, 11, 2, tag: 'walls'),
    ], otherwise: const Stand()),
    directed('grain', 'Grain columns', [
      ...block(UnitType.farmer, 36, 1, 3, width: 3, tag: 'grain1'), ...block(UnitType.soldierTroop, 36, 2, 2, width: 2, tag: 'escort1'),
      unit(UnitType.archer, 38, 2, 'escort1'),
    ]),
    directed('jin', 'Jin relief', const [], quietRounds: 0, otherwise: const Assault()),
  ],
  wars: warWith(['zhongdu', 'grain', 'jin']),
  alliances: const [Alliance(['zhongdu', 'grain', 'jin'])],
  objectives: Objectives(
    places: const [
      NamedPlace('city_gate', 20, 14, stages: {'starve'}),
    ],
    stages: const [
      Stage('starve', [
        Goal('first', GroupBeaten('grain1')),
        Goal('second', GroupBeaten('grain2')),
        Goal('third', GroupBeaten('grain3')),
      ]),
    ],
    triggers: const [
      Trigger('second', RoundReached(6), [
        Spawn('grain', [(UnitType.farmer, 34, 28), (UnitType.farmer, 35, 28), (UnitType.farmer, 36, 28)], tag: 'grain2'),
        Spawn('grain', [(UnitType.soldierTroop, 34, 27), (UnitType.soldierTroop, 35, 27), (UnitType.archer, 36, 27)], tag: 'escort2'),
      ], warning: 2),
      Trigger('third', RoundReached(14), [
        Spawn('grain', [(UnitType.farmer, 3, 1), (UnitType.farmer, 4, 1), (UnitType.farmer, 5, 1)], tag: 'grain3'),
        Spawn('grain', [(UnitType.soldierTroop, 3, 2), (UnitType.soldierTroop, 4, 2), (UnitType.archer, 5, 2)], tag: 'escort3'),
      ], warning: 2),
      // The garrison is there and sallies at once; the relief from outside gives notice.
      Trigger('sally', GroupBeaten('grain2'), []),
      Trigger('relief', GroupBeaten('grain2'), [
        Spawn('jin', [
          (UnitType.knight, 1, 25), (UnitType.knight, 2, 25), (UnitType.knight, 3, 25), (UnitType.knight, 1, 26), (UnitType.knight, 2, 26), (UnitType.knight, 3, 26),
          (UnitType.soldierTroop, 1, 27), (UnitType.soldierTroop, 2, 27), (UnitType.soldierTroop, 3, 27), (UnitType.soldierTroop, 4, 27),
          (UnitType.soldierTroop, 1, 28), (UnitType.soldierTroop, 2, 28), (UnitType.soldierTroop, 3, 28), (UnitType.soldierTroop, 4, 28),
        ], tag: 'jin'),
      ], warning: 2),
    ],
    orders: const [
      Order('grain', Advance(Area(18, 14, 20, 14)), groups: {'grain1', 'grain2', 'grain3'}),
      Order('grain', Protect('grain1'), groups: {'escort1'}),
      Order('grain', Protect('grain2'), groups: {'escort2'}),
      Order('grain', Protect('grain3'), groups: {'escort3'}),
      Order('zhongdu', Assault(), groups: {'sally'}, when: Fired('sally')),
    ],
    defeat: const [GroupIn({'grain1', 'grain2', 'grain3'}, Area(18, 14, 20, 14)), Not(Units())],
    roundLimit: 50,
    stars: const [
      Goal('few', LostAtMost(9, units: {UnitType.rider, UnitType.archer, UnitType.knight, UnitType.commander})),
      Goal('fast', ByRound(35)),
    ],
    locks: steppeAge,
    hints: const [Hint('far', Not(RoundReached(8)))],
  ),
);
