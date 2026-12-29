import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import '../ww1/kit.dart';
import 'kit.dart';

/// Where the supply ships are through the strait: its far end, from shore to shore.
const _through = Area(31, 4, 34, 19);

/// 7. The strait: take out the batteries from the air, and bring the supply ships through while a second fleet comes
/// out against them.
final strait = mission(
  id: 'varga_07',
  title: 'The Strait',
  rows: (Sketch(36, 24)
        ..water(7, 4, 34, 19))
      .rows,
  sides: [
    player([
      library(2, 12), airbase(3, 12), airbase(6, 3), airbase(6, 20),
      unit(UnitType.commander, 2, 14, 'commander'),
      Piece.unit(UnitType.carrier, 8, 12),
      for (final y in const [8, 10, 14, 16]) Piece.unit(UnitType.destroyer, 10, y),
      Piece.unit(UnitType.warship, 11, 9), Piece.unit(UnitType.warship, 11, 15),
      Piece.unit(UnitType.stealthFighter, 3, 10), Piece.unit(UnitType.stealthFighter, 3, 9), Piece.unit(UnitType.stealthFighter, 4, 9),
      Piece.unit(UnitType.stealthBomber, 3, 14), Piece.unit(UnitType.stealthBomber, 4, 14),
      Piece.unit(UnitType.awacs, 4, 12),
      Piece.unit(UnitType.attackHelicopter, 3, 16), Piece.unit(UnitType.attackHelicopter, 4, 16), Piece.unit(UnitType.attackHelicopter, 3, 17),
      for (final y in const [10, 11, 13, 14]) Piece.unit(UnitType.fishingBoat, 7, y, tag: 'supply'),
    ], techs: modernTechs, stock: stock(wood: 0, stone: 0, iron: 0, food: 6000)),
    // Attacks as soon as it is there.
    directed('boats', 'Drone boats', const [], techs: modernTechs, quietRounds: 0, otherwise: const Assault()),
    // Holds its place; whatever moves has an order.
    directed('batteries', 'Coastal batteries', [
      for (final (x, y) in const [(13, 2), (14, 2), (15, 3), (14, 3)]) Piece.unit(UnitType.howitzer, x, y, tag: 'north'),
      Piece.unit(UnitType.mobileFlak, 12, 2, tag: 'north'), Piece.unit(UnitType.mobileFlak, 16, 3, tag: 'north'),
      for (final (x, y) in const [(16, 21), (17, 21), (18, 20), (17, 20)]) Piece.unit(UnitType.howitzer, x, y, tag: 'south'),
      Piece.unit(UnitType.mobileFlak, 15, 21, tag: 'south'), Piece.unit(UnitType.mobileFlak, 19, 20, tag: 'south'),
    ], techs: modernTechs, otherwise: const Stand()),
    // Attacks as soon as it is there.
    directed('second', 'Second fleet', const [], techs: modernTechs, quietRounds: 0, otherwise: const Assault()),
  ],
  wars: warWith(['boats', 'batteries', 'second']),
  objectives: Objectives(
    places: const [
      NamedPlace('battery_north', 14, 2, stages: {'batteries'}),
      NamedPlace('battery_south', 17, 20, stages: {'batteries'}),
      NamedPlace('strait_exit', 32, 11, stages: {'ships'}),
    ],
    stages: const [
      Stage('batteries', [Goal('batteries', AllOf([GroupBeaten('north'), GroupBeaten('south')]))]),
      Stage('ships', [Goal('ships', AllOf([GroupIn({'supply'}, _through, min: 3), GroupBeaten('second')]))]),
    ],
    triggers: [
      // The drone boats come in from the far end of the strait.
      Trigger('boats', const RoundReached(1), [
        Spawn('boats', [...wave(UnitType.seaDrone, 34, 5, 4, wide: 1), ...wave(UnitType.seaDrone, 34, 16, 4, wide: 1)], tag: 'droneBoats'),
      ], warning: 2),
      // The second fleet comes in from the open sea.
      Trigger('behind', const AnyOf([GroupBeaten('north'), GroupBeaten('south')]), [
        Spawn('second', [...wave(UnitType.warship, 34, 5, 2, wide: 1), ...wave(UnitType.submarine, 34, 17, 1)], tag: 'second'),
      ], warning: 2),
    ],
    named: {'supply'},
    defeat: const [Not(GroupLeft({'supply'}, min: 3)), Not(Units(types: {UnitType.carrier})), Not(Units(types: {UnitType.commander}))],
    roundLimit: 55,
    stars: const [Goal('supply', GroupLeft({'supply'}, min: 4)), Goal('destroyers', LostAtMost(3, units: [UnitType.destroyer]))],
    locks: modernLocks,
    hints: const [Hint('air', InStage('batteries'))],
  ),
);
