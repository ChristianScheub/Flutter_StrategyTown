import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import '../ww1/kit.dart';
import 'kit.dart';

const _fort = (20, 12);

/// 1. Torch, November 1942: land at Algiers, take the harbour fort, and beat the relief column side by side with the
/// garrison that then joins.
final torch = mission(
  id: 'ike_01',
  title: 'Torch',
  rows: (Sketch(36, 24)
        ..water(7, 1, 10, 22)
        ..mountain(26, 1, 27, 8)
        ..mountain(26, 16, 27, 22))
      .rows,
  sides: [
    player([
      library(2, 12),
      unit(UnitType.commander, 3, 12, 'army'),
      ...army(UnitType.marines, 5, 6, 16, wide: 2),
      ...army(UnitType.lightTank, 6, 15, 4, wide: 1),
      for (final y in const [6, 7, 9, 11, 15]) Piece.unit(UnitType.scoutBoat, 7, y, tag: 'boat'),
      for (final y in const [13, 16]) Piece.unit(UnitType.cruiser, 7, y, tag: 'boat'),
      for (final y in const [5, 12, 18]) Piece.unit(UnitType.warship, 9, y),
      // The enemy hits harder than it used to: more men for the player.
      for (final (x, y) in const [(5, 14), (5, 15), (5, 16), (5, 17), (6, 14), (4, 14), (5, 18)]) Piece.unit(UnitType.lightTank, x, y, tag: 'army'),
    ], techs: ww2Techs, stock: stock(wood: 0, stone: 0, iron: 0, food: 8000)),
    // The garrison of the town and its fort.
    directed('vichy', 'Vichy garrison', [
      fortress(_fort.$1, _fort.$2),
      ...block(UnitType.soldierTroop, 17, 8, 8, wide: 2, tag: 'garrison'), ...block(UnitType.soldierTroop, 18, 15, 6, wide: 2, tag: 'garrison'),
      for (final y in const [10, 14]) Piece.unit(UnitType.machineGunTeam, 16, y, tag: 'garrison'),
      Piece.unit(UnitType.antiTankGun, 19, 11, tag: 'garrison'), Piece.unit(UnitType.antiTankGun, 19, 13, tag: 'garrison'),
    ], techs: ww2Techs, otherwise: const Stand()),
    // The column attacks as soon as it is there.
    directed('axis', 'Relief column', const [], techs: ww2Techs, quietRounds: 0, otherwise: const Assault()),
  ],
  wars: const [War([you, 'vichy']), War([you, 'axis'])],
  objectives: Objectives(
    places: const [
      NamedPlace('fort', 20, 12, stages: {'harbour'}),
    ],
    stages: [
      Stage('harbour', [Goal('harbour', Not(HeldPlace(_fort.$1, _fort.$2, side: 'vichy')))]),
      Stage('road', const [Goal('road', GroupBeaten('relief'))], triggers: [
        const Trigger('darlan', InStage('road'), [ChangeSide('vichy')]),
        Trigger('relief', const InStage('road'), [
          Spawn('axis', [
            ...wave(UnitType.motorizedInfantry, 33, 9, 12, wide: 2), ...wave(UnitType.tank, 32, 10, 3, wide: 1),
            ...wave(UnitType.antiTankGun, 32, 9, 1),
          ], tag: 'relief'),
        ], warning: 2),
      ]),
    ],
    // Shot at, the garrison does not sit still; after Darlan's deal it holds its ground again.
    orders: const [Order('vichy', Assault(), when: AllOf([Not(Fired('darlan')), GroupStruck({'garrison'})]))],
    defeat: const [Not(Units(min: 10)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 55,
    stars: const [Goal('army', LostAtMost(11, units: [UnitType.marines, UnitType.lightTank])), Goal('fast', ByRound(32))],
    locks: ww2Locks,
    hints: const [Hint('fleet', InStage('harbour'))],
  ),
);
