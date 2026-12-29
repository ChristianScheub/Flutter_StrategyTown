import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'life_kit.dart';

/// Bibracte, 58 BC: hold the camp on the hill, throw back the flank attack, take the cart camp.
final caesarBibracte = mission(
  id: 'caesar_02',
  title: 'Bibracte',
  rows: (Sketch(40, 24)
        ..mountain(12, 4, 24, 4)
        ..forest(24, 14, 31, 19)
        ..water(1, 21, 38, 22)
        ..food(3, 8, 5, 10))
      .rows,
  sides: [
    player([
      fortress(16, 10), library(14, 9),
      unit(UnitType.commander, 15, 10),
      ...block(UnitType.legionary, 18, 7, 9, width: 1), ...block(UnitType.legionary, 17, 7, 9, width: 1),
      ...block(UnitType.soldierTroop, 15, 13, 4, width: 2), ...block(UnitType.archer, 16, 8, 2, width: 1),
      unit(UnitType.archer, 15, 8), ...block(UnitType.rider, 14, 12, 6),
    ], techs: romanTechs, stock: stock(wood: 200, stone: 100, iron: 100, food: 4000)),
    // The column and the flank come on by their order; the carts behind their wall are guarded.
    directed('helvetii', 'Helvetii', [
      ...block(UnitType.soldierTroop, 29, 6, 9, width: 2, tag: 'column'), ...block(UnitType.soldierTroop, 31, 6, 9, width: 2, tag: 'column'),
      ...block(UnitType.archer, 33, 7, 4, tag: 'column'),
      house(36, 9), house(36, 11), wall(34, 8), wall(34, 9), wall(34, 10), wall(34, 12), wall(34, 13),
      ...block(UnitType.soldierTroop, 35, 7, 3, tag: 'carts'), ...block(UnitType.soldierTroop, 37, 11, 3, tag: 'carts'),
      ...block(UnitType.archer, 37, 7, 2, tag: 'carts'),
    ]),
  ],
  wars: warWith(['helvetii']),
  objectives: Objectives(
    places: const [
      NamedPlace('hill_camp', 16, 10, stages: {'hold'}),
      NamedPlace('cart_camp', 36, 9, stages: {'camp'}),
    ],
    stages: const [
      Stage('hold', [Goal('column', GroupBroken({'column'}, fewerThan: 6))]),
      Stage('flank', [Goal('flank', GroupBroken({'flank'}, fewerThan: 3))]),
      Stage('camp', [Goal('camp', Not(HeldPlace(36, 9, side: 'helvetii')))]),
    ],
    // The second force is seen while the column still fights: it is meant to be there as the column gives way.
    triggers: const [
      Trigger('flank', GroupBroken({'column'}, fewerThan: 15), [
        Spawn('helvetii', [(UnitType.soldierTroop, 37, 14), (UnitType.soldierTroop, 38, 14), (UnitType.soldierTroop, 39, 14), (UnitType.soldierTroop, 37, 15), (UnitType.soldierTroop, 38, 15), (UnitType.soldierTroop, 39, 15), (UnitType.soldierTroop, 37, 16), (UnitType.soldierTroop, 38, 16), (UnitType.soldierTroop, 39, 16), (UnitType.soldierTroop, 37, 17), (UnitType.rider, 38, 17), (UnitType.rider, 39, 17), (UnitType.rider, 38, 18)], tag: 'flank'),
      ], warning: 2),
    ],
    orders: const [
      Order('helvetii', Advance(Area(15, 9, 19, 12)), groups: {'column', 'flank'}, when: RoundReached(3)),
      Order('helvetii', Stand(), groups: {'carts'}),
    ],
    defeat: const [Not(HeldPlace(16, 10)), commanderLost, Not(Units(min: 8))],
    roundLimit: 60,
    stars: const [Goal('legions', LostAtMost(2, units: {UnitType.legionary})), Goal('fast', ByRound(30))],
    locks: antiquity,
    hints: const [Hint('wood', InStage('hold'))],
  ),
);
