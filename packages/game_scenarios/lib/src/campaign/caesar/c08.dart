import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'life_kit.dart';

/// Alexandria, 48 BC: sink the fleet, take the lighthouse, keep the palace until the relief comes.
final caesarAlexandria = mission(
  id: 'caesar_08',
  title: 'Alexandria',
  rows: (Sketch(34, 24)
        ..water(1, 1, 32, 7)
        ..grass(20, 3, 24, 5)
        ..grass(22, 6, 22, 7)
        ..food(3, 14, 5, 16)
        ..forest(28, 20, 31, 22))
      .rows,
  sides: [
    player([
      city(10, 13, level: 3), library(9, 13), farm(3, 14), farm(4, 14), farm(5, 14), harbour(10, 8),
      wall(8, 10), wall(9, 10), wall(10, 10), wall(12, 10), wall(13, 10), wall(14, 10), wall(14, 11), wall(14, 13), wall(14, 14),
      wall(14, 15), wall(8, 16), wall(9, 16), wall(10, 16), wall(11, 16), wall(12, 16), wall(13, 16), wall(14, 16),
      unit(UnitType.commander, 10, 12), ...block(UnitType.legionary, 12, 11, 5), ...block(UnitType.legionary, 13, 11, 5),
      ...block(UnitType.archer, 11, 12, 3),
      unit(UnitType.galley, 8, 5), unit(UnitType.galley, 9, 5), unit(UnitType.galley, 10, 5),
    ], techs: {...romanTechs, 'sawmilling', 'seafaring', 'quarrying', 'masonry'}.difference({'writing', 'mathematics', 'archery', 'horseback_riding'}), stock: stock(wood: 700, stone: 400, iron: 200, food: 3400)),
    // The lighthouse has its garrison, and the fleet keeps its water: free, it is not sunk and the model solution is lost.
    directed('fleet', 'Egyptian fleet', [
      unit(UnitType.galley, 14, 3, 'fleet'), unit(UnitType.galley, 15, 3, 'fleet'), unit(UnitType.galley, 16, 4, 'fleet'), unit(UnitType.galley, 17, 4, 'fleet'),
      tower(22, 4), ...block(UnitType.soldierTroop, 23, 5, 2, width: 2, tag: 'light'),
    ]),
    // Every wave attacks as soon as it is there.
    directed('ptolemy', 'Army of Ptolemy', [], quietRounds: 0, otherwise: const Assault()),
    // The relief goes for Ptolemy's men as soon as it is there.
    directed('mithridates', 'Mithridates', [], quietRounds: 0, otherwise: const Assault()),
  ],
  wars: const [War([you, 'fleet']), War([you, 'ptolemy']), War(['mithridates', 'ptolemy'])],
  alliances: const [Alliance(['fleet', 'ptolemy']), Alliance([you, 'mithridates'])],
  objectives: Objectives(
    places: const [
      NamedPlace('lighthouse', 22, 4, stages: {'light'}),
      NamedPlace('palace', 10, 13),
    ],
    stages: const [
      Stage('sea', [Goal('fleet', GroupBeaten('fleet'))]),
      Stage('light', [Goal('light', Not(HeldPlace(22, 4, side: 'fleet')))]),
      Stage('wait', [Goal('palace', AllOf([RoundReached(26), GroupBroken({'wave'}, fewerThan: 4)]))]),
    ],
    triggers: [
      Trigger('wave1', const RoundReached(3), const [
        Spawn('ptolemy', [(UnitType.soldierTroop, 31, 12), (UnitType.soldierTroop, 31, 13), (UnitType.soldierTroop, 31, 14), (UnitType.soldierTroop, 32, 12),
          (UnitType.soldierTroop, 32, 13), (UnitType.soldierTroop, 32, 14), (UnitType.archer, 32, 15), (UnitType.archer, 32, 16)], tag: 'wave'),
      ], warning: 2),
      Trigger('wave2', const RoundReached(10), const [
        Spawn('ptolemy', [(UnitType.soldierTroop, 12, 22), (UnitType.soldierTroop, 13, 22), (UnitType.soldierTroop, 14, 22), (UnitType.soldierTroop, 15, 22),
          (UnitType.soldierTroop, 16, 22), (UnitType.soldierTroop, 17, 22), (UnitType.archer, 18, 22), (UnitType.archer, 19, 22)], tag: 'wave'),
      ], warning: 2),
      Trigger('wave3', const RoundReached(17), const [
        Spawn('ptolemy', [(UnitType.soldierTroop, 31, 10), (UnitType.soldierTroop, 31, 11), (UnitType.soldierTroop, 31, 18), (UnitType.soldierTroop, 31, 19),
          (UnitType.soldierTroop, 32, 10), (UnitType.soldierTroop, 32, 11), (UnitType.archer, 32, 18), (UnitType.archer, 32, 19)], tag: 'wave'),
      ], warning: 2),
      Trigger('relief', const RoundReached(22), const [
        Spawn('mithridates', [(UnitType.legionary, 30, 21), (UnitType.legionary, 29, 21), (UnitType.legionary, 28, 21), (UnitType.legionary, 27, 21),
          (UnitType.legionary, 26, 21), (UnitType.legionary, 25, 21), (UnitType.legionary, 24, 21), (UnitType.legionary, 23, 21),
          (UnitType.rider, 30, 22), (UnitType.rider, 29, 22), (UnitType.rider, 28, 22), (UnitType.rider, 27, 22), (UnitType.rider, 26, 22), (UnitType.rider, 25, 22)], tag: 'relief'),
      ], warning: 2),
    ],
    orders: [
      // The ships keep their station. The guard has no shooters: it comes down the causeway to who shoots from the shore.
      garrison('fleet', const Area(14, 3, 17, 4), groups: {'fleet'}, leash: 2),
      garrison('fleet', const Area(22, 4, 24, 5), groups: {'light'}, leash: 3),
    ],
    defeat: const [Not(HeldPlace(10, 13)), commanderLost],
    roundLimit: 70,
    stars: const [Goal('ships', LostAtMost(0, units: {UnitType.galley})), Goal('walls', LostAtMost(0, buildings: {BuildingType.wall}))],
    locks: antiquity,
    hints: const [Hint('sea', InStage('sea'))],
  ),
);
