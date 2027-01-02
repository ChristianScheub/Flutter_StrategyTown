import 'package:game_core/game_core.dart';

import '../caesar/life_kit.dart';
import '../mission_kit.dart';
import '../sketch.dart';

/// Tyre, 332 BC: win the sea, then take the city that stands in it, over the mole.
final alexanderTyre = mission(
  id: 'alexander_04',
  title: 'Tyre',
  rows: (Sketch(34, 24)
        ..water(14, 1, 32, 22)
        ..grass(14, 12, 24, 12)
        ..grass(25, 8, 30, 16)
        ..food(3, 10, 3, 13))
      .rows,
  sides: [
    player([
      city(7, 12, level: 3), library(6, 12), farm(3, 11), farm(3, 12), farm(3, 13), harbour(13, 8), barracks(8, 14),
      unit(UnitType.commander, 8, 11), ...block(UnitType.pikeman, 11, 9, 6), ...block(UnitType.soldierTroop, 10, 10, 4),
      ...block(UnitType.catapult, 12, 11, 2), ...block(UnitType.ram, 12, 13, 2),
      ...block(UnitType.galley, 15, 6, 4),
    ], techs: {...macedonTechs, 'sawmilling', 'seafaring', 'siege_engineering', 'siege_crews'},
        stock: stock(wood: 800, stone: 400, iron: 300, food: 2000)),
    // An island that holds out: its galleys row out to whoever comes into their waters, and its men meet whoever comes
    // to the island. Nobody runs down the mole.
    directed('tyre', 'Tyre', [
      city(28, 12, level: 2), wall(26, 10), wall(26, 11), wall(26, 13), wall(26, 14),
      ...block(UnitType.soldierTroop, 27, 9, 3), ...block(UnitType.soldierTroop, 27, 13, 3),
      ...block(UnitType.archer, 29, 10, 2), ...block(UnitType.archer, 29, 13, 2),
      ...block(UnitType.galley, 22, 6, 4, tag: 'navy'),
    ]),
  ],
  wars: warWith(['tyre']),
  objectives: Objectives(
    places: const [
      NamedPlace('tyre', 28, 12),
    ],
    stages: const [
      Stage('sea', [Goal('sea', GroupBeaten('navy'))]),
      Stage('city', [Goal('city', Not(HeldPlace(28, 12, side: 'tyre')))]),
    ],
    orders: [
      // The station of the galleys, then the town: the wall with its gap and what lies behind it.
      garrison('tyre', const Area(22, 6, 23, 9), groups: {'navy'}, leash: 2),
      garrison('tyre', const Area(27, 9, 30, 15)),
    ],
    defeat: const [Not(HeldPlace(7, 12)), commanderLost],
    roundLimit: 80,
    stars: const [Goal('ships', LostAtMost(0, units: {UnitType.galley})), Goal('fast', ByRound(45))],
    locks: antiquity,
    hints: const [Hint('fleet', InStage('sea')), Hint('engines', InStage('city'))],
  ),
);
