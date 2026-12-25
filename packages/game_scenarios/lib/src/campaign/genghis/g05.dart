import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'steppe_kit.dart';

/// Chakirmaut, 1204: the Naimans. When their khan falls, or half of them, the rest runs.
final genghisFires = mission(
  id: 'genghis_05',
  title: 'The Thousand Fires',
  rows: (Sketch(36, 24)
        ..mountain(25, 1, 34, 2)
        ..mountain(33, 3, 34, 11)
        ..mountain(25, 3, 25, 5)
        ..forest(12, 1, 20, 4)
        ..water(1, 21, 34, 22))
      .rows,
  sides: [
    player([
      library(3, 13),
      unit(UnitType.commander, 4, 12),
      ...block(UnitType.rider, 6, 9, 8, width: 2), ...block(UnitType.archer, 8, 8, 9), ...block(UnitType.knight, 5, 13, 6, width: 2),
    ], techs: steppeTechs, stock: stock(wood: 100, stone: 50, iron: 50, food: 3400)),
    scripted('jebe', 'Jebe', SeatRole.guard, [...block(UnitType.rider, 8, 18, 4, width: 4), ...block(UnitType.archer, 8, 19, 2, width: 2)]),
    scripted('subutai', 'Subutai', SeatRole.guard, [...block(UnitType.rider, 10, 5, 4, width: 4), ...block(UnitType.archer, 10, 6, 2, width: 2)]),
    scripted('naimans', 'Naimans', SeatRole.guard, [
      ...block(UnitType.knight, 22, 9, 6, tag: 'naiman'), ...block(UnitType.soldierTroop, 23, 8, 10, tag: 'naiman'),
      ...block(UnitType.archer, 25, 10, 6, tag: 'naiman'),
    ]),
    scripted('tayang', 'Tayang Khan', SeatRole.guard, [
      house(30, 5), unit(UnitType.commander, 30, 6, 'tayang'), ...block(UnitType.knight, 29, 7, 3, width: 3, tag: 'guard'),
    ]),
    scripted('jamukha', 'Jamukha', SeatRole.guard, [...block(UnitType.rider, 23, 2, 8, width: 2, tag: 'jamukha')]),
  ],
  wars: const [
    War([you, 'naimans']), War([you, 'tayang']), War([you, 'jamukha']),
    War(['jebe', 'naimans']), War(['jebe', 'tayang']), War(['jebe', 'jamukha']),
    War(['subutai', 'naimans']), War(['subutai', 'tayang']), War(['subutai', 'jamukha']),
  ],
  alliances: const [Alliance([you, 'jebe', 'subutai']), Alliance(['naimans', 'tayang', 'jamukha'])],
  objectives: Objectives(
    stages: const [
      Stage('battle', [Goal('tayang', Fired('broken'))]),
    ],
    triggers: const [
      Trigger('charge', Units(area: Area(17, 1, 34, 20)), []),
      Trigger('khanDown', AllOf([GroupBeaten('tayang'), Not(Fired('broken'))]), []),
      Trigger('broken', AnyOf([GroupBeaten('tayang'), GroupBroken({'naiman', 'guard', 'tayang'}, fewerThan: 13)]), [
        Rout({'naiman', 'guard', 'tayang', 'jamukha'}),
      ]),
      Trigger('leaves', GroupBroken({'naiman'}, fewerThan: 17), []),
    ],
    orders: const [
      Order('jebe', Assault(), when: Fired('charge')),
      Order('subutai', Assault(), when: Fired('charge')),
      Order('jamukha', Flee(Area(32, 17, 34, 20)), when: Fired('leaves')),
      Order('tayang', Advance(Area(24, 8, 30, 14)), groups: {'guard'}, when: Fired('leaves')),
      Order('naimans', Advance(Area(10, 9, 16, 15)), when: RoundReached(3)),
    ],
    defeat: const [commanderLost, Not(Units(min: 8))],
    roundLimit: 45,
    stars: const [
      Goal('khan', Fired('khanDown')),
      Goal('few', LostAtMost(8, units: {UnitType.rider, UnitType.archer, UnitType.knight})),
    ],
    locks: antiquity,
    hints: const [Hint('khan', RoundReached(1))],
  ),
);
