import 'package:game_core/game_core.dart';

import '../caesar/life_kit.dart';
import '../mission_kit.dart';
import '../sketch.dart';

/// The raids of Spitamenes, 329 BC: hold three villages, then catch him at his camp.
final alexanderSpitamenes = mission(
  id: 'alexander_08',
  title: 'The Raids of Spitamenes',
  rows: (Sketch(36, 26)
        ..mountain(28, 1, 28, 9)
        ..mountain(28, 15, 28, 24)
        ..water(18, 1, 18, 5)
        ..water(18, 9, 18, 16)
        ..water(18, 20, 18, 24)
        ..food(2, 11, 3, 14))
      .rows,
  sides: [
    player([
      city(5, 12, level: 3), library(4, 12), farm(2, 11), farm(2, 12), farm(2, 13), barracks(6, 14),
      tower(14, 4), tower(14, 12), tower(14, 21),
      unit(UnitType.commander, 7, 12), ...block(UnitType.pikeman, 9, 9, 6), ...block(UnitType.rider, 10, 8, 8),
      ...block(UnitType.archer, 8, 11, 4),
    ], techs: macedonTechs, stock: stock(wood: 500, stone: 300, iron: 200, food: 3600)),
    // The three bands stand beyond the river from the start and ride one after the other.
    scripted('raiders', 'Raiders', SeatRole.guard, [
      for (final (y, tag) in const [(3, 'raid1'), (21, 'raid2'), (11, 'raid3')])
        for (var x = 24; x <= 26; x++) ...[unit(UnitType.rider, x, y, tag), unit(UnitType.rider, x, y + 1, tag)],
    ]),
    scripted('spitamenes', 'Spitamenes', SeatRole.guard, [...block(UnitType.rider, 32, 9, 6, tag: 'spit'), house(33, 12)]),
  ],
  wars: warWith(['raiders', 'spitamenes']),
  alliances: const [Alliance(['raiders', 'spitamenes'])],
  objectives: Objectives(
    stages: [
      Stage('hold', const [
        Goal('villages', Lasting('villages', 8, AllOf([HeldPlace(14, 4), HeldPlace(14, 12), HeldPlace(14, 21)]))),
      ]),
      const Stage('catch', [Goal('catch', GroupBeaten('spit'))]),
    ],
    orders: const [
      Order('raiders', Assault(), groups: {'raid1'}, when: RoundReached(1)),
      Order('raiders', Assault(), groups: {'raid2'}, when: RoundReached(3)),
      Order('raiders', Assault(), groups: {'raid3'}, when: RoundReached(5)),
    ],
    defeat: const [Not(HeldPlace(5, 12)), commanderLost, Not(Units(min: 6))],
    roundLimit: 60,
    stars: const [Goal('towers', LostAtMost(0, buildings: {BuildingType.defensiveTower})), Goal('fast', ByRound(35))],
    locks: antiquity,
    hints: const [Hint('smoke', InStage('hold'))],
  ),
);
