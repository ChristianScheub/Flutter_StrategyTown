import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'prussian_kit.dart';

/// Kolin, 1757: a battery falls and it looks won; then the way home is the fight.
final frederickKolin = mission(
  age: 3,
  id: 'frederick_07',
  title: 'Kolin',
  rows: (Sketch(36, 24)
        ..mountain(20, 1, 34, 3)
        ..mountain(20, 20, 34, 22)
        ..water(6, 1, 6, 22)
        ..grass(6, 11, 6, 13))
      .rows,
  sides: [
    player([
      library(3, 10), house(3, 14),
      unit(UnitType.commander, 9, 12, 'army'),
      ...block(UnitType.musketeer, 12, 6, 18, width: 2, tag: 'army'), ...block(UnitType.dragoon, 10, 7, 6, tag: 'army'),
      ...block(UnitType.rider, 10, 15, 3, tag: 'army'), ...block(UnitType.cannon, 11, 16, 3, tag: 'army'),
    ], techs: powderTechs, stock: stock(wood: 100, stone: 50, iron: 50, food: 5200)),
    scripted('heights', 'Height guard', SeatRole.guard, [
      ...block(UnitType.cannon, 22, 10, 3, tag: 'battery'), ...block(UnitType.musketeer, 21, 9, 6, tag: 'battery'),
      ...block(UnitType.musketeer, 27, 5, 16, width: 2, tag: 'ridge'), ...block(UnitType.musketeer, 27, 13, 10, width: 2, tag: 'ridge'), ...block(UnitType.cannon, 30, 11, 2, tag: 'ridge'),
    ], const {}, hostFood),
    scripted('cavalry', 'Austrian horse', SeatRole.guard, [
      ...block(UnitType.dragoon, 30, 17, 5, width: 5, tag: 'horse'), ...block(UnitType.dragoon, 30, 5, 1, tag: 'horse'),
      ...block(UnitType.dragoon, 31, 4, 4, width: 4, tag: 'horse'),
    ], const {}, hostFood),
  ],
  wars: warWith(['heights', 'cavalry']),
  alliances: const [Alliance(['heights', 'cavalry'])],
  objectives: Objectives(
    places: const [
      NamedPlace('first_battery', 22, 10, stages: {'try'}),
      NamedPlace('home_bank', 3, 12, stages: {'home'}),
      NamedPlace('ford', 6, 12, stages: {'home'}),
    ],
    stages: const [
      Stage('try', [Goal('try', GroupBeaten('battery'))]),
      // The cavalry has its ride before anybody counts as home.
      Stage('home', [Goal('home', AllOf([StageAge(4), GroupIn({'army'}, Area(1, 1, 5, 22), min: 12)]))]),
    ],
    triggers: const [
      Trigger('batteryStruck', GroupStruck({'battery'}), []),
      Trigger('ridgeStruck', GroupStruck({'ridge'}), []),
      Trigger('horseStruck', GroupStruck({'horse'}), []),
    ],
    orders: [
      const Order('cavalry', Assault(), when: InStage('home')),
      ...sally('cavalry', 'horse', 'horseStruck', post: const Area(30, 4, 34, 18)),
      ...sally('heights', 'battery', 'batteryStruck', post: const Area(21, 9, 22, 14)),
      ...sally('heights', 'ridge', 'ridgeStruck', post: const Area(27, 5, 30, 17)),
    ],
    defeat: const [Not(Units(min: 12))],
    roundLimit: 45,
    stars: const [Goal('army', Units(min: 20)), Goal('toll', GroupBroken({'battery', 'ridge', 'horse'}, fewerThan: 37))],
    locks: powderAge,
    hints: const [Hint('home', InStage('home'))],
  ),
);
