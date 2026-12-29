import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'steppe_kit.dart';

/// About 1180: break the Merkit camp and bring Börte home.
final genghisBride = mission(
  age: 2,
  id: 'genghis_01',
  title: 'The Stolen Bride',
  rows: (Sketch(32, 22)
        ..water(1, 10, 30, 11)
        ..grass(8, 10, 8, 11)
        ..grass(23, 10, 23, 11)
        ..forest(18, 1, 21, 7)
        ..forest(22, 7, 30, 8)
        ..food(2, 18, 3, 19))
      .rows,
  sides: [
    player([
      library(3, 17), house(2, 16),
      unit(UnitType.commander, 4, 16),
      ...block(UnitType.rider, 6, 14, 5, width: 5), ...block(UnitType.archer, 6, 15, 3, width: 3),
      ...block(UnitType.archer, 1, 12, 4),
    ], techs: steppeTechs, stock: stock(wood: 100, stone: 50, iron: 50, food: 1400)),
    directed('toghrul', "Toghrul's riders", [...block(UnitType.rider, 11, 14, 3, width: 3)], quietRounds: 0, otherwise: const Assault()),
    directed('merkit', 'Merkit camp', [
      house(26, 3), house(27, 4),
      ...block(UnitType.soldierTroop, 24, 3, 4, width: 2, tag: 'camp'), ...block(UnitType.archer, 25, 5, 2, width: 2, tag: 'camp'),
    ]),
    // Out hunting: they come back in at the map edge once the camp has fallen.
    directed('hunt', 'Merkit riders', const []),
  ],
  wars: const [War([you, 'merkit']), War([you, 'hunt']), War(['toghrul', 'merkit'])],
  alliances: const [Alliance([you, 'toghrul']), Alliance(['merkit', 'hunt'])],
  objectives: Objectives(
    places: const [
      NamedPlace('merkit_camp', 26, 3, stages: {'camp'}),
      NamedPlace('your_tents', 2, 16, stages: {'home'}),
    ],
    named: {'borte'},
    stages: const [
      Stage('camp', [Goal('camp', GroupBeaten('camp'))]),
      Stage('home', [Goal('cart', GroupIn({'borte'}, Area(1, 13, 7, 20)))], triggers: [
        Trigger('pursuit', StageAge(0), [
          Spawn('you', [(UnitType.farmer, 27, 5)], tag: 'borte'),
        ]),
        // (a game saved before has them on the map from the start: then none come)
        Trigger('riders', AllOf([StageAge(0), Not(GroupBroken({'hunt'}, fewerThan: 99))]), [
          Spawn('hunt', [(UnitType.rider, 1, 7), (UnitType.rider, 2, 7), (UnitType.rider, 1, 8), (UnitType.rider, 2, 8)], tag: 'hunt'),
        ], warning: 2),
      ]),
    ],
    // Shot at before the camp falls, the riders of a game saved before do not stand and take it.
    triggers: const [Trigger('huntStruck', GroupStruck({'hunt'}), [])],
    orders: const [Order('hunt', Assault(), when: AnyOf([InStage('home'), Fired('huntStruck')]))],
    defeat: const [GroupBroken({'borte'}, fewerThan: 1), Not(Units())],
    roundLimit: 40,
    // Börte's cart stands in the camp from the first round; the pursuit's trigger hands it over.
    waiting: const [Waiting('pursuit', UnitType.farmer, 27, 5, goal: 'cart')],
    stars: const [
      Goal('few', LostAtMost(3, units: {UnitType.rider, UnitType.archer, UnitType.commander})),
      Goal('fast', ByRound(30)),
    ],
    locks: steppeAge,
    hints: const [Hint('camp', InStage('camp'))],
  ),
);
