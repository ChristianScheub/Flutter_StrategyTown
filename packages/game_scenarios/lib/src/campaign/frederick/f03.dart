import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'prussian_kit.dart';

/// Hohenfriedberg, 1745: beat the Saxons before the Austrians are ready.
final frederickHohenfriedberg = mission(
  age: 3,
  id: 'frederick_03',
  title: 'To Hohenfriedberg',
  rows: (Sketch(32, 24)
        ..water(14, 13, 30, 13)
        ..grass(18, 13)
        ..grass(26, 13)
        ..forest(1, 1, 6, 3))
      .rows,
  sides: [
    player([
      library(3, 10), house(3, 12),
      unit(UnitType.commander, 6, 10),
      ...block(UnitType.musketeer, 8, 5, 10), ...block(UnitType.dragoon, 7, 16, 5), ...block(UnitType.rider, 6, 17, 3),
      ...block(UnitType.cannon, 6, 7, 2),
    ], techs: powderTechs, stock: stock(wood: 100, stone: 50, iron: 50, food: 3200)),
    scripted('saxons', 'Saxons', SeatRole.guard, [
      house(24, 4), house(25, 4),
      ...block(UnitType.musketeer, 17, 3, 9, tag: 'saxons'), ...block(UnitType.dragoon, 19, 5, 2, tag: 'saxons'),
      unit(UnitType.cannon, 19, 8, 'saxons'),
    ], const {}, hostFood),
    scripted('austria', 'Austrians', SeatRole.guard, [
      ...block(UnitType.musketeer, 20, 17, 9, width: 6, tag: 'austrians'), ...block(UnitType.dragoon, 20, 19, 4, width: 6, tag: 'austrians'),
      ...block(UnitType.cannon, 22, 20, 2, width: 2, tag: 'austrians'),
    ], const {}, hostFood),
  ],
  wars: warWith(['saxons', 'austria']),
  alliances: const [Alliance(['saxons', 'austria'])],
  objectives: Objectives(
    places: const [
      NamedPlace('saxon_camp', 24, 4, stages: {'saxons'}),
    ],
    stages: const [
      Stage('saxons', [Goal('saxons', GroupBroken({'saxons'}, fewerThan: 3))]),
      Stage('austrians', [Goal('austrians', GroupBroken({'austrians'}, fewerThan: 5))]),
    ],
    triggers: const [
      Trigger('saxonsStruck', GroupBroken({'saxons'}, fewerThan: 9), []),
      Trigger('austriansStruck', GroupStruck({'austrians'}), []),
      Trigger('dawn', AllOf([GroupBroken({'saxons'}, fewerThan: 3), ByRound(13)]), []),
      Trigger('awake', AnyOf([InStage('austrians'), RoundReached(16)]), []),
    ],
    orders: [
      const Order('austria', Assault(), when: Fired('awake')),
      ...sally('austria', 'austrians', 'austriansStruck', post: const Area(20, 17, 25, 21)),
      ...sally('saxons', 'saxons', 'saxonsStruck', post: const Area(17, 3, 20, 12)),
    ],
    defeat: const [AllOf([RoundReached(16), InStage('saxons')]), Not(Units(min: 8))],
    roundLimit: 40,
    stars: const [Goal('dawn', Fired('dawn')), Goal('few', LostAtMost(11, units: {UnitType.musketeer, UnitType.dragoon, UnitType.rider, UnitType.cannon}))],
    locks: powderAge,
    hints: const [Hint('saxons', InStage('saxons'))],
  ),
);
