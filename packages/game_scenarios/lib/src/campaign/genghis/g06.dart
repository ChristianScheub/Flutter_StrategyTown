import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'steppe_kit.dart';

/// Western Xia, 1209: the first walls. When one falls, the relief comes, behind your own camp.
final genghisXia = mission(
  age: 2,
  id: 'genghis_06',
  title: 'Walls of Xia',
  rows: (Sketch(38, 22)
        ..mountain(20, 1, 36, 5)
        ..water(20, 15, 36, 20)
        ..forest(3, 2, 8, 5)
        ..iron(10, 1, 12, 2)
        ..stone(13, 2, 14, 3)
        ..food(3, 15, 5, 17))
      .rows,
  sides: [
    player([
      city(6, 10, level: 3), library(5, 10), barracks(5, 8), farm(3, 15), farm(4, 15), farm(5, 15), farm(3, 16), farm(4, 16),
      unit(UnitType.commander, 8, 10),
      ...block(UnitType.rider, 10, 6, 5), ...block(UnitType.archer, 9, 8, 6), ...block(UnitType.knight, 10, 12, 2),
      ...block(UnitType.catapult, 6, 13, 2, width: 2),
    ], techs: siegeTechs, stock: stock(wood: 900, stone: 300, iron: 300, food: 3000)),
    directed('xia', 'Western Xia', [
      for (var y = 6; y <= 14; y++) wall(27, y),
      for (var y = 6; y <= 14; y++) wall(30, y),
      fortress(33, 10),
      ...block(UnitType.soldierTroop, 31, 7, 6, tag: 'garrison'), ...block(UnitType.archer, 29, 7, 5, tag: 'garrison'),
    ]),
    directed('relief', 'Relief army', const [], quietRounds: 0, otherwise: const Assault()),
  ],
  wars: warWith(['xia', 'relief']),
  alliances: const [Alliance(['xia', 'relief'])],
  objectives: Objectives(
    orders: [
      // Both walls and the keep: the wall is what keeps them in, so no leash.
      garrison('xia', const Area(27, 6, 33, 14), groups: {'garrison'}, leash: 0),
    ],
    places: const [
      NamedPlace('xia_fort', 33, 10, stages: {'fort'}),
    ],
    stages: const [
      Stage('fort', [Goal('fort', Not(HeldPlace(33, 10, side: 'xia')))]),
    ],
    triggers: const [
      Trigger('breach', AnyOf([
        Not(HeldPlace(27, 6, side: 'xia')), Not(HeldPlace(27, 7, side: 'xia')), Not(HeldPlace(27, 8, side: 'xia')),
        Not(HeldPlace(27, 9, side: 'xia')), Not(HeldPlace(27, 10, side: 'xia')), Not(HeldPlace(27, 11, side: 'xia')),
        Not(HeldPlace(27, 12, side: 'xia')), Not(HeldPlace(27, 13, side: 'xia')), Not(HeldPlace(27, 14, side: 'xia')),
      ]), [
        Spawn('relief', [
          (UnitType.knight, 1, 19), (UnitType.knight, 2, 19), (UnitType.knight, 3, 19),
          (UnitType.soldierTroop, 1, 20), (UnitType.soldierTroop, 2, 20), (UnitType.soldierTroop, 3, 20), (UnitType.soldierTroop, 4, 20), (UnitType.soldierTroop, 5, 20),
          (UnitType.archer, 4, 19), (UnitType.archer, 5, 19), (UnitType.archer, 6, 20),
        ], tag: 'relief'),
      ], warning: 2),
    ],
    defeat: const [Not(HeldPlace(6, 10))],
    roundLimit: 60,
    stars: const [Goal('fast', ByRound(35)), Goal('engines', LostAtMost(1, units: {UnitType.catapult}))],
    locks: steppeAge,
    hints: const [Hint('walls', Not(Fired('breach')))],
  ),
);
