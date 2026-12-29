import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'life_kit.dart';

/// The Rubicon, 49 BC: cross the river, take the towns and reach the harbour of Brundisium.
final caesarRubicon = mission(
  id: 'caesar_06',
  title: 'The Rubicon',
  rows: (Sketch(44, 20)
        ..water(8, 1, 9, 8)
        ..water(8, 11, 9, 18)
        ..water(41, 1, 42, 18)
        ..mountain(16, 1, 30, 3)
        ..mountain(14, 16, 26, 18)
        ..forest(22, 4, 24, 6))
      .rows,
  sides: [
    player([
      library(2, 10),
      unit(UnitType.commander, 3, 10), ...block(UnitType.legionary, 4, 7, 5), ...block(UnitType.legionary, 5, 7, 5),
      ...block(UnitType.rider, 6, 8, 4),
    ], techs: romanTechs, stock: stock(wood: 200, stone: 100, iron: 100, food: 2600)),
    // Small posts in the towns: they do not march out.
    directed('pompeians', 'Pompeians', [
      // Open towns of houses, walked into; Corfinium is a town centre with a garrison.
      house(14, 10), house(15, 10), house(20, 11), house(28, 8), house(34, 12),
      city(26, 13, level: 2), ...block(UnitType.soldierTroop, 24, 12, 4, width: 2, tag: 'corfinium'),
      ...block(UnitType.soldierTroop, 27, 12, 4, width: 2, tag: 'corfinium'), ...block(UnitType.archer, 25, 14, 3, width: 3, tag: 'corfinium'),
      ...block(UnitType.soldierTroop, 18, 9, 2), ...block(UnitType.soldierTroop, 22, 9, 2),
      ...block(UnitType.soldierTroop, 30, 10, 2), ...block(UnitType.soldierTroop, 36, 10, 2),
      harbour(40, 10), ...block(UnitType.soldierTroop, 38, 9, 4, width: 2, tag: 'port'),
      // Enough for the garrisons; a taken town hands its store to the player.
    ], stock: const {ResourceType.food: 9999}, otherwise: const Stand()),
  ],
  wars: warWith(['pompeians']),
  objectives: Objectives(
    places: const [
      NamedPlace('ariminum', 14, 10, stages: {'ariminum'}),
      NamedPlace('brundisium', 39, 10, stages: {'brundisium'}),
    ],
    cityNames: const [CityName(26, 13, 'Corfinium')],
    stages: const [
      Stage('ariminum', [Goal('ariminum', Not(HeldPlace(14, 10, side: 'pompeians')))]),
      Stage('corfinium', [Goal('corfinium', Not(HeldPlace(26, 13, side: 'pompeians')))]),
      Stage('brundisium', [Goal('brundisium', Units(area: Area(37, 8, 40, 12)))]),
    ],
    triggers: const [
      Trigger('break', GroupBroken({'corfinium'}, fewerThan: 5), [Rout({'corfinium'})]),
    ],
    defeat: const [commanderLost, Not(Units(min: 6))],
    roundLimit: 50,
    stars: const [
      Goal('loss', LostAtMost(0, units: {
        UnitType.commander, UnitType.legionary, UnitType.rider, UnitType.soldierTroop, UnitType.archer, UnitType.pikeman,
        UnitType.mercenary, UnitType.ram, UnitType.catapult,
      })),
      Goal('fast', ByRound(24)),
    ],
    locks: antiquity,
    hints: const [Hint('open', InStage('ariminum'))],
  ),
);
