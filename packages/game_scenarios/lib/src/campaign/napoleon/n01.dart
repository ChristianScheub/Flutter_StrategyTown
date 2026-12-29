import 'package:game_core/game_core.dart';

import '../army_kit.dart';
import '../mission_kit.dart';
import '../powder_kit.dart';
import '../sketch.dart';

/// Toulon, 1793: take the fort, bring the guns up, then turn them on the landing behind you.
final napoleonToulon = mission(
  age: 3,
  id: 'napoleon_01',
  title: 'Toulon',
  rows: (Sketch(30, 20)
        ..mountain(14, 2, 24, 8)
        ..grass(16, 4, 22, 7)
        ..grass(18, 8, 19, 8)
        ..water(18, 14, 28, 18))
      .rows,
  sides: [
    player([
      library(3, 10), house(3, 12),
      unit(UnitType.commander, 5, 10),
      ...block(UnitType.musketeer, 8, 7, 7), ...block(UnitType.soldierTroop, 10, 8, 7),
      ...block(UnitType.cannon, 7, 8, 3),
      unit(UnitType.musketeer, 6, 3),
    ], techs: powderTechs, stock: stock(wood: 100, stone: 50, iron: 50, food: 2700)),
    directed('fort', 'Fort Mulgrave', [
      fortress(19, 5), ...block(UnitType.musketeer, 17, 6, 6, width: 6, tag: 'fort'),
      unit(UnitType.cannon, 17, 5, 'fort'), unit(UnitType.cannon, 21, 5, 'fort'),
    ]),
    directed('landing', 'British landing', const [], quietRounds: 0, otherwise: const Assault()),
  ],
  wars: warWith(['fort', 'landing']),
  alliances: const [Alliance(['fort', 'landing'])],
  objectives: Objectives(
    places: const [
      NamedPlace('hill_fort', 19, 5, stages: {'fort', 'guns'}),
    ],
    stages: const [
      Stage('fort', [Goal('fort', Not(HeldPlace(19, 5, side: 'fort')))]),
      Stage('guns', [Goal('guns', Units(types: {UnitType.cannon}, min: 2, area: Area(16, 4, 22, 7)))]),
      Stage('landing', [Goal('landing', GroupBeaten('landing'))]),
    ],
    triggers: const [
      // The boats put the landing ashore on the coast below the hill.
      Trigger('ashore', Not(HeldPlace(19, 5, side: 'fort')), [
        Spawn('landing', [
          (UnitType.musketeer, 8, 18), (UnitType.musketeer, 9, 18), (UnitType.musketeer, 10, 18), (UnitType.musketeer, 11, 18), (UnitType.musketeer, 12, 18), (UnitType.musketeer, 13, 18), (UnitType.musketeer, 14, 18), (UnitType.musketeer, 15, 18), (UnitType.musketeer, 16, 18), (UnitType.musketeer, 17, 18), (UnitType.musketeer, 17, 17),
          (UnitType.dragoon, 9, 17), (UnitType.dragoon, 10, 17), (UnitType.dragoon, 11, 17), (UnitType.dragoon, 12, 17), (UnitType.dragoon, 13, 17), (UnitType.dragoon, 14, 17),
        ], tag: 'landing'),
      ], warning: 2),
      // Shot at from below, the garrison comes out of its fort.
      Trigger('fortStruck', GroupStruck({'fort'}), []),
    ],
    orders: [...sally('fort', 'fort', 'fortStruck', post: const Area(17, 5, 22, 6), near: const Area(12, 1, 26, 12), fromStart: true)],
    defeat: const [Not(Units(types: {UnitType.cannon}, min: 2))],
    roundLimit: 50,
    stars: const [Goal('keepGuns', LostAtMost(0, units: {UnitType.cannon})), Goal('fast', ByRound(38))],
    locks: powderAge,
    hints: const [Hint('fort', InStage('fort'))],
  ),
);
