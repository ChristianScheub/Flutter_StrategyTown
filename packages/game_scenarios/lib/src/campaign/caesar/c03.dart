import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'life_kit.dart';

/// The White Cliffs, 55 BC: land through the gap, hold the beach, take the Britons' fort.
final caesarCliffs = mission(
  id: 'caesar_03',
  title: 'The White Cliffs',
  rows: (Sketch(34, 30)
        ..water(1, 14, 32, 21)
        ..mountain(1, 10, 9, 13)
        ..mountain(15, 10, 32, 13)
        ..mountain(20, 1, 20, 7)
        ..mountain(28, 1, 28, 6)
        ..mountain(21, 7, 26, 7)
        ..forest(2, 24, 4, 27)
        ..food(8, 25, 10, 27))
      .rows,
  sides: [
    player([
      city(12, 25, level: 3), library(11, 25), farm(8, 25), farm(9, 25), farm(10, 25), harbour(13, 22),
      unit(UnitType.commander, 13, 24), ...block(UnitType.legionary, 14, 23, 4, width: 4), ...block(UnitType.legionary, 14, 24, 4, width: 4),
      ...block(UnitType.archer, 14, 25, 3, width: 3), ...block(UnitType.rider, 18, 25, 2), unit(UnitType.ram, 12, 24),
      ...block(UnitType.galley, 10, 17, 4, width: 1),
    ], techs: {...romanTechs, 'sawmilling', 'seafaring', 'siege_engineering'}.difference({'archery'}), stock: stock(wood: 500, stone: 200, iron: 100, food: 1500)),
    // The men at the beach hold it until they are hit; the fort has its garrison.
    directed('britons', 'Britons', [
      ...block(UnitType.soldierTroop, 9, 6, 4, width: 4, tag: 'beach'), ...block(UnitType.archer, 9, 5, 2, width: 2, tag: 'beach'),
      fortress(24, 3), ...block(UnitType.soldierTroop, 22, 4, 6, width: 3, tag: 'fort'), ...block(UnitType.archer, 25, 2, 2, width: 2, tag: 'fort'),
    ]),
    // The chariots attack as soon as they are there.
    directed('chariots', 'British chariots', [], quietRounds: 0, otherwise: const Assault()),
  ],
  wars: warWith(['britons', 'chariots']),
  alliances: const [Alliance(['britons', 'chariots'])],
  objectives: Objectives(
    places: const [
      NamedPlace('beach', 12, 12, stages: {'land', 'beach'}),
      NamedPlace('hill_fort', 24, 3, stages: {'fort'}),
    ],
    stages: const [
      Stage('land', [Goal('land', Units(min: 6, area: Area(1, 1, 19, 12)))]),
      Stage('beach', [Goal('hold', Lasting('beach', 6, Units(min: 3, area: Area(6, 5, 18, 12))))], triggers: [
        Trigger('chariots', StageAge(0), [
          Spawn('chariots', [
            (UnitType.rider, 1, 5), (UnitType.rider, 1, 6), (UnitType.rider, 1, 7), (UnitType.rider, 2, 5), (UnitType.rider, 2, 6), (UnitType.rider, 2, 7),
          ], tag: 'chariots'),
        ], warning: 2),
      ]),
      Stage('fort', [Goal('fort', Not(HeldPlace(24, 3, side: 'britons')))]),
    ],
    orders: [
      garrison('britons', const Area(22, 2, 26, 5), groups: {'fort'}),
      // Free they leave the beach, and the model solution never takes the fort.
      const Order('britons', Hold(Area(9, 5, 12, 6)), groups: {'beach'}, id: 'beachWaits', until: GroupStruck({'beach'})),
    ],
    defeat: const [Not(HeldPlace(12, 25)), commanderLost, Not(Units(min: 3))],
    roundLimit: 70,
    stars: const [Goal('ships', LostAtMost(0, units: {UnitType.galley})), Goal('fast', ByRound(30))],
    locks: antiquity,
    hints: const [Hint('guard', InStage('beach'))],
  ),
);
