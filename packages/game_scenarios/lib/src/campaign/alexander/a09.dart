import 'package:game_core/game_core.dart';

import '../caesar/life_kit.dart';
import '../mission_kit.dart';
import '../sketch.dart';

/// The Hill Forts, 327 BC: the road into India, two forts and the baggage.
final alexanderForts = mission(
  id: 'alexander_09',
  title: 'The Hill Forts',
  rows: (Sketch(40, 22)
        ..mountain(12, 9, 28, 12)
        ..mountain(1, 1, 38, 1)
        ..water(32, 2, 33, 8)
        ..water(32, 13, 33, 20)
        ..food(2, 9, 3, 12))
      .rows,
  sides: [
    player([
      city(5, 10, level: 3), library(4, 10), farm(2, 9), farm(2, 10), farm(2, 11),
      unit(UnitType.commander, 6, 8), ...block(UnitType.pikeman, 9, 4, 10), ...block(UnitType.soldierTroop, 8, 6, 6),
      ...block(UnitType.rider, 7, 6, 4), ...block(UnitType.archer, 6, 12, 4), unit(UnitType.ram, 8, 13),
      unit(UnitType.farmer, 4, 14, 'carts'), unit(UnitType.farmer, 4, 15, 'carts'),
      // The camp on the Hydaspes, where the march ends: it stands there to be seen.
      house(35, 9), house(37, 9), house(35, 13), house(37, 13),
    ], techs: {...macedonTechs, 'siege_engineering'}, stock: stock(wood: 500, stone: 200, iron: 200, food: 4800)),
    // Garrisons of their forts.
    directed('hills', 'Hill peoples', [
      fortress(20, 5), ...block(UnitType.soldierTroop, 19, 3, 4, width: 1, tag: 'north'), ...block(UnitType.soldierTroop, 21, 3, 4, tag: 'north'), ...block(UnitType.archer, 22, 4, 4, tag: 'north'),
      fortress(20, 16), ...block(UnitType.soldierTroop, 19, 15, 4, tag: 'south'), ...block(UnitType.soldierTroop, 21, 15, 4, tag: 'south'), ...block(UnitType.archer, 22, 16, 4, tag: 'south'),
    ]),
    // The sally attacks as soon as it is there.
    directed('sally', 'Hill warriors', [], quietRounds: 0, otherwise: const Assault()),
  ],
  wars: warWith(['hills', 'sally']),
  alliances: const [Alliance(['hills', 'sally'])],
  objectives: Objectives(
    places: const [
      NamedPlace('fort_north', 20, 5, stages: {'forts'}),
      NamedPlace('fort_south', 20, 16, stages: {'forts'}),
      NamedPlace('hydaspes_camp', 36, 11, stages: {'camp'}),
    ],
    named: {'carts'},
    orders: [
      // Each garrison keeps to its fort and the ground round it.
      garrison('hills', const Area(19, 3, 22, 7), groups: {'north'}),
      garrison('hills', const Area(19, 15, 22, 19), groups: {'south'}),
    ],
    stages: const [
      Stage('forts', [Goal('forts', AllOf([Not(HeldPlace(20, 5, side: 'hills')), Not(HeldPlace(20, 16, side: 'hills'))]))], triggers: [
        Trigger('sally', AnyOf([Not(HeldPlace(20, 5, side: 'hills')), Not(HeldPlace(20, 16, side: 'hills'))]), [
          Spawn('sally', [(UnitType.soldierTroop, 13, 2), (UnitType.soldierTroop, 14, 2), (UnitType.soldierTroop, 15, 2), (UnitType.soldierTroop, 16, 2), (UnitType.soldierTroop, 17, 2), (UnitType.soldierTroop, 18, 2)], tag: 'sally'),
        ], warning: 2),
      ]),
      Stage('camp', [Goal('camp', Units(min: 8, area: Area(34, 7, 38, 14)))]),
    ],
    defeat: const [commanderLost, Not(Units(types: {UnitType.farmer})), Not(Units(min: 8))],
    roundLimit: 70,
    stars: const [Goal('carts', LostAtMost(0, units: {UnitType.farmer})), Goal('fast', ByRound(40))],
    locks: antiquity,
    hints: const [Hint('carts', InStage('forts'))],
  ),
);
