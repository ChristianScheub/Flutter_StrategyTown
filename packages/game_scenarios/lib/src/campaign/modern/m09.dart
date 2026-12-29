import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import '../ww1/kit.dart';
import 'kit.dart';

const _harbour = (30, 12);

/// 9. The task force: rebuild the air wing while the city is attacked and the militia turns, then take their harbour.
final taskForce = mission(
  id: 'varga_09',
  title: 'The Task Force',
  rows: (Sketch(36, 24)
        ..water(12, 1, 24, 22)
        ..food(2, 8, 3, 15))
      .rows,
  sides: [
    player([
      city(5, 12, level: 4), library(4, 12), barracks(5, 10), airbase(8, 12), Piece.building(BuildingType.harbour, 11, 16),
      farm(2, 9), farm(2, 11), farm(2, 13), farm(2, 14),
      unit(UnitType.commander, 6, 12, 'commander'),
      Piece.unit(UnitType.carrier, 12, 2),
      for (final y in const [8, 14, 18]) Piece.unit(UnitType.destroyer, 14, y),
      Piece.unit(UnitType.stealthFighter, 8, 12), Piece.unit(UnitType.stealthFighter, 8, 11), Piece.unit(UnitType.stealthFighter, 8, 13),
      ...army(UnitType.marines, 8, 4, 10, wide: 2),
      Piece.unit(UnitType.samLauncher, 7, 9), Piece.unit(UnitType.samLauncher, 7, 15), Piece.unit(UnitType.samLauncher, 9, 10), Piece.unit(UnitType.samLauncher, 9, 14),
      ...army(UnitType.mainBattleTank, 6, 17, 4, wide: 2),
      for (final y in const [15, 17, 19]) Piece.unit(UnitType.cruiser, 12, y, tag: 'boat'),
    ], techs: modernTechs, stock: stock(wood: 900, stone: 600, iron: 1500, food: 14000)),
    // An ally: it keeps to its orders.
    directed('militia', 'Harbour militia', [...block(UnitType.motorizedInfantry, 9, 18, 7, wide: 2)], techs: modernTechs, quietRounds: 0, otherwise: const Stand()),
    // Holds its place; whatever moves has an order.
    directed('base', 'League base', [
      Piece.building(BuildingType.harbour, _harbour.$1 - 5, _harbour.$2),
      for (final y in const [10, 12, 14]) Piece.unit(UnitType.warship, 23, y, tag: 'baseShips'),
      ...block(UnitType.samLauncher, 28, 9, 3, wide: 1, tag: 'baseGuard'), ...block(UnitType.mobileFlak, 28, 14, 2, wide: 1, tag: 'baseGuard'),
      ...block(UnitType.motorizedInfantry, 27, 9, 8, wide: 1, tag: 'baseGuard'),
    ], techs: modernTechs, otherwise: const Stand()),
    // Attacks as soon as it is there.
    directed('fleet', 'League fleet', const [], techs: modernTechs, quietRounds: 0, otherwise: const Assault()),
    // Attacks as soon as it is there.
    directed('landing', 'Landing force', const [], techs: modernTechs, quietRounds: 0, otherwise: const Assault()),
  ],
  wars: const [War([you, 'base']), War([you, 'fleet']), War([you, 'landing'])],
  alliances: const [Alliance([you, 'militia'])],
  objectives: Objectives(
    places: const [
      NamedPlace('their_harbour', 25, 12, stages: {'strike'}),
    ],
    stages: [
      const Stage('rebuild', [Goal('rebuild', Units(types: {UnitType.jetFighter, UnitType.stealthFighter}, min: 6))]),
      // Taking their harbour counts, and so does wrecking it.
      Stage('strike', [Goal('strike', AllOf([Not(HeldPlace(_harbour.$1 - 5, _harbour.$2, side: 'base')), const Fired('second'), const GroupBeaten('wave2')]))]),
    ],
    triggers: [
      Trigger('first', const RoundReached(4), [
        Spawn('fleet', [...wave(UnitType.warship, 22, 1, 1), ...wave(UnitType.seaDrone, 18, 1, 4)], tag: 'wave1'),
      ], warning: 2),
      const Trigger('turncoats', AnyOf([RoundReached(10), InStage('strike')]), [ChangeSide('militia', to: 'base')]),
      // Their friends land in the south, at the edge of the map.
      Trigger('landing', const AnyOf([RoundReached(8), InStage('strike')]), [
        Spawn('landing', wave(UnitType.motorizedInfantry, 1, 22, 6, wide: 6), tag: 'landers'),
      ], warning: 2),
      Trigger('second', const RoundReached(14), [
        Spawn('fleet', [...wave(UnitType.submarine, 22, 22, 1), ...wave(UnitType.seaDrone, 18, 22, 3)], tag: 'wave2'),
      ], warning: 2),
    ],
    // The base answers fire: its ships go after whoever shoots at them, and its troops, who cannot reach a ship, fall
    // back inland out of the reach of guns at sea.
    orders: const [Order('base', Assault(), groups: {'baseShips'}, when: GroupStruck({'baseShips'})), Order('base', Hold(Area(29, 8, 33, 16)), groups: {'baseGuard'}, when: GroupStruck({'baseGuard'})), Order('militia', Assault(), when: Fired('turncoats')), Order('militia', Hold(Area(8, 17, 11, 22)))],
    defeat: const [Not(HeldPlace(5, 12)), Not(Units(types: {UnitType.carrier})), Not(Units(types: {UnitType.commander}))],
    roundLimit: 70,
    stars: const [Goal('destroyers', LostAtMost(1, units: [UnitType.destroyer])), Goal('army', LostAtMost(12, units: [UnitType.marines, UnitType.mainBattleTank, UnitType.samLauncher]))],
    locks: modernLocks,
    hints: const [Hint('wing', InStage('rebuild'))],
  ),
);
