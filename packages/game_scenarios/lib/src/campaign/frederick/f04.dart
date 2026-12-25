import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'prussian_kit.dart';

/// Soor, 1745: storm the battery on the height, then keep the camp from the hussars.
final frederickSoor = mission(
  id: 'frederick_04',
  title: 'Surprised at Soor',
  rows: (Sketch(32, 22)
        ..mountain(17, 3, 27, 10)
        ..grass(19, 5, 25, 8)
        ..grass(17, 7, 18, 7)
        ..grass(26, 6, 27, 6)
        ..forest(26, 3, 28, 5))
      .rows,
  sides: [
    player([
      library(3, 14), house(3, 16), house(4, 17),
      unit(UnitType.commander, 6, 14),
      ...block(UnitType.musketeer, 8, 9, 11), ...block(UnitType.dragoon, 9, 4, 6), ...block(UnitType.cannon, 7, 11, 3),
    ], techs: powderTechs, stock: stock(wood: 100, stone: 50, iron: 50, food: 3400)),
    scripted('battery', 'Austrian battery', SeatRole.guard, [
      ...block(UnitType.cannon, 20, 5, 3, width: 1, tag: 'battery'), ...block(UnitType.musketeer, 19, 5, 3, tag: 'battery'),
      unit(UnitType.musketeer, 18, 7, 'battery'),
    ], const {}, hostFood),
    scripted('austria', 'Austrians', SeatRole.guard, [
      ...block(UnitType.musketeer, 24, 12, 8, width: 2, tag: 'field'), ...block(UnitType.dragoon, 27, 12, 4, width: 2, tag: 'field'),
    ], const {}, hostFood),
    scripted('hussars', 'Austrian hussars', SeatRole.assault, const [], const {}, hostFood),
  ],
  wars: warWith(['battery', 'austria', 'hussars']),
  alliances: const [Alliance(['battery', 'austria', 'hussars'])],
  objectives: Objectives(
    stages: const [
      Stage('guns', [Goal('guns', GroupBeaten('battery'))]),
      Stage('field', [Goal('field', GroupBroken({'field'}, fewerThan: 4))], triggers: [
        Trigger('hussars', StageAge(0), [
          Spawn('hussars', [
            (UnitType.rider, 1, 18), (UnitType.rider, 2, 18), (UnitType.rider, 1, 19), (UnitType.rider, 2, 19),
            (UnitType.rider, 3, 19), (UnitType.rider, 1, 20), (UnitType.rider, 2, 20), (UnitType.rider, 3, 20),
          ], tag: 'hussars'),
        ]),
      ]),
    ],
    orders: const [
      Order('austria', Assault(), when: RoundReached(7)),
    ],
    defeat: const [Not(Units(min: 6))],
    roundLimit: 45,
    stars: const [
      Goal('camp', LostAtMost(0, buildings: {BuildingType.library, BuildingType.housing})),
      Goal('few', LostAtMost(6, units: {UnitType.musketeer, UnitType.dragoon, UnitType.cannon})),
    ],
    locks: powderAge,
    hints: const [Hint('guns', InStage('guns'))],
  ),
);
