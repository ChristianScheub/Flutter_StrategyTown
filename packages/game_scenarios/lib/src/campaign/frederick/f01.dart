import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'prussian_kit.dart';

/// Mollwitz, 1741: the horse runs, the foot stands.
final frederickMollwitz = mission(
  age: 3,
  id: 'frederick_01',
  title: 'Mollwitz',
  rows: (Sketch(30, 18)..forest(1, 1, 8, 2)..food(2, 14, 4, 15)).rows,
  sides: [
    player([
      library(4, 8), house(3, 9),
      unit(UnitType.commander, 9, 9),
      ...block(UnitType.musketeer, 11, 4, 10), ...block(UnitType.cannon, 10, 8, 2),
      ...block(UnitType.rider, 8, 3, 2),
    ], techs: powderTechs, stock: stock(wood: 100, stone: 50, iron: 50, food: 2200)),
    scripted('horse', 'Prussian horse', SeatRole.guard, [...block(UnitType.rider, 11, 14, 6, width: 3, tag: 'horse')], const {}, hostFood),
    scripted('cuirassiers', 'Austrian horse', SeatRole.assault, [...block(UnitType.dragoon, 22, 13, 4, width: 2, tag: 'charge')], const {}, hostFood),
    scripted('foot', 'Austrian foot', SeatRole.guard, [
      ...block(UnitType.musketeer, 23, 5, 7, tag: 'foot'), unit(UnitType.cannon, 25, 8, 'foot'),
    ], const {}, hostFood),
  ],
  wars: const [War([you, 'cuirassiers']), War([you, 'foot']), War(['horse', 'cuirassiers'])],
  alliances: const [Alliance([you, 'horse']), Alliance(['cuirassiers', 'foot'])],
  objectives: Objectives(
    stages: const [
      Stage('charge', [Goal('charge', GroupBeaten('charge'))]),
      Stage('drive', [Goal('drive', GroupBroken({'foot'}, fewerThan: 3))]),
    ],
    triggers: const [
      Trigger('footStruck', GroupBroken({'foot'}, fewerThan: 6), []),
      Trigger('runs', AnyOf([Units(side: 'cuirassiers', area: Area(8, 10, 18, 17)), RoundReached(4)]), []),
    ],
    orders: [
      const Order('horse', Flee(Area(1, 14, 3, 16)), when: Fired('runs')),
      ...sally('foot', 'foot', 'footStruck', post: const Area(12, 5, 14, 12)),
      const Order('foot', Advance(Area(12, 5, 14, 12)), when: RoundReached(3)),
    ],
    defeat: const [Not(Units(types: {UnitType.musketeer}, min: 4))],
    roundLimit: 35,
    stars: const [
      Goal('king', Units(types: {UnitType.commander}, area: Area(8, 4, 14, 13))),
      Goal('few', LostAtMost(6, units: {UnitType.musketeer, UnitType.rider, UnitType.cannon})),
    ],
    locks: powderAge,
    hints: const [Hint('stand', InStage('charge'))],
  ),
);
