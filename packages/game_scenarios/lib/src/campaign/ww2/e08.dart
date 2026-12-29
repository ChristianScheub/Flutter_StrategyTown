import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import '../ww1/kit.dart';
import 'kit.dart';

const _tower = Area(3, 9, 6, 14);
const _coastGun = (35, 12);

/// 8. The decision, 5 June 1944: give the order early or wait for more ships, then clear the lane and take the coast
/// battery.
final decision = mission(
  id: 'ike_08',
  title: 'The Decision',
  rows: (Sketch(42, 24)
        ..water(8, 1, 33, 22)
        ..grass(20, 6, 21, 7)
        ..grass(20, 16, 21, 17))
      .rows,
  sides: [
    player([
      library(2, 12), Piece.building(BuildingType.airfield, 6, 5, level: 6), Piece.building(BuildingType.harbour, 7, 12),
      tower(5, 12),
      unit(UnitType.commander, 2, 16, 'commander'),
      for (final y in const [4, 8, 11, 14, 18]) Piece.unit(UnitType.warship, 9, y, tag: 'fleet'),
      for (final x in const [10, 11]) for (final y in const [6, 10, 15, 19]) Piece.unit(UnitType.destroyer, x, y, tag: 'fleet'),
      Piece.unit(UnitType.scoutBoat, 8, 9, tag: 'fleet'), Piece.unit(UnitType.scoutBoat, 8, 15, tag: 'fleet'),
      Piece.unit(UnitType.fighter, 6, 5), Piece.unit(UnitType.fighter, 6, 4), Piece.unit(UnitType.fighter, 5, 5), Piece.unit(UnitType.fighter, 7, 5),
    ], techs: ww2Techs, stock: stock(wood: 0, stone: 0, iron: 0, food: 9000)),
    // The boats attack as soon as they are there.
    directed('boats', 'Channel boats', const [], techs: ww2Techs, quietRounds: 0, otherwise: const Assault()),
    // The battery stays at the coast.
    directed('battery', 'Coast battery', [
      fortress(_coastGun.$1, _coastGun.$2),
      for (final y in const [8, 10, 14, 16]) Piece.unit(UnitType.howitzer, 36, y, tag: 'guns'),
      for (final y in const [7, 9, 15, 17]) Piece.unit(UnitType.machineGunTeam, 35, y, tag: 'guns'),
      for (final y in const [11, 13]) Piece.unit(UnitType.mobileFlak, 36, y, tag: 'guns'),
    ], techs: ww2Techs, otherwise: const Stand()),
  ],
  wars: warWith(['boats', 'battery']),
  objectives: Objectives(
    places: const [
      NamedPlace('signal_tower', 5, 12, stages: {'order'}),
      NamedPlace('coast_battery', 35, 12, stages: {'lane'}),
    ],
    stages: [
      const Stage('order', [Goal('order', GroupIn({'commander'}, _tower))]),
      Stage('lane', [
        const Goal('lane', AllOf([GroupBeaten('wave1'), GroupBeaten('subs')])),
        Goal('coast', Not(HeldPlace(_coastGun.$1, _coastGun.$2, side: 'battery'))),
      ]),
    ],
    triggers: [
      // Ordered before round 12 the fleet sails at once against few boats; ordered later the battleships and bombers
      // are there, and more boats come. The submarines come either way.
      const Trigger('early', AllOf([InStage('lane'), Not(RoundReached(12))]), []),
      const Trigger('late', AllOf([InStage('lane'), RoundReached(12), Not(Fired('early'))]), []),
      Trigger('subs', const AnyOf([Fired('early'), Fired('late')]), [
        Spawn('boats', wave(UnitType.submarine, 12, 1, 6, wide: 6), tag: 'subs'),
      ], warning: 2),
      Trigger('earlyBoats', const Fired('early'), [
        Spawn('boats', [...wave(UnitType.warship, 18, 1, 4), ...wave(UnitType.warship, 26, 1, 4)], tag: 'wave1'),
      ], warning: 2),
      Trigger('lateBoats', const Fired('late'), [
        const Spawn('you', [(UnitType.galleon, 10, 1), (UnitType.galleon, 10, 22)], tag: 'fleet'),
        // Bombers are no ships: they do not count for the fleet.
        const Spawn('you', [(UnitType.bomber, 1, 4), (UnitType.bomber, 1, 5), (UnitType.bomber, 1, 6)], tag: 'wing'),
        Spawn('boats', [...wave(UnitType.warship, 18, 1, 4), ...wave(UnitType.warship, 26, 1, 4), ...wave(UnitType.warship, 22, 22, 4)], tag: 'wave1'),
      ], warning: 2),
    ],
    orders: const [
      Order('battery', Assault(), when: GroupStruck({'guns'})),
    ],
    defeat: const [Not(GroupLeft({'fleet'}, min: 5)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 60,
    stars: const [Goal('destroyers', LostAtMost(0, units: [UnitType.destroyer])), Goal('fast', ByRound(24))],
    locks: ww2Locks,
    hints: const [Hint('tower', InStage('order'))],
  ),
);
