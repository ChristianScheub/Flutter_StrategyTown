import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';

/// 20. Alesia, 52 BC: a town inside, a whole people outside.
final alesia = mission(
  id: 'caesar_20',
  title: 'Alesia',
  rows: (Sketch(34, 24)..mountain(20, 10, 20, 10)..mountain(20, 14, 20, 14)..forest(2, 2, 5, 4)..forest(28, 19, 31, 21)..stone(3, 19, 4, 20)..food(9, 7, 11, 7)..food(28, 11, 28, 13)).rows,
  sides: [
    player([
      city(10, 12, level: 5), library(9, 12), farm(8, 11), farm(8, 12), farm(8, 13), farm(9, 14), barracks(12, 10), barracks(12, 14),
      // The outer ring, against the relief army from the west.
      wall(5, 8), wall(5, 9), wall(5, 10), wall(5, 11), wall(5, 12), wall(5, 13), wall(5, 14), wall(5, 15), wall(5, 16),
      tower(6, 10), tower(6, 14),
      // The inner ring, around the town.
      wall(17, 9), wall(17, 10), wall(17, 11), wall(17, 13), wall(17, 14), wall(17, 15),
      tower(16, 10), tower(16, 14),
      legion(15, 11), legion(15, 12), legion(15, 13), legion(14, 12), legion(7, 10), legion(7, 12), legion(7, 14),
      bowman(6, 9), bowman(6, 12), bowman(6, 15), bowman(15, 10), bowman(15, 14),
      unit(UnitType.ram, 13, 11), unit(UnitType.catapult, 13, 13), unit(UnitType.commander, 11, 12), unit(UnitType.architect, 11, 13),
    ], techs: {...romanTechs, 'siege_engineering', 'siege_crews', 'quarrying', 'masonry'},
        stock: stock(wood: 900, stone: 900, iron: 700, food: 1600)),
    rival('alesia', 'Vercingetorix', 'medium', [
      city(24, 12, level: 3), library(25, 12), farm(27, 11), farm(27, 12), farm(27, 13), barracks(24, 14),
      wall(21, 11), wall(21, 12), wall(21, 13), tower(22, 10), troop(22, 12), troop(22, 13), bowman(23, 11),
    ], style: 'turtle', techs: {'quarrying', 'masonry'}),
    scripted('relief', 'The relief army', SeatRole.assault),
  ],
  wars: warWith(['alesia', 'relief']),
  alliances: const [Alliance(['alesia', 'relief'])],
  objectives: Objectives(
    stages: const [
      Stage('rings', [Goal('hold', RoundReached(20)), Goal('take', Not(HeldPlace(24, 12, side: 'alesia')))], triggers: [
        Trigger('relief', RoundReached(10), [
          Spawn('relief', [
            (UnitType.soldierTroop, 2, 8), (UnitType.soldierTroop, 2, 10), (UnitType.soldierTroop, 2, 12),
            (UnitType.soldierTroop, 2, 14), (UnitType.soldierTroop, 2, 16), (UnitType.archer, 1, 11), (UnitType.archer, 1, 13),
          ], tag: 'relief'),
        ]),
      ]),
    ],
    defeat: const [Not(HeldPlace(10, 12))],
    stars: const [Goal('walls', LostAtMost(0, buildings: {BuildingType.wall})), Goal('fast', ByRound(35))],
    locks: Locks(techs: laterTechs),
    hints: const [Hint('outward', Not(RoundReached(10)))],
  ),
);
