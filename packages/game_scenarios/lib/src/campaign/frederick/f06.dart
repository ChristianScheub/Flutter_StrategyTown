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
      ...block(UnitType.cannon, 13, 10, 5),
    ], techs: powderTechs, stock: stock(wood: 100, stone: 50, iron: 50, food: 7000)),
    scripted('schwerin', 'Schwerin', SeatRole.guard, [
      unit(UnitType.commander, 10, 20, 'schwerin'), ...block(UnitType.musketeer, 11, 18, 5, width: 1, tag: 'column'),
    ], const {}, hostFood),
    scripted('wing', 'Austrian wing', SeatRole.guard, [
      ...block(UnitType.musketeer, 22, 5, 12, width: 1, tag: 'wing'), ...block(UnitType.cannon, 23, 6, 3, width: 1, tag: 'wing'),
    ], const {}, hostFood),
    scripted('army', 'Austrian army', SeatRole.guard, [
      house(33, 12),
      ...block(UnitType.musketeer, 28, 6, 14, width: 2, tag: 'army'), ...block(UnitType.dragoon, 30, 14, 8, width: 2, tag: 'army'),
    ], const {}, hostFood),
    scripted('reserve', 'Reserve of Charles', SeatRole.assault, const [], const {}, hostFood),
  ],
  wars: const [
    War([you, 'wing']), War([you, 'army']), War([you, 'reserve']),
    War(['schwerin', 'wing']), War(['schwerin', 'army']), War(['schwerin', 'reserve']),
  ],
  alliances: const [Alliance([you, 'schwerin']), Alliance(['wing', 'army', 'reserve'])],
  objectives: Objectives(
    stages: const [
      Stage('wing', [Goal('wing', GroupBroken({'wing'}, fewerThan: 4))]),
      Stage('army', [Goal('army', GroupBroken({'army'}, fewerThan: 8))], triggers: [
        Trigger('reserve', StageAge(0), [
          Spawn('reserve', [
            (UnitType.dragoon, 24, 23), (UnitType.dragoon, 25, 23), (UnitType.dragoon, 26, 23), (UnitType.dragoon, 27, 23),
            (UnitType.dragoon, 24, 24), (UnitType.dragoon, 25, 24), (UnitType.dragoon, 26, 24), (UnitType.dragoon, 27, 24),
            (UnitType.musketeer, 28, 23), (UnitType.musketeer, 29, 23), (UnitType.musketeer, 30, 23), (UnitType.musketeer, 28, 24),
            (UnitType.musketeer, 29, 24), (UnitType.musketeer, 30, 24),
          ], tag: 'reserve'),
        ]),
      ]),
    ],
    orders: const [
      // The old marshal stays behind his column.
      Order('schwerin', Advance(Area(14, 19, 16, 20)), groups: {'schwerin'}),
      Order('schwerin', Protect('schwerin'), groups: {'column'}, when: InStage('army')),
      Order('schwerin', Advance(Area(20, 19, 23, 20))),
      Order('army', Assault(), when: AllOf([InStage('army'), RoundReached(6)])),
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
