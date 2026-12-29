import 'package:game_core/game_core.dart';

import '../army_kit.dart';
import '../mission_kit.dart';
import '../powder_kit.dart';
import '../sketch.dart';

/// The Pyramids, 1798: break three charges, then catch their camp before it reaches the Nile.
final napoleonPyramids = mission(
  age: 3,
  id: 'napoleon_03',
  title: 'The Pyramids',
  rows: (Sketch(36, 24)..water(1, 1, 2, 22)..food(5, 20, 7, 21)).rows,
  sides: [
    player([
      library(8, 12), house(8, 14),
      unit(UnitType.commander, 12, 12),
      ...block(UnitType.musketeer, 14, 8, 14, width: 3), ...block(UnitType.musketeer, 14, 14, 14, width: 3),
      ...block(UnitType.cannon, 17, 10, 4, width: 2), ...block(UnitType.dragoon, 11, 9, 8),
      unit(UnitType.musketeer, 23, 12), unit(UnitType.musketeer, 5, 12), unit(UnitType.musketeer, 22, 13), unit(UnitType.dragoon, 4, 12),
    ], techs: powderTechs, stock: stock(wood: 100, stone: 50, iron: 50, food: 6600)),
    // All three bodies of horse are in sight from the start; they charge one after the other.
    directed('charge', 'Mamluk horse', [
      ...block(UnitType.knight, 29, 8, 5, tag: 'charge1'), ...block(UnitType.rider, 30, 8, 5, tag: 'charge1'),
      ...block(UnitType.knight, 14, 1, 4, width: 4, tag: 'charge2'), ...block(UnitType.rider, 14, 2, 5, width: 5, tag: 'charge2'),
      ...block(UnitType.knight, 14, 22, 5, width: 5, tag: 'charge3'), ...block(UnitType.rider, 14, 21, 4, width: 4, tag: 'charge3'),
    ], quietRounds: 0),
    directed('camp', 'Mamluk camp', [
      ...block(UnitType.soldierTroop, 30, 17, 6, width: 3, tag: 'camp'), ...block(UnitType.cannon, 31, 19, 2, width: 2, tag: 'camp'),
    ]),
  ],
  wars: warWith(['charge', 'camp']),
  alliances: const [Alliance(['charge', 'camp'])],
  objectives: Objectives(
    places: const [
      NamedPlace('nile_road', 4, 12, stages: {'road'}),
    ],
    stages: const [
      // First the road to the river is barred: whoever only runs at the enemy leaves it open.
      Stage('road', [Goal('road', Units(min: 4, area: Area(3, 8, 5, 16)), at: Position(x: 4, y: 12))]),
      Stage('charges', [Goal('charges', GroupBroken({'charge1', 'charge2', 'charge3'}, fewerThan: 6))]),
      Stage('camp', [Goal('camp', GroupBroken({'camp'}, fewerThan: 5))]),
    ],
    triggers: const [
      Trigger('second', AnyOf([GroupBroken({'charge1'}, fewerThan: 5), RoundReached(7)]), []),
      Trigger('third', AnyOf([GroupBroken({'charge1', 'charge2'}, fewerThan: 6), RoundReached(14)]), []),
      // Shot at before their turn, they charge at once.
      Trigger('struck2', GroupStruck({'charge2'}), []),
      Trigger('struck3', GroupStruck({'charge3'}), []),
      // Fired on, the train does not wait for the battle to end.
      Trigger('campStruck', GroupStruck({'camp'}), []),
    ],
    orders: const [
      Order('charge', Assault(), groups: {'charge1'}),
      Order('charge', Assault(), groups: {'charge2'}, when: AnyOf([Fired('second'), Fired('struck2')])),
      Order('charge', Assault(), groups: {'charge3'}, when: AnyOf([Fired('third'), Fired('struck3')])),
      Order('camp', Advance(Area(3, 10, 4, 14)), when: AnyOf([InStage('camp'), RoundReached(8), Fired('campStruck')])),
    ],
    defeat: const [GroupIn({'camp'}, Area(3, 8, 5, 16), min: 5), Not(Units(min: 12)), AllOf([InStage('road'), RoundReached(10)])],
    roundLimit: 45,
    stars: const [
      Goal('few', LostAtMost(17, units: {UnitType.musketeer, UnitType.cannon, UnitType.dragoon})),
      Goal('fast', ByRound(32)),
    ],
    locks: powderAge,
    hints: const [
      Hint('square', AllOf([Not(InStage('camp')), Not(RoundReached(6))])),
      Hint('train', AllOf([Not(InStage('camp')), RoundReached(6)])),
    ],
  ),
);
