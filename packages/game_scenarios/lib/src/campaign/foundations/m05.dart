import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';

/// 5. The Scholars: research eight technologies while small raids come.
final scholars = mission(
  id: 'foundations_05',
  title: 'The Scholars',
  rows: (Sketch(24, 14)..forest(3, 2, 6, 4)..stone(3, 10, 5, 11)..iron(8, 2, 9, 2)..mountain(17, 1, 17, 4)..food(2, 6, 2, 8)).rows,
  sides: [
    player([
      city(7, 7, level: 5), library(6, 6), const Piece.building(BuildingType.university, 8, 6),
      const Piece.building(BuildingType.university, 8, 8), house(6, 8), house(7, 8), house(7, 6),
      farm(4, 7), farm(4, 8), farm(4, 9), barracks(10, 7),
      unit(UnitType.soldierTroop, 11, 7), unit(UnitType.archer, 11, 8),
    ], stock: stock(wood: 700, stone: 500, iron: 300, food: 500)),
    scripted('raiders', 'Raiders', SeatRole.assault),
  ],
  wars: warWith(['raiders']),
  objectives: const Objectives(
    stages: [
      Stage('learn', [Goal('research', Researched(8))], triggers: [
        Trigger('raid1', RoundReached(8), [Spawn('raiders', [(UnitType.soldierTroop, 22, 7)], tag: 'raid1')]),
        Trigger('raid2', RoundReached(16), [Spawn('raiders', [(UnitType.soldierTroop, 22, 6), (UnitType.soldierTroop, 22, 8)], tag: 'raid2')]),
      ]),
    ],
    defeat: [Not(Buildings(BuildingType.library))],
    roundLimit: 60,
    stars: [Goal('fast', ByRound(35)), Goal('busy', Happened(Counter.twoUniversitiesBusy))],
    hints: [Hint('library', Researched(0))],
  ),
);
