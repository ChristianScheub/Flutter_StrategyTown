import 'package:game_core/game_core.dart';

import '../mission_kit.dart';

/// 5. The Scholars: research eight technologies while small raids come.
final scholars = mission(
  id: 'foundations_05',
  title: 'The Scholars',
  rows: const [
    '~~~~~~~~~~~~~~~~~~~~~~~~',
    '~~^^^^^^^......^^^^^~~~~',
    '~^^^^^^^^^..^^^^^^^^..~~',
    '~^^ffffII^..^^^^^^.....~',
    '~^.ffff........^^......~',
    '~^.www.........^^^.....~',
    '~^.www.................~',
    '~^.www.................~',
    '~^.www.................~',
    '~^.www.........^^^.....~',
    '~^.sss.........^^......~',
    '~^^sss.......^^^^^....~~',
    '~~^^^^^^^^^^^^^^^^^..~~~',
    '~~~~~~~~~~~~~~~~~~~~~~~~',
  ],
  sides: [
    player([
      city(7, 7, level: 5), library(6, 6), const Piece.building(BuildingType.university, 8, 6),
      const Piece.building(BuildingType.university, 8, 8), house(6, 8), house(7, 8), house(7, 6),
      farm(4, 7), farm(4, 8), farm(4, 9), barracks(10, 7),
      unit(UnitType.soldierTroop, 11, 7), unit(UnitType.archer, 11, 8),
    ], stock: stock(wood: 700, stone: 500, iron: 300, food: 500)),
    // Raiders come to attack: they storm from the moment they appear.
    directed('raiders', 'Raiders', const [], quietRounds: 0, otherwise: const Assault()),
  ],
  wars: warWith(['raiders']),
  objectives: const Objectives(
    places: [
      NamedPlace('north_pass', 11, 3, stages: {'learn'}),
      NamedPlace('valley_entrance', 20, 7, stages: {'learn'}),
    ],
    stages: [
      Stage('learn', [Goal('research', Researched(8))], triggers: [
        Trigger('raid1', RoundReached(6), [Spawn('raiders', [(UnitType.soldierTroop, 22, 7)], tag: 'raid1')], warning: 2),
        Trigger('raid2', RoundReached(14), [Spawn('raiders', [(UnitType.soldierTroop, 10, 1), (UnitType.soldierTroop, 12, 1)], tag: 'raid2')], warning: 2),
      ]),
    ],
    defeat: [Not(Buildings(BuildingType.library))],
    roundLimit: 120,
    stars: [Goal('fast', ByRound(35)), Goal('busy', Happened(Counter.twoUniversitiesBusy))],
    // The first hint that holds is shown: the warning comes before the lesson.
    hints: [Hint('north', AllOf([RoundReached(9), Not(RoundReached(16))])), Hint('library', Researched(0))],
  ),
);
