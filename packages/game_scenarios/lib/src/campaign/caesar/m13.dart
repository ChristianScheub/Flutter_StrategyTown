import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';

/// 13. The Sabis, 57 BC: close the camp wall while the Nervii burst from the woods.
final sabis = mission(
  id: 'caesar_13',
  title: 'The Sabis',
  rows: (Sketch(28, 18)..water(13, 1, 13, 6)..water(13, 11, 13, 16)..forest(17, 3, 24, 7)..forest(17, 10, 24, 14)..stone(3, 3, 4, 4)..food(5, 4, 7, 4)).rows,
  sides: [
    player([
      city(6, 8, level: 4), library(5, 8), farm(3, 8), farm(3, 9), farm(3, 10), barracks(5, 10),
      wall(9, 6), wall(9, 7), wall(9, 11), house(3, 13),
      unit(UnitType.architect, 8, 8), legion(8, 7), legion(8, 9), legion(8, 10), bowman(7, 7), bowman(7, 10),
      unit(UnitType.commander, 7, 8),
    ], techs: {...romanTechs, 'quarrying', 'masonry'}, stock: stock(wood: 600, stone: 500, iron: 300, food: 700)),
    scripted('nervii', 'Nervii', SeatRole.assault),
  ],
  wars: warWith(['nervii']),
  objectives: Objectives(
    stages: const [
      Stage('dig', [Goal('north', HeldPlace(9, 8)), Goal('mid', HeldPlace(9, 9)), Goal('south', HeldPlace(9, 10)), Goal('alarm', RoundReached(4))], triggers: [
        Trigger('woods', RoundReached(4), [
          Spawn('nervii', [
            (UnitType.soldierTroop, 20, 8), (UnitType.soldierTroop, 20, 9), (UnitType.soldierTroop, 21, 8),
            (UnitType.soldierTroop, 21, 9), (UnitType.archer, 22, 8), (UnitType.archer, 22, 9),
          ], tag: 'nervii'),
        ]),
      ]),
      Stage('drive', [Goal('off', GroupBeaten('nervii'))]),
    ],
    defeat: const [Not(HeldPlace(6, 8))],
    roundLimit: 40,
    stars: const [Goal('baggage', HeldPlace(3, 13)), Goal('commander', Units(types: {UnitType.commander}))],
    locks: Locks(techs: laterTechs),
    hints: const [Hint('wall', AnyOf([Not(HeldPlace(9, 8)), Not(HeldPlace(9, 9)), Not(HeldPlace(9, 10))]))],
  ),
);
