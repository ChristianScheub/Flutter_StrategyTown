import 'package:game_core/game_core.dart';

import '../caesar/life_kit.dart';
import '../mission_kit.dart';
import '../sketch.dart';

/// Chaeronea, 338 BC: break the Greek wing, then the Sacred Band at the stone fort.
final alexanderChaeronea = mission(
  id: 'alexander_01',
  title: 'Chaeronea',
  rows: (Sketch(34, 22)
        ..mountain(8, 1, 28, 3)
        ..mountain(8, 19, 28, 20)
        ..food(2, 8, 3, 11))
      .rows,
  sides: [
    player([
      city(5, 10, level: 3), library(4, 10), farm(2, 9), farm(2, 10), farm(3, 9),
      unit(UnitType.commander, 7, 8), ...block(UnitType.pikeman, 11, 5, 6), unit(UnitType.pikeman, 11, 4), unit(UnitType.pikeman, 11, 11), ...block(UnitType.soldierTroop, 10, 5, 4),
      ...block(UnitType.rider, 9, 5, 4), ...block(UnitType.rider, 8, 5, 2),
    ], techs: macedonTechs, stock: stock(wood: 400, stone: 200, iron: 200, food: 2400)),
    // His father's wing fights from the first round.
    directed('father', "Philip's wing", block(UnitType.pikeman, 11, 12, 6), quietRounds: 0, otherwise: const Assault()),
    // Their line waits until it is hit or comes out; the Sacred Band does not go far from its fort.
    directed('greeks', 'Athens and Thebes', [
      fortress(27, 5),
      ...block(UnitType.soldierTroop, 22, 11, 5, tag: 'greeks'), ...block(UnitType.soldierTroop, 23, 11, 5, tag: 'greeks'),
      ...block(UnitType.archer, 24, 12, 3, tag: 'greeks'),
      ...block(UnitType.mercenary, 26, 4, 2, tag: 'band'), ...block(UnitType.mercenary, 26, 7, 2, tag: 'band'),
    ]),
  ],
  wars: const [War([you, 'greeks']), War(['father', 'greeks'])],
  alliances: const [Alliance([you, 'father'])],
  objectives: Objectives(
    places: const [
      NamedPlace('stone_fort', 27, 5, stages: {'band'}),
    ],
    stages: const [
      Stage('wing', [Goal('wing', GroupBroken({'greeks'}, fewerThan: 6))]),
      Stage('band', [Goal('band', GroupBeaten('band'))]),
    ],
    orders: [
      const Order('greeks', Advance(Area(9, 9, 13, 17)), groups: {'greeks'}, when: RoundReached(4)),
      const Order('greeks', Hold(Area(22, 11, 24, 15)), groups: {'greeks'}, id: 'greeksStand', until: GroupStruck({'greeks'})),
      // The fort is theirs to hold to the last man. It has no shooters: the player starts with none either.
      garrison('greeks', const Area(26, 4, 28, 8), groups: {'band'}, leash: 2),
    ],
    defeat: const [commanderLost, Not(Units(min: 6))],
    roundLimit: 50,
    stars: const [
      Goal('fighters', LostAtMost(4, units: {UnitType.pikeman, UnitType.soldierTroop, UnitType.rider})),
      Goal('fast', ByRound(30)),
    ],
    locks: antiquity,
    hints: const [Hint('arms', InStage('wing'))],
  ),
);
