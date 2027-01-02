import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'kit.dart';

/// The pillboxes on the ridge.
const _pillboxes = [(29, 6), (29, 12), (29, 18)];

/// 5. Vimy Ridge, May 1915: silence the battery behind the ridge, take the pillboxes, and beat the reserves that
/// come in by rail.
final vimy = mission(
  id: 'foch_05',
  title: 'Vimy Ridge',
  fogOfWar: true,
  rows: (Sketch(44, 28)
        ..mountain(27, 1, 27, 26)
        ..grass(27, 7, 27, 9)
        ..grass(27, 14, 27, 16)
        ..grass(27, 21, 27, 23)
        ..forest(20, 22, 26, 26)
        ..forest(28, 23, 34, 26))
      .rows,
  sides: [
    player([
      library(3, 14), Piece.building(BuildingType.airfield, 15, 18),
      unit(UnitType.commander, 8, 14, 'army'),
      Piece.unit(UnitType.airship, 15, 18, tag: 'airship'),
      ...army(UnitType.soldierTroop, 14, 7, 20, wide: 2),
      ...army(UnitType.cannon, 12, 9, 6, wide: 1),
      ...army(UnitType.howitzer, 10, 11, 3, wide: 1),
      ...army(UnitType.dragoon, 12, 20, 2, wide: 2),
    ], techs: ww1Techs, stock: stock(wood: 0, stone: 0, iron: 0, food: 7000)),
    // Dug in: the pillboxes, the wire and the machine guns stay where they are and fire from there. One known gap: a
    // howitzer behind the ridge shells a pillbox without an answer. Guards who come out for it were tried (the machine
    // guns, the whole line, more men, up to 6 more units for the player): the model play then lost on Medium.
    directed('line', 'Line', [
      for (final (x, y) in _pillboxes) tower(x, y),
      ...wallLine(25, 6, 18, gaps: {8, 12, 15}),
      for (final y in const [8, 11, 17]) Piece.unit(UnitType.machineGunTeam, 28, y, tag: 'line'),
      ...block(UnitType.soldierTroop, 30, 7, 6, wide: 1, tag: 'line'), ...block(UnitType.soldierTroop, 31, 14, 6, wide: 1, tag: 'line'),
    ], techs: ww1Techs, otherwise: const Stand()),
    // The guns behind the ridge fire from where they stand and neither come forward nor get away.
    directed('battery', 'Battery', [
      for (final y in const [8, 14, 19]) Piece.unit(UnitType.howitzer, 34, y, tag: 'battery'),
      ...block(UnitType.soldierTroop, 33, 12, 2, wide: 1, tag: 'guard'),
    ], techs: ww1Techs, otherwise: const Stand()),
    // What comes by rail or round through the woods attacks as soon as it is there.
    directed('reserve', 'Reserve', [house(41, 3)], techs: ww1Techs, quietRounds: 0, otherwise: const Assault()),
  ],
  wars: warWith(['line', 'battery', 'reserve']),
  objectives: Objectives(
    places: const [
      NamedPlace('battery', 34, 14, stages: {'guns'}, hidden: true),
      NamedPlace('pillbox_north', 29, 6, stages: {'line'}),
      NamedPlace('pillbox_middle', 29, 12, stages: {'line'}),
      NamedPlace('pillbox_south', 29, 18, stages: {'line'}),
      NamedPlace('airfield', 15, 18, stages: {'guns'}),
    ],
    stages: [
      const Stage('guns', [Goal('guns', GroupBeaten('battery'))]),
      Stage('line', [Goal('line', AllOf([for (final (x, y) in _pillboxes) Not(HeldPlace(x, y, side: 'line'))]))]),
      const Stage('rail', [Goal('rail', GroupBeaten('rail'))]),
    ],
    triggers: [
      // The second pillbox brings the reserves in by rail, to this side of the ridge: into the flank and the back.
      Trigger('train', const AllOf([Not(Buildings(BuildingType.defensiveTower, min: 2, side: 'line'))]), warning: 2, [
        Spawn('reserve', [...wave(UnitType.soldierTroop, 16, 1, 10, wide: 6), ...wave(UnitType.dragoon, 16, 3, 3, wide: 6)], tag: 'rail'),
      ]),
      // The reserves do not all come by rail: horse slips round through the southern woods.
      Trigger('raid', const RoundReached(18), warning: 2, [Spawn('reserve', [...wave(UnitType.dragoon, 1, 26, 6, wide: 6), ...wave(UnitType.dragoon, 1, 25, 6, wide: 6)], tag: 'raid')]),
    ],
    orders: [
      Order('line', const Assault(), when: gunsAlone('line', const Area(18, 1, 42, 26))),
      // The two men with the battery meet whoever comes near it; 3 tiles, as far as the howitzers outrange them.
      garrison('battery', const Area(33, 12, 34, 13), groups: {'guard'}, leash: 3),
    ],
    defeat: const [Not(GroupLeft({'army'}, min: 12)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 65,
    stars: const [
      Goal('army', LostAtMost(12, units: [UnitType.soldierTroop, UnitType.cannon, UnitType.howitzer, UnitType.dragoon])),
      Goal('fast', ByRound(34)),
    ],
    locks: ww1Locks,
    hints: const [Hint('airship', InStage('guns'))],
  ),
);
