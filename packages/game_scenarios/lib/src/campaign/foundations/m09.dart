import 'package:game_core/game_core.dart';

import '../mission_kit.dart';

/// 9. The Broken Realm: too large an army, a drought, raiders at the border.
final brokenRealm = mission(
  id: 'foundations_09',
  title: 'The Broken Realm',
  rows: const [
    '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
    '~~.......~~..ss.......II^^..~~',
    '~..ffff..~~..ss.......II^^...~',
    '~..ffff..~~~..............^^.~',
    '~..ff.....~~..............^^.~',
    '~.........~~.....~~.......^..~',
    '~................~~.......^..~',
    '~...............~~...........~',
    '~........~~.....~~...........~',
    '~........~~.....~~...........~',
    '~~.......~~~.................~',
    '~~........~~.................~',
    '~.........~~.....~~..........~',
    '~...........................~~',
    '~.........www....~~.........~~',
    '~~........www.....~~.......~~~',
    '~~~.......~~......~~.....~~~~~',
    '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
  ],
  sides: [
    player([
      city(6, 7, level: 2), farm(4, 7), city(14, 10, level: 2), farm(12, 10), city(21, 8, level: 2), farm(19, 8),
      unit(UnitType.farmer, 7, 9), unit(UnitType.farmer, 15, 12), unit(UnitType.farmer, 20, 10),
      unit(UnitType.soldierTroop, 22, 7), unit(UnitType.soldierTroop, 22, 8), unit(UnitType.soldierTroop, 22, 9),
      unit(UnitType.soldierTroop, 23, 7), unit(UnitType.soldierTroop, 23, 8), unit(UnitType.archer, 23, 9),
      unit(UnitType.archer, 15, 9), unit(UnitType.soldierTroop, 7, 6),
    ], stock: stock(wood: 500, stone: 250, iron: 100, food: 160)),
    // Raiders come to attack: they storm from the moment they appear.
    directed('raiders', 'Raiders', const [], quietRounds: 0, otherwise: const Assault()),
  ],
  wars: warWith(['raiders']),
  objectives: const Objectives(
    stages: [
      Stage('drought', [Goal('drought', RoundReached(21))], triggers: [
        Trigger('raid', RoundReached(8), [Spawn('raiders', [(UnitType.soldierTroop, 28, 8), (UnitType.soldierTroop, 28, 9), (UnitType.soldierTroop, 1, 12)], tag: 'raid')], warning: 2),
        Trigger('dry', RoundReached(17), [StartEvent(EventKind.drought)]),
      ]),
      // One last raid, given notice; the mission is won as soon as it is beaten, without waiting for a round.
      Stage('border', [Goal('last', GroupBeaten('last')), Goal('clear', LandClear())], triggers: [
        Trigger('last', StageAge(0), [
          Spawn('raiders', [
            (UnitType.soldierTroop, 28, 8), (UnitType.soldierTroop, 28, 9), (UnitType.soldierTroop, 28, 10), (UnitType.soldierTroop, 28, 11),
          ], tag: 'last')
        ], warning: 2),
      ]),
    ],
    defeat: [
      Not(Buildings(BuildingType.cityCenter, min: 3)),
      AllOf([RoundReached(11), Not(FoodAtLeast(1))]),
    ],
    roundLimit: 80,
    stars: [Goal('fed', Not(Happened(Counter.unitStarved))), Goal('fast', ByRound(35))],
    hints: [Hint('autopilot', Not(RoundReached(4))), Hint('food', Not(FoodBalanced()))],
  ),
);
