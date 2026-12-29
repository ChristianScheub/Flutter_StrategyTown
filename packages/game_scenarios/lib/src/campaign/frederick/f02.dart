import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'prussian_kit.dart';

/// Chotusitz, 1742: the main army holds the village until the king is back.
final frederickChotusitz = mission(
  age: 3,
  id: 'frederick_02',
  title: 'Chotusitz',
  rows: (Sketch(32, 20)..water(8, 2, 10, 4)..food(3, 13, 5, 14)).rows,
  sides: [
    player([
      city(8, 9, level: 2), library(7, 9), barracks(8, 7), farm(3, 13), farm(4, 13), farm(5, 13), house(9, 11), house(10, 8),
      ...block(UnitType.musketeer, 11, 6, 8), ...block(UnitType.dragoon, 9, 13, 2), ...block(UnitType.cannon, 10, 10, 1),
    ], techs: powderTechs, stock: stock(wood: 300, stone: 100, iron: 100, food: 2300)),
    scripted('austria', 'Austrians', SeatRole.guard, [
      ...block(UnitType.musketeer, 19, 6, 6, tag: 'first'), ...block(UnitType.dragoon, 19, 13, 2, tag: 'first'),
      ...block(UnitType.musketeer, 23, 6, 6, tag: 'line'), ...block(UnitType.dragoon, 23, 13, 2, tag: 'line'),
      ...block(UnitType.cannon, 24, 9, 2, tag: 'line'),
    ], const {}, hostFood),
  ],
  wars: warWith(['austria']),
  objectives: Objectives(
    cityNames: const [CityName(8, 9, 'Chotusitz')],
    stages: const [
      Stage('village', [Goal('village', GroupBroken({'first'}, fewerThan: 3))]),
      Stage('flank', [Goal('flank', GroupBroken({'line'}, fewerThan: 4))]),
    ],
    triggers: const [
      Trigger('vanguard', RoundReached(5), [
        Spawn('you', [
          (UnitType.commander, 29, 17), (UnitType.musketeer, 28, 17), (UnitType.musketeer, 28, 18), (UnitType.musketeer, 29, 18),
          (UnitType.dragoon, 27, 17), (UnitType.dragoon, 27, 18), (UnitType.dragoon, 26, 18),
        ], tag: 'vanguard'),
      ], warning: 2),
      // The line stands two losses; the third sends it forward.
      Trigger('lineStruck', GroupBroken({'line'}, fewerThan: 8), []),
    ],
    orders: [
      const Order('austria', Assault(), groups: {'first'}),
      const Order('austria', Assault(), groups: {'line'}, when: AnyOf([InStage('flank'), RoundReached(10)])),
      ...sally('austria', 'line', 'lineStruck', post: const Area(23, 6, 25, 14)),
    ],
    defeat: const [Not(HeldPlace(8, 9)), Not(Units(min: 6))],
    roundLimit: 35,
    stars: const [Goal('foot', LostAtMost(4, units: {UnitType.musketeer})), Goal('fast', ByRound(28))],
    locks: powderAge,
    hints: const [Hint('hold', InStage('village'))],
  ),
);
