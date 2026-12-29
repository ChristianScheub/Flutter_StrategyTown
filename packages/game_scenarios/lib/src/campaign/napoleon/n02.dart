import 'package:game_core/game_core.dart';

import '../army_kit.dart';
import '../mission_kit.dart';
import '../powder_kit.dart';
import '../sketch.dart';

/// Lodi, 1796: one bridge, and the Austrian horse back on your own bank once you are over.
final napoleonLodi = mission(
  age: 3,
  id: 'napoleon_02',
  title: 'The Bridge at Lodi',
  rows: (Sketch(34, 20)
        ..water(16, 1, 18, 18)
        ..grass(16, 9, 18, 10)
        ..grass(16, 17, 18, 17))
      .rows,
  sides: [
    player([
      library(4, 8), house(4, 11),
      unit(UnitType.commander, 7, 9, 'army'),
      ...block(UnitType.musketeer, 10, 6, 7, tag: 'army'), ...block(UnitType.soldierTroop, 11, 8, 3, tag: 'army'),
      ...block(UnitType.dragoon, 10, 14, 3, tag: 'army'), ...block(UnitType.cannon, 12, 7, 3, tag: 'army'),
      ...block(UnitType.musketeer, 9, 2, 4, tag: 'army'), ...block(UnitType.cannon, 9, 6, 2, tag: 'army'),
    ], techs: powderTechs, stock: stock(wood: 100, stone: 50, iron: 50, food: 3200)),
    directed('rearguard', 'Austrian rearguard', [
      unit(UnitType.cannon, 22, 5, 'guns'), unit(UnitType.cannon, 22, 14, 'guns'),
      ...block(UnitType.musketeer, 23, 6, 8, tag: 'rearguard'), ...block(UnitType.cannon, 22, 8, 3, tag: 'guns'),
    ]),
    directed('horse', 'Austrian horse', [...block(UnitType.dragoon, 27, 8, 4)], quietRounds: 0, otherwise: const Assault()),
    directed('returning', 'Returning horse', const [], quietRounds: 0, otherwise: const Assault()),
  ],
  wars: warWith(['rearguard', 'horse', 'returning']),
  alliances: const [Alliance(['rearguard', 'horse', 'returning'])],
  objectives: Objectives(
    places: const [
      NamedPlace('bridge_end', 19, 9, stages: {'cross'}),
      NamedPlace('guns', 22, 9, stages: {'guns'}),
      NamedPlace('ford_end', 21, 17, stages: {'guns'}),
    ],
    stages: const [
      Stage('cross', [Goal('cross', GroupIn({'army'}, Area(19, 1, 32, 18), min: 6))]),
      // The ford the Austrians forgot: whoever only throws everything at the bridge and the guns leaves it unheld.
      Stage('guns', [Goal('guns', GroupBeaten('guns')), Goal('ford', GroupIn({'army'}, Area(19, 15, 24, 18), min: 3), at: Position(x: 21, y: 17))]),
    ],
    triggers: const [
      Trigger('returns', GroupIn({'army'}, Area(19, 1, 32, 18)), [
        Spawn('returning', [
          (UnitType.dragoon, 4, 1), (UnitType.dragoon, 2, 1), (UnitType.dragoon, 3, 1),
          (UnitType.dragoon, 1, 2), (UnitType.dragoon, 2, 2), (UnitType.dragoon, 3, 2),
        ], tag: 'returning'),
      ], warning: 2),
    ],
    defeat: const [Not(Units(min: 6))],
    roundLimit: 40,
    stars: const [Goal('few', LostAtMost(9, units: {UnitType.musketeer, UnitType.soldierTroop, UnitType.dragoon, UnitType.cannon})), Goal('fast', ByRound(18))],
    locks: powderAge,
    hints: const [Hint('guns', InStage('cross'))],
  ),
);
