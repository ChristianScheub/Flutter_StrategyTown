import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'kit.dart';

/// Their airfield, behind the spearhead.
const _airfield = (36, 7);

/// The crossing their spearhead came over.
const _crossing = Area(27, 12, 31, 16);

/// 9. Out of the forest, 18 July 1918: strike the flank of their spearhead with tanks, take the airfield, cut the
/// crossing behind them and destroy what is trapped.
final forest = mission(
  id: 'foch_09',
  title: 'Out of the Forest',
  rows: (Sketch(42, 28)
        ..water(30, 1, 30, 26)
        ..grass(30, 14)
        ..forest(2, 2, 12, 12)
        ..forest(2, 16, 8, 25))
      .rows,
  sides: [
    player([
      library(2, 14),
      unit(UnitType.commander, 4, 14, 'army'),
      ...army(UnitType.tank, 10, 5, 6, wide: 2),
      ...army(UnitType.soldierTroop, 6, 5, 24, wide: 3),
      ...army(UnitType.machineGunTeam, 9, 11, 4, wide: 1),
      ...army(UnitType.cannon, 4, 16, 5, wide: 1),
      ...army(UnitType.dragoon, 7, 17, 3, wide: 1),
      // The enemy hits harder than it used to: more men for the player.
      for (final (x, y) in const [(3, 15), (3, 16), (3, 17), (3, 18), (3, 19)]) Piece.unit(UnitType.cannon, x, y, tag: 'army'),
      for (final (x, y) in const [(6, 16), (6, 17)]) Piece.unit(UnitType.dragoon, x, y, tag: 'army'),
    ], techs: ww1Techs, stock: stock(wood: 0, stone: 0, iron: 0, food: 9000)),
    // They hold their ground.
    directed('corps', 'British and Italians', [
      house(13, 23), ...block(UnitType.soldierTroop, 14, 22, 14, wide: 7), ...block(UnitType.machineGunTeam, 14, 25, 2),
    ], techs: ww1Techs, quietRounds: 0, otherwise: const Stand()),
    // The spearhead moves by its orders only.
    directed('spear', 'Spearhead', [
      ...block(UnitType.soldierTroop, 20, 6, 28, wide: 4, tag: 'spear'),
      ...block(UnitType.machineGunTeam, 24, 8, 4, wide: 1, tag: 'spear'),
      ...block(UnitType.cannon, 25, 16, 3, wide: 1, tag: 'spear'),
    ], techs: ww1Techs, otherwise: const Stand()),
    // The guard of the airfield.
    directed('field', 'Airfield guard', [
      Piece.building(BuildingType.airfield, _airfield.$1, _airfield.$2),
      ...block(UnitType.soldierTroop, 34, 6, 8, wide: 2, tag: 'field'),
      ...block(UnitType.machineGunTeam, 38, 6, 3, wide: 1, tag: 'field'),
      Piece.unit(UnitType.howitzer, 38, 10, tag: 'field'), Piece.unit(UnitType.howitzer, 38, 11, tag: 'field'),
    ], techs: ww1Techs, otherwise: const Stand()),
    // The relief attacks as soon as it is there.
    directed('relief', 'Relief', const [], techs: ww1Techs, quietRounds: 0, otherwise: const Assault()),
  ],
  wars: const [
    War([you, 'spear']), War([you, 'field']), War([you, 'relief']), War(['corps', 'spear']), War(['corps', 'field']),
    War(['corps', 'relief']),
  ],
  alliances: const [Alliance([you, 'corps']), Alliance(['spear', 'field', 'relief'])],
  objectives: Objectives(
    places: const [
      NamedPlace('airfield', 36, 7, stages: {'flank'}),
      NamedPlace('crossing', 30, 14, stages: {'cut'}),
    ],
    stages: [
      Stage('flank', [Goal('flank', Not(HeldPlace(_airfield.$1, _airfield.$2, side: 'field')))]),
      // The relief sets out when the army turns for the crossing, so it comes into the fight for the trap.
      Stage('cut', const [Goal('cut', GroupIn({'army'}, _crossing, min: 6))], triggers: [
        Trigger('relief', const InStage('cut'), warning: 2, [
          Spawn('relief', [
            ...wave(UnitType.soldierTroop, 39, 16, 22, wide: 2), ...wave(UnitType.dragoon, 37, 26, 4),
            ...wave(UnitType.cannon, 39, 24, 2, wide: 2),
          ], tag: 'relief'),
        ]),
      ]),
      // The relief is part of the act, however early the spearhead was beaten.
      const Stage('trapped', [Goal('trapped', GroupBeaten('spear')), Goal('relief', GroupBeaten('relief'))]),
    ],
    // A late raid from the western edge, on the commander's side.
    triggers: [Trigger('raid', const RoundReached(30), warning: 2, [Spawn('relief', wave(UnitType.dragoon, 1, 1, 3, wide: 1), tag: 'raid')])],
    orders: [
      Order('spear', const Assault(), when: gunsAlone('spear', const Area(12, 1, 40, 26))),
      Order('field', const Assault(), when: gunsAlone('field', const Area(27, 1, 40, 26))),
      const Order('corps', Hold(Area(13, 21, 22, 26))),
      const Order('spear', Advance(_crossing), when: InStage('trapped')),
      const Order('spear', Advance(Area(16, 19, 21, 24))),
    ],
    defeat: const [Not(GroupLeft({'army'}, min: 12)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 65,
    stars: const [Goal('tanks', LostAtMost(2, units: [UnitType.tank])), Goal('fast', ByRound(56))],
    locks: ww1Locks,
    hints: const [Hint('tanks', InStage('flank'))],
  ),
);
