import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'life_kit.dart';

/// Thapsus, 46 BC: hold the two forts, stand against the elephants, take Scipio's camp before Juba comes.
final caesarThapsus = mission(
  id: 'caesar_09',
  title: 'Thapsus',
  rows: (Sketch(40, 24)
        ..water(1, 1, 38, 4)
        ..water(10, 9, 18, 15)
        ..food(2, 10, 3, 12))
      .rows,
  sides: [
    player([
      library(3, 8), fortress(12, 7), fortress(12, 17),
      unit(UnitType.commander, 8, 12),
      ...block(UnitType.legionary, 19, 5, 4), ...block(UnitType.legionary, 19, 16, 4),
      ...block(UnitType.legionary, 8, 6, 5), ...block(UnitType.legionary, 8, 14, 5),
      ...block(UnitType.archer, 9, 2+3, 4, width: 1), ...block(UnitType.archer, 9, 18, 4), ...block(UnitType.archer, 6, 9, 8),
      ...block(UnitType.rider, 7, 10, 4),
    ], techs: {...romanTechs, 'composite_bows'}, stock: stock(wood: 200, stone: 100, iron: 200, food: 5600)),
    // The elephants come out; Scipio's foot holds before the camp until it is hit.
    directed('scipio', 'Scipio', [
      fortress(33, 12), wall(31, 10), wall(31, 11), wall(31, 13), wall(31, 14),
      ...block(UnitType.warElephant, 25, 9, 8, tag: 'elephants'),
      ...block(UnitType.soldierTroop, 28, 6, 12, tag: 'foot'), ...block(UnitType.soldierTroop, 29, 6, 12, tag: 'foot'),
      ...block(UnitType.archer, 30, 8, 6, tag: 'foot'),
    ]),
    // Juba attacks as soon as he is there.
    directed('juba', 'King Juba', [], quietRounds: 0, otherwise: const Assault()),
  ],
  wars: warWith(['scipio', 'juba']),
  alliances: const [Alliance(['scipio', 'juba'])],
  objectives: Objectives(
    places: const [
      NamedPlace('scipio_camp', 33, 12, stages: {'camp'}),
      NamedPlace('fort_north', 12, 7, stages: {'elephants'}),
      NamedPlace('fort_south', 12, 17, stages: {'elephants'}),
    ],
    stages: const [
      Stage('elephants', [Goal('elephants', GroupBeaten('elephants'))]),
      Stage('camp', [Goal('camp', Not(HeldPlace(33, 12, side: 'scipio')))]),
    ],
    triggers: const [
      Trigger('juba', AllOf([RoundReached(18), HeldPlace(33, 12, side: 'scipio')]), [
        Spawn('juba', [(UnitType.rider, 37, 6), (UnitType.rider, 37, 7), (UnitType.rider, 37, 8), (UnitType.rider, 37, 9), (UnitType.rider, 37, 10),
          (UnitType.rider, 38, 6), (UnitType.rider, 38, 7), (UnitType.rider, 38, 8), (UnitType.rider, 38, 9), (UnitType.rider, 38, 10)], tag: 'juba'),
      ], warning: 2),
    ],
    orders: const [
      Order('scipio', Assault(), groups: {'elephants'}, when: RoundReached(3)),
      Order('scipio', Hold(Area(28, 6, 30, 17)), groups: {'foot'}, id: 'footWaits', until: GroupStruck({'foot'})),
    ],
    defeat: const [AnyOf([Not(HeldPlace(12, 7)), Not(HeldPlace(12, 17))]), commanderLost, Not(Units(min: 10))],
    roundLimit: 60,
    stars: const [Goal('legions', LostAtMost(4, units: {UnitType.legionary})), Goal('fast', ByRound(19))],
    locks: antiquity,
    hints: const [Hint('bows', InStage('elephants'))],
  ),
);
