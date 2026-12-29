import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'hannibal_kit.dart';

/// 5. The Alps, 218 BC: up to the pass and down into Italy, through four ambushes.
final hannibalAlps = mission(
  id: 'hannibal_05',
  title: 'The Alps',
  rows: (Sketch(46, 24)
        ..mountain(1, 1, 44, 22)
        ..grass(1, 9, 10, 15) // the valley of the march
        ..grass(11, 11, 22, 12) // the short, narrow way
        ..grass(8, 4, 9, 8) // the long way round
        ..grass(10, 4, 25, 5)
        ..grass(24, 6, 25, 9)
        ..grass(22, 10, 27, 13) // the pass
        ..grass(28, 11, 34, 13)
        ..grass(34, 7, 44, 18)) // the plain of Italy
      .rows,
  sides: [
    player([
      library(1, 15),
      unit(UnitType.commander, 2, 12),
      ...block(UnitType.soldierTroop, 5, 10, 12, width: 3), ...block(UnitType.rider, 8, 10, 4), ...block(UnitType.archer, 4, 10, 3),
      ...block(UnitType.warElephant, 2, 14, 4, width: 4), ...block(UnitType.farmer, 2, 9, 2, width: 2),
    ], techs: punicTechs, stock: stock(food: 5200)),
    directed('tribes', 'Mountain tribes', [
      house(24, 10),
      // Four ambushes, in sight from the start.
      troop(18, 11, 'first'), troop(18, 12, 'first'), troop(19, 11, 'first'), troop(19, 12, 'first'), bowman(20, 11, 'first'), bowman(20, 12, 'first'),
      troop(21, 4, 'long'), troop(21, 5, 'long'), troop(22, 4, 'long'), bowman(23, 4, 'long'),
      troop(30, 11, 'second'), troop(30, 12, 'second'), troop(30, 13, 'second'), troop(31, 11, 'second'), bowman(32, 12, 'second'), bowman(32, 13, 'second'),
      troop(37, 8, 'third'), troop(37, 9, 'third'), troop(37, 16, 'third'), troop(37, 17, 'third'), bowman(38, 8, 'third'), bowman(38, 17, 'third'),
    ]),
    directed('town', 'Taurini', [house(42, 12)]),
  ],
  wars: warWith(['tribes']),
  objectives: Objectives(
    places: const [
      NamedPlace('pass', 24, 11, stages: {'pass'}),
      NamedPlace('italy', 40, 12, stages: {'italy'}),
      NamedPlace('long_way', 8, 8, stages: {'pass'}),
    ],
    stages: const [
      Stage('pass', [Goal('pass', Units(min: 1, area: Area(22, 10, 27, 13)))]),
      Stage('italy', [Goal('italy', Units(min: 10, area: Area(36, 7, 44, 18)))]),
    ],
    triggers: const [
      Trigger('first', AnyOf([Units(area: Area(12, 11, 14, 12)), GroupStruck({'first'})]), []),
      Trigger('long', AnyOf([Units(area: Area(11, 4, 14, 5)), GroupStruck({'long'})]), []),
      Trigger('second', AnyOf([Units(area: Area(23, 10, 27, 13)), GroupStruck({'second'})]), []),
      Trigger('third', AnyOf([Units(area: Area(33, 11, 35, 13)), GroupStruck({'third'})]), []),
    ],
    // An ambush moves once the march reaches it, or it is hit from afar.
    orders: const [
      Order('tribes', Assault(), groups: {'first'}, when: Fired('first')),
      Order('tribes', Assault(), groups: {'long'}, when: Fired('long')),
      Order('tribes', Assault(), groups: {'second'}, when: Fired('second')),
      Order('tribes', Assault(), groups: {'third'}, when: Fired('third')),
      // Until then each lies in wait at its place.
      Order('tribes', Hold(Area(18, 11, 20, 12)), groups: {'first'}),
      Order('tribes', Hold(Area(21, 4, 23, 5)), groups: {'long'}),
      Order('tribes', Hold(Area(30, 11, 32, 13)), groups: {'second'}),
      Order('tribes', Hold(Area(37, 8, 38, 17)), groups: {'third'}),
    ],
    defeat: const [commanderLost, Not(Units(min: 10))],
    roundLimit: 70,
    stars: const [Goal('elephants', Units(types: {UnitType.warElephant}, min: 2, area: Area(36, 7, 44, 18))), Goal('fast', ByRound(40))],
    locks: antiquity,
    hints: const [Hint('way', InStage('pass'), at: Position(x: 8, y: 8))],
  ),
);
