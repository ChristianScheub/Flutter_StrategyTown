import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';

/// 17. The winter camp, 54 BC: four waves against the wall.
final winterCamp = mission(
  id: 'caesar_17',
  title: 'The Winter Camp',
  rows: (Sketch(28, 18)..forest(2, 1, 8, 3)..forest(2, 14, 8, 16)..forest(20, 1, 26, 3)..forest(20, 14, 26, 16)..stone(2, 8, 2, 9)..food(8, 4, 10, 4)).rows,
  sides: [
    player([
      city(9, 8, level: 4), library(8, 8), farm(7, 7), farm(7, 8), farm(7, 9), barracks(9, 10),
      wall(13, 5), wall(13, 6), wall(13, 7), wall(13, 8), wall(13, 9), wall(13, 10), wall(13, 11),
      wall(9, 5), wall(10, 5), wall(11, 5), wall(12, 5), wall(9, 11), wall(10, 11), wall(11, 11), wall(12, 11),
      tower(12, 7), tower(12, 9), legion(11, 7), legion(11, 9), bowman(12, 6), bowman(12, 8), bowman(12, 10),
      unit(UnitType.commander, 10, 8), unit(UnitType.architect, 10, 7),
    ], techs: {...romanTechs, 'quarrying', 'masonry'}, stock: stock(wood: 700, stone: 700, iron: 400, food: 1000)),
    scripted('eburones', 'Eburones', SeatRole.assault),
  ],
  wars: warWith(['eburones']),
  objectives: Objectives(
    stages: const [
      Stage('winter', [Goal('hold', RoundReached(24))], triggers: [
        Trigger('w1', RoundReached(3), [
          Spawn('eburones', [(UnitType.soldierTroop, 18, 8), (UnitType.soldierTroop, 18, 9), (UnitType.soldierTroop, 18, 7)], tag: 'w1')
        ]),
        Trigger('w2', RoundReached(7), [
          Spawn('eburones', [(UnitType.soldierTroop, 18, 7), (UnitType.soldierTroop, 18, 8), (UnitType.soldierTroop, 18, 9), (UnitType.ram, 19, 8), (UnitType.archer, 19, 9)], tag: 'w2')
        ]),
        Trigger('w3', RoundReached(11), [
          Spawn('eburones', [(UnitType.soldierTroop, 18, 6), (UnitType.soldierTroop, 18, 8), (UnitType.soldierTroop, 18, 10), (UnitType.soldierTroop, 19, 7), (UnitType.ram, 19, 8), (UnitType.ram, 19, 9), (UnitType.archer, 19, 6), (UnitType.archer, 19, 10)], tag: 'w3')
        ]),
        Trigger('w4', RoundReached(15), [
          Spawn('eburones', [(UnitType.soldierTroop, 18, 6), (UnitType.soldierTroop, 18, 7), (UnitType.soldierTroop, 18, 9), (UnitType.soldierTroop, 18, 10), (UnitType.soldierTroop, 19, 6), (UnitType.soldierTroop, 19, 10), (UnitType.ram, 19, 8), (UnitType.catapult, 20, 8), (UnitType.archer, 19, 7), (UnitType.archer, 19, 9)], tag: 'w4')
        ]),
      ]),
    ],
    defeat: const [Not(HeldPlace(9, 8))],
    stars: const [Goal('wall', LostAtMost(0, buildings: {BuildingType.wall})), Goal('commander', Units(types: {UnitType.commander}))],
    locks: Locks(techs: laterTechs),
    hints: const [Hint('repair', Not(RoundReached(7)))],
  ),
);
