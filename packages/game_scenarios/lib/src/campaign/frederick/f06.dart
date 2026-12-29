import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'prussian_kit.dart';

/// Prague, 1757: over the drained ponds against the wing, then against the army behind it.
final frederickPrague = mission(
  age: 3,
  id: 'frederick_06',
  title: 'Prague',
  rows: (Sketch(36, 26)
        ..water(17, 3, 19, 22)
        ..grass(17, 6, 19, 7)
        ..grass(17, 12, 19, 13)
        ..grass(17, 19, 19, 20))
      .rows,
  sides: [
    player([
      library(3, 12), house(3, 14),
      unit(UnitType.commander, 7, 12),
      ...block(UnitType.musketeer, 10, 5, 20, width: 2), ...block(UnitType.dragoon, 8, 15, 8, width: 2),
      ...block(UnitType.cannon, 13, 10, 5), ...block(UnitType.cannon, 13, 15, 3), ...block(UnitType.musketeer, 9, 5, 4),
    ], techs: powderTechs, stock: stock(wood: 100, stone: 50, iron: 50, food: 7000)),
    directed('schwerin', 'Schwerin', [
      unit(UnitType.commander, 10, 20, 'schwerin'), ...block(UnitType.musketeer, 11, 18, 5, width: 1, tag: 'column'),
    ]),
    directed('wing', 'Austrian wing', [
      ...block(UnitType.musketeer, 22, 5, 12, width: 1, tag: 'wing'), ...block(UnitType.cannon, 23, 6, 3, width: 1, tag: 'wing'),
    ]),
    directed('army', 'Austrian army', [
      house(33, 12),
      ...block(UnitType.musketeer, 28, 6, 14, width: 2, tag: 'army'), ...block(UnitType.dragoon, 30, 14, 8, width: 2, tag: 'army'),
    ]),
    // In sight from the start; it marches once the wing is broken.
    directed('reserve', "Charles's reserve", [
      ...block(UnitType.dragoon, 24, 23, 8, width: 4, tag: 'reserve'), ...block(UnitType.musketeer, 28, 23, 6, width: 3, tag: 'reserve'),
    ]),
  ],
  wars: const [
    War([you, 'wing']), War([you, 'army']), War([you, 'reserve']),
    War(['schwerin', 'wing']), War(['schwerin', 'army']), War(['schwerin', 'reserve']),
  ],
  alliances: const [Alliance([you, 'schwerin']), Alliance(['wing', 'army', 'reserve'])],
  objectives: Objectives(
    places: const [
      NamedPlace('passage_north', 18, 6, stages: {'wing'}),
      NamedPlace('passage_middle', 18, 12, stages: {'wing'}),
      NamedPlace('passage_south', 18, 19, stages: {'wing'}),
    ],
    stages: const [
      Stage('wing', [Goal('wing', GroupBroken({'wing'}, fewerThan: 4))]),
      Stage('army', [Goal('army', GroupBroken({'army'}, fewerThan: 8))]),
    ],
    // Shot at from afar, nobody stands and takes it: the wing at its third loss, the others at once.
    triggers: const [
      Trigger('wingStruck', GroupBroken({'wing'}, fewerThan: 13), []),
      Trigger('armyStruck', GroupStruck({'army'}), []),
      Trigger('reserveStruck', GroupStruck({'reserve'}), []),
    ],
    orders: [
      // The old marshal stays behind his column.
      const Order('schwerin', Advance(Area(14, 19, 16, 20)), groups: {'schwerin'}),
      const Order('schwerin', Protect('schwerin'), groups: {'column'}, when: InStage('army')),
      const Order('schwerin', Advance(Area(20, 19, 23, 20))),
      const Order('army', Assault(), when: AllOf([InStage('army'), RoundReached(6)])),
      const Order('reserve', Assault(), when: InStage('army')),
      ...sally('wing', 'wing', 'wingStruck', post: const Area(22, 5, 23, 16)),
      ...sally('army', 'army', 'armyStruck', post: const Area(28, 6, 31, 20)),
      ...sally('reserve', 'reserve', 'reserveStruck', post: const Area(24, 23, 30, 24)),
      // Until they are hit, all three hold their posts.
      const Order('wing', Hold(Area(22, 5, 23, 16)), groups: {'wing'}),
      const Order('army', Hold(Area(28, 6, 31, 20)), groups: {'army'}),
      const Order('reserve', Hold(Area(24, 23, 30, 24)), groups: {'reserve'}),
    ],
    defeat: const [Not(Units(min: 10))],
    roundLimit: 50,
    stars: const [
      Goal('schwerin', Units(types: {UnitType.commander}, side: 'schwerin')),
      Goal('few', LostAtMost(12, units: {UnitType.musketeer, UnitType.dragoon, UnitType.cannon})),
    ],
    locks: powderAge,
    hints: const [Hint('ponds', InStage('wing'))],
  ),
);
