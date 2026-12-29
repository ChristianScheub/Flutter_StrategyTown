import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'hannibal_kit.dart';

/// The hill villages: the one on this side of the river and the one beyond it.
const _near = Position(x: 12, y: 5), _far = Position(x: 27, y: 14);

/// 1. Iberia, 229 BC: take the two hill villages and bring the silver home.
final hannibalOath = mission(
  id: 'hannibal_01',
  title: 'The Oath',
  rows: (Sketch(36, 20)
        ..water(18, 1, 19, 18)
        ..grass(18, 9, 19, 10)
        ..food(3, 13, 6, 14)
        ..forest(8, 15, 11, 17)
        ..stone(32, 3, 33, 4))
      .rows,
  sides: [
    player([
      city(4, 10, level: 2), library(3, 10), barracks(4, 8), farm(3, 13), farm(4, 13), farm(5, 13),
      unit(UnitType.commander, 6, 10),
      ...block(UnitType.soldierTroop, 7, 8, 8, width: 2), ...block(UnitType.rider, 9, 8, 3), ...block(UnitType.archer, 6, 7, 2, width: 2),
    ], techs: punicTechs, stock: stock(food: 700)),
    directed('near', 'Near hill village', [
      house(_near.x, _near.y), ...block(UnitType.soldierTroop, 11, 6, 6, width: 3, tag: 'near'),
    ], near: 2),
    directed('far', 'Far hill village', [
      house(_far.x, _far.y), ...block(UnitType.soldierTroop, 26, 12, 8, width: 4, tag: 'far'),
    ]),
  ],
  wars: warWith(['near', 'far']),
  objectives: Objectives(
    places: const [
      NamedPlace('near_village', 12, 5, stages: {'villages'}),
      NamedPlace('far_village', 27, 14, stages: {'villages'}),
      NamedPlace('ford', 18, 9, stages: {'villages'}),
    ],
    named: {'silver'},
    stages: [
      Stage('villages', [
        Goal('near', Not(HeldPlace(_near.x, _near.y, side: 'near'))),
        Goal('far', Not(HeldPlace(_far.x, _far.y, side: 'far'))),
      ]),
      const Stage('silver', [Goal('home', GroupIn({'silver'}, Area(1, 7, 7, 14)))], triggers: [
        Trigger('cart', StageAge(0), [Spawn(you, [(UnitType.farmer, 24, 10)], tag: 'silver')]),
      ]),
    ],
    // The warriors of the far hill come down to the ford once strangers are over the river.
    triggers: const [Trigger('crossed', Units(area: Area(20, 1, 34, 18)), [])],
    orders: [
      const Order('far', Assault(), when: Fired('crossed')),
      // The near village is a garrison: left free or only until hit, it comes out and the star for few losses is lost.
      const Order('near', Stand()),
      // The far one holds until it is hit.
      const Order('far', Hold(Area(26, 12, 29, 13)), id: 'farStands', until: GroupStruck({'far'})),
    ],
    // The silver lies ready at the far village.
    waiting: const [Waiting('cart', UnitType.farmer, 24, 10, goal: 'home')],
    defeat: const [commanderLost, Not(Buildings(BuildingType.cityCenter)), GroupBeaten('silver')],
    roundLimit: 50,
    stars: const [
      Goal('few', LostAtMost(3, units: {UnitType.soldierTroop, UnitType.rider, UnitType.archer})),
      Goal('fast', ByRound(45)),
    ],
    locks: antiquity,
    hints: const [Hint('ford', InStage('villages'), at: Position(x: 18, y: 9))],
  ),
);
