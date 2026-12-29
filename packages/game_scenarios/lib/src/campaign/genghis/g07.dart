import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'steppe_kit.dart';

/// Yehuling, 1211: break the middle of the Jin line before their wings close.
final genghisPass = mission(
  age: 2,
  id: 'genghis_07',
  title: 'Badger Pass',
  rows: (Sketch(40, 26)
        ..mountain(1, 1, 38, 5)
        ..grass(14, 2, 34, 2)
        ..grass(14, 3, 14, 5)
        ..grass(34, 3, 34, 5)
        ..mountain(1, 22, 38, 24))
      .rows,
  sides: [
    player([
      library(3, 13),
      unit(UnitType.commander, 5, 13),
      ...block(UnitType.rider, 8, 9, 10, width: 2), ...block(UnitType.archer, 11, 9, 10), ...block(UnitType.knight, 6, 10, 6),
      ...block(UnitType.archer, 1, 6, 4),
    ], techs: steppeTechs, stock: stock(wood: 100, stone: 50, iron: 50, food: 3800)),
    directed('jebe', 'Jebe', [...block(UnitType.rider, 12, 6, 5, width: 5), ...block(UnitType.knight, 12, 7, 2, width: 2)], quietRounds: 0, otherwise: const Assault()),
    directed('jincentre', 'Jin centre', [
      ...block(UnitType.soldierTroop, 24, 9, 10, width: 1, tag: 'centre'), ...block(UnitType.pikeman, 23, 10, 8, tag: 'centre'),
    ], quietRounds: 0, otherwise: const Assault()),
    directed('jinwings', 'Jin wings', [
      ...block(UnitType.archer, 25, 6, 6, width: 3, tag: 'wings'), ...block(UnitType.knight, 25, 8, 4, width: 2, tag: 'wings'),
      ...block(UnitType.archer, 25, 20, 6, width: 3, tag: 'wings'), ...block(UnitType.knight, 25, 18, 4, width: 2, tag: 'wings'),
    ]),
    directed('general', 'Jin general', [
      house(34, 13), unit(UnitType.commander, 33, 13, 'general'), ...block(UnitType.knight, 32, 12, 3, tag: 'guard'),
    ]),
  ],
  wars: const [
    War([you, 'jincentre']), War([you, 'jinwings']), War([you, 'general']),
    War(['jebe', 'jincentre']), War(['jebe', 'jinwings']), War(['jebe', 'general']),
  ],
  alliances: const [Alliance([you, 'jebe']), Alliance(['jincentre', 'jinwings', 'general'])],
  objectives: Objectives(
    stages: const [
      Stage('break', [Goal('general', Fired('broken'))]),
    ],
    triggers: const [
      Trigger('broken', AnyOf([GroupBeaten('general'), GroupBroken({'centre', 'wings', 'guard', 'general'}, fewerThan: 22)]), [
        Rout({'centre', 'wings', 'guard', 'general'}),
      ]),
      Trigger('close', GroupBroken({'centre'}, fewerThan: 11), []),
    ],
    orders: const [
      Order('jinwings', Advance(Area(8, 10, 18, 17)), when: Fired('close')),
    ],
    defeat: const [commanderLost, Not(Units(min: 10))],
    roundLimit: 45,
    stars: const [
      Goal('fast', ByRound(20)),
      Goal('few', LostAtMost(10, units: {UnitType.rider, UnitType.archer, UnitType.knight})),
    ],
    locks: steppeAge,
    hints: const [Hint('pikes', RoundReached(1))],
  ),
);
