import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';

/// 16. Britain, 55 BC: land on the chalk coast and hold the beach.
final acrossTheOcean = mission(
  id: 'caesar_16',
  title: 'Across the Ocean',
  rows: (Sketch(30, 18)..water(11, 1, 17, 16)..mountain(18, 1, 18, 5)..mountain(18, 12, 18, 16)..forest(2, 2, 5, 4)..forest(25, 2, 27, 4)..food(6, 4, 8, 4)).rows,
  sides: [
    player([
      city(7, 8, level: 4), library(6, 8), farm(4, 7), farm(4, 8), farm(4, 9), harbour(10, 8), barracks(7, 10),
      unit(UnitType.galley, 11, 7), unit(UnitType.galley, 11, 9),
      legion(10, 7), legion(10, 9), legion(9, 7), legion(9, 9), bowman(9, 8), unit(UnitType.commander, 8, 8),
    ], techs: {...romanTechs, 'sawmilling', 'seafaring'}, stock: stock(wood: 700, stone: 300, iron: 400, food: 900)),
    scripted('beach', 'Britons of the coast', SeatRole.guard, [troop(20, 7), troop(20, 9)]),
    scripted('inland', 'Britons of the hills', SeatRole.assault, [tower(26, 8)]),
  ],
  wars: warWith(['beach', 'inland']),
  alliances: const [Alliance(['beach', 'inland'])],
  objectives: Objectives(
    stages: const [
      Stage('land', [Goal('ashore', Units(min: 4, types: {UnitType.legionary, UnitType.soldierTroop, UnitType.archer, UnitType.commander}, area: Area(18, 1, 28, 16)))]),
      Stage('beach', [Goal('hold', AllOf([StageAge(6), Units(area: Area(18, 1, 28, 16))]))], triggers: [
        Trigger('hills', StageAge(1), [
          Spawn('inland', [(UnitType.soldierTroop, 25, 6), (UnitType.soldierTroop, 25, 10), (UnitType.archer, 26, 9)], tag: 'hills'),
        ]),
      ]),
    ],
    defeat: const [
      AllOf([Not(Units(types: {UnitType.galley})), Not(Units(area: Area(18, 1, 28, 16)))]),
    ],
    roundLimit: 40,
    stars: const [Goal('ships', LostAtMost(0, units: {UnitType.galley})), Goal('village', Not(HeldPlace(26, 8, side: 'inland')))],
    locks: Locks(techs: laterTechs),
    hints: const [Hint('coast', Not(Units(area: Area(18, 1, 28, 16))))],
  ),
);
