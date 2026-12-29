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
    // Every raid rides for the villages as soon as it is there.
    directed('raiders', 'Raiders', [], quietRounds: 0, otherwise: const Assault()),
    // He stays at his camp until he is attacked.
    directed('spitamenes', 'Spitamenes', [...block(UnitType.rider, 32, 9, 6, tag: 'spit'), house(33, 12)]),
  ],
  wars: warWith(['raiders', 'spitamenes']),
  alliances: const [Alliance(['raiders', 'spitamenes'])],
  objectives: Objectives(
    places: const [
      NamedPlace('village_north', 14, 4, stages: {'hold'}),
      NamedPlace('village_middle', 14, 12, stages: {'hold'}),
      NamedPlace('village_south', 14, 21, stages: {'hold'}),
      NamedPlace('spitamenes_camp', 33, 12, stages: {'catch'}),
    ],
    stages: [
      Stage('hold', const [
        Goal('villages', Lasting('villages', 8, AllOf([HeldPlace(14, 4), HeldPlace(14, 12), HeldPlace(14, 21)]),
            // The count starts when the first raid is there.
            paused: Not(Fired('raid1')))),
      ]),
      const Stage('catch', [Goal('catch', GroupBeaten('spit'))]),
    ],
    triggers: const [
      Trigger('raid1', RoundReached(1), [Spawn('raiders', [(UnitType.rider, 20, 1), (UnitType.rider, 20, 2), (UnitType.rider, 21, 1), (UnitType.rider, 21, 2), (UnitType.rider, 22, 1), (UnitType.rider, 22, 2)], tag: 'raid1')], warning: 2),
      Trigger('raid2', RoundReached(3), [Spawn('raiders', [(UnitType.rider, 20, 23), (UnitType.rider, 20, 24), (UnitType.rider, 21, 23), (UnitType.rider, 21, 24), (UnitType.rider, 22, 23), (UnitType.rider, 22, 24)], tag: 'raid2')], warning: 2),
      Trigger('raid3', RoundReached(5), [Spawn('raiders', [(UnitType.rider, 25, 1), (UnitType.rider, 25, 2), (UnitType.rider, 26, 1), (UnitType.rider, 26, 2), (UnitType.rider, 27, 1), (UnitType.rider, 27, 2)], tag: 'raid3')], warning: 2),
    ],
    orders: const [Order('spitamenes', Hold(Area(32, 9, 32, 14)), id: 'campWaits', until: GroupStruck({'spit'}))],
    defeat: const [Not(HeldPlace(5, 12)), commanderLost, Not(Units(min: 6))],
    roundLimit: 60,
    stars: const [Goal('towers', LostAtMost(0, buildings: {BuildingType.defensiveTower})), Goal('fast', ByRound(35))],
    locks: antiquity,
    hints: const [Hint('smoke', InStage('hold'))],
  ),
);
