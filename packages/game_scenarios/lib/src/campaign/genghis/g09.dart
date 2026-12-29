import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'steppe_kit.dart';

/// Samarkand, 1220: lure the elephants out of the gate, then take the city.
final genghisSamarkand = mission(
  age: 2,
  id: 'genghis_09',
  title: 'To Samarkand',
  rows: (Sketch(40, 24)
        ..water(5, 4, 7, 5)
        ..food(3, 18, 5, 19)
        ..forest(14, 4, 22, 7)
        ..forest(14, 16, 22, 19))
      .rows,
  sides: [
    player([
      library(3, 12),
      unit(UnitType.commander, 5, 12),
      ...block(UnitType.rider, 8, 8, 8, width: 2), ...block(UnitType.archer, 10, 8, 10), ...block(UnitType.knight, 7, 12, 8, width: 2),
      ...block(UnitType.catapult, 4, 10, 2, width: 2),
      ...block(UnitType.knight, 1, 14, 4),
    ], techs: siegeTechs, stock: stock(wood: 100, stone: 50, iron: 50, food: 6400)),
    directed('samarkand', 'Samarkand', [
      for (var y = 6; y <= 9; y++) wall(30, y),
      for (var y = 14; y <= 17; y++) wall(30, y),
      for (var x = 31; x <= 38; x++) wall(x, 5),
      for (var x = 31; x <= 38; x++) wall(x, 18),
      fortress(35, 11), house(36, 9), house(36, 14),
      ...block(UnitType.warElephant, 29, 10, 5, tag: 'elephants'), ...block(UnitType.soldierTroop, 31, 8, 8, tag: 'sally'),
      ...block(UnitType.knight, 32, 10, 4, tag: 'sally'),
      ...block(UnitType.soldierTroop, 34, 7, 4, width: 2, tag: 'city'), ...block(UnitType.soldierTroop, 34, 15, 4, width: 2, tag: 'city'),
      ...block(UnitType.archer, 33, 9, 4, tag: 'city'), ...block(UnitType.archer, 33, 13, 4, tag: 'city'),
    ], otherwise: const Stand()),
    // They come to the city's help at the map edge once the elephants are beaten.
    directed('gate', 'Gate riders', const []),
  ],
  wars: warWith(['samarkand', 'gate']),
  alliances: const [Alliance(['samarkand', 'gate'])],
  objectives: Objectives(
    places: const [
      NamedPlace('samarkand', 35, 11, stages: {'city'}),
    ],
    stages: const [
      Stage('sally', [Goal('elephants', GroupBeaten('elephants'))]),
      Stage('city', [Goal('city', Not(HeldPlace(35, 11, side: 'samarkand')))], triggers: [
        // (a game saved before has them on the map from the start: then none come)
        Trigger('riders', AllOf([StageAge(0), Not(GroupBroken({'gate'}, fewerThan: 99))]), [
          Spawn('gate', [
            (UnitType.rider, 26, 1), (UnitType.rider, 27, 1), (UnitType.rider, 28, 1), (UnitType.rider, 29, 1),
            (UnitType.rider, 26, 2), (UnitType.rider, 27, 2), (UnitType.rider, 28, 2), (UnitType.rider, 29, 2),
          ], tag: 'gate'),
        ], warning: 2),
      ]),
    ],
    triggers: const [
      Trigger('lure', Units(area: Area(22, 7, 29, 16)), []),
      // Only for a game saved before, where the riders wait outside the gate.
      Trigger('gateStruck', GroupStruck({'gate'}), []),
    ],
    orders: const [
      Order('samarkand', Assault(), groups: {'elephants', 'sally'}, when: Fired('lure')),
      Order('gate', Assault(), when: AnyOf([InStage('city'), Fired('gateStruck')])),
    ],
    defeat: const [commanderLost],
    roundLimit: 70,
    stars: const [Goal('engines', LostAtMost(1, units: {UnitType.catapult})), Goal('fast', ByRound(55))],
    locks: steppeAge,
    hints: const [Hint('elephants', InStage('sally'))],
  ),
);
