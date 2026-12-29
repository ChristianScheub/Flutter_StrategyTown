import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'prussian_kit.dart';

/// Lobositz, 1756: stop the relief before it reaches the Saxon camp, and throw the sortie back.
final frederickLobositz = mission(
  age: 3,
  id: 'frederick_05',
  title: 'Lobositz',
  rows: (Sketch(38, 22)
        ..water(22, 1, 22, 20)
        ..grass(22, 8, 22, 10)
        ..grass(22, 16)
        ..food(9, 17, 11, 18))
      .rows,
  sides: [
    player([
      city(10, 13, level: 2), library(9, 13), barracks(10, 15), farm(9, 17), farm(10, 17), farm(11, 17),
      unit(UnitType.commander, 14, 11),
      ...block(UnitType.musketeer, 17, 5, 12), ...block(UnitType.dragoon, 15, 6, 4), ...block(UnitType.rider, 15, 12, 4),
      ...block(UnitType.cannon, 19, 8, 3),
    ], techs: powderTechs, stock: stock(wood: 300, stone: 100, iron: 100, food: 5000)),
    scripted('saxons', 'Saxons', SeatRole.guard, [
      fortress(3, 8), ...block(UnitType.musketeer, 4, 4, 10, tag: 'saxons'), unit(UnitType.cannon, 5, 8, 'saxons'),
    ], const {}, hostFood),
    scripted('relief', 'Relief column', SeatRole.guard, [
      ...block(UnitType.musketeer, 31, 6, 12, width: 2, tag: 'column'), ...block(UnitType.dragoon, 33, 7, 4, width: 1, tag: 'column'),
      ...block(UnitType.cannon, 34, 9, 2, tag: 'column'),
    ], const {}, hostFood),
  ],
  wars: warWith(['saxons', 'relief']),
  alliances: const [Alliance(['saxons', 'relief'])],
  objectives: Objectives(
    places: const [
      NamedPlace('saxon_camp', 3, 8, stages: {'camp'}),
    ],
    stages: const [
      Stage('relief', [Goal('relief', GroupBroken({'column'}, fewerThan: 6))]),
      Stage('camp', [Goal('camp', GroupBroken({'saxons'}, fewerThan: 4))]),
    ],
    triggers: const [
      Trigger('saxonsStruck', GroupStruck({'saxons'}), []),
      Trigger('crossed', GroupIn({'column'}, Area(1, 1, 21, 20)), []),
      Trigger('engaged', AnyOf([GroupBroken({'column'}, fewerThan: 16), RoundReached(14)]), []),
    ],
    orders: [
      const Order('saxons', Assault(), when: Fired('engaged')),
      ...sally('saxons', 'saxons', 'saxonsStruck', post: const Area(3, 4, 6, 14)),
      const Order('relief', Advance(Area(3, 7, 7, 11))),
    ],
    defeat: const [GroupIn({'column'}, Area(1, 4, 7, 13), min: 4), Not(Units(min: 6))],
    roundLimit: 45,
    stars: const [
      Goal('river', Not(Fired('crossed'))),
      Goal('few', LostAtMost(6, units: {UnitType.musketeer, UnitType.dragoon, UnitType.rider, UnitType.cannon})),
    ],
    locks: powderAge,
    hints: const [Hint('column', InStage('relief'))],
  ),
);
