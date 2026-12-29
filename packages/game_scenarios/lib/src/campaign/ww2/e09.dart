import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import '../ww1/kit.dart';
import 'kit.dart';

const _towers = [(19, 9), (19, 15)];

/// Beside the two towers.
const _atTowers = Area(18, 9, 20, 15);

/// So many of the troops from the sea must reach the towers.
const _enough = 4;

/// A tower of the pair stands nowhere any more: neither theirs nor yours.
Condition _wrecked((int, int) at) =>
    AllOf([for (final side in const [null, 'division', 'panzer', 'sea']) Not(HeldPlace(at.$1, at.$2, side: side))]);

/// 9. The night before, 5-6 June 1944: drop behind the coast, take the two towers at the crossing and the causeway and
/// hold them until the troops from the sea arrive.
final nightDrop = mission(
  id: 'ike_09',
  title: 'The Night Before',
  fogOfWar: true,
  rows: (Sketch(36, 24)
        ..water(9, 1, 14, 22)
        ..water(19, 10, 19, 14)
        ..grass(19, 12))
      .rows,
  sides: [
    player([
      // As near the coast as it gets: from here a jump reaches the towers. Nobody jumps onto land unseen: the scout plane
      // looks first.
      library(2, 12), Piece.building(BuildingType.airfield, 8, 12, level: 4),
      for (final y in const [11, 12, 13, 14]) Piece.unit(UnitType.transportPlane, 8, y, tag: 'planes'),
      Piece.unit(UnitType.scoutPlane, 8, 15),
      ...army(UnitType.paratrooper, 6, 3, 16, wide: 2),
      Piece.unit(UnitType.bomber, 6, 14), Piece.unit(UnitType.bomber, 6, 15), Piece.unit(UnitType.bomber, 6, 16),
      Piece.unit(UnitType.fighter, 6, 17), Piece.unit(UnitType.fighter, 6, 18),
    ], techs: ww2Techs, stock: stock(wood: 0, stone: 0, iron: 0, food: 6000)),
    // They march to the towers by their order.
    directed('sea', 'Seaborne troops', const [], techs: ww2Techs, quietRounds: 0, otherwise: const Stand()),
    // The guards of the towers; they go out only by their orders.
    directed('division', 'Coastal division', [
      // Strong towers: a few bombs do not fell them.
      for (final (x, y) in _towers) Piece.building(BuildingType.defensiveTower, x, y, level: 4),
      ...block(UnitType.soldierTroop, 22, 7, 4, wide: 1, tag: 'north'), ...block(UnitType.soldierTroop, 22, 14, 4, wide: 1, tag: 'south'),
      ...block(UnitType.soldierTroop, 25, 6, 3, wide: 1, tag: 'north'), ...block(UnitType.soldierTroop, 25, 16, 3, wide: 1, tag: 'south'),
      for (final (x, y) in const [(20, 7), (24, 9)]) Piece.unit(UnitType.machineGunTeam, x, y, tag: 'north'),
      for (final (x, y) in const [(20, 17), (24, 15)]) Piece.unit(UnitType.machineGunTeam, x, y, tag: 'south'),
      for (final y in const [8, 10]) Piece.unit(UnitType.antiTankGun, 26, y, tag: 'north'),
      for (final y in const [14, 16]) Piece.unit(UnitType.antiTankGun, 26, y, tag: 'south'),
    ], techs: ww2Techs, otherwise: const Stand()),
    // The reserve attacks as soon as it is there.
    directed('panzer', 'Panzer reserve', const [], techs: ww2Techs, quietRounds: 0, otherwise: const Assault()),
  ],
  wars: const [War([you, 'division']), War([you, 'panzer']), War(['sea', 'panzer']), War(['sea', 'division'])],
  alliances: const [Alliance([you, 'sea'])],
  objectives: Objectives(
    places: const [
      NamedPlace('tower_north', 19, 9, stages: {'take', 'relief'}),
      NamedPlace('tower_south', 19, 15, stages: {'take', 'relief'}),
    ],
    stages: [
      Stage('take', [Goal('take', AllOf([for (final (x, y) in _towers) HeldPlace(x, y)]))]),
      Stage('relief', [
        Goal('relief', AllOf([const GroupIn({'sea'}, _atTowers, min: _enough), for (final (x, y) in _towers) HeldPlace(x, y)])),
      ], triggers: [
        Trigger('panzer', const InStage('relief'), [
          Spawn('panzer', [...wave(UnitType.motorizedInfantry, 33, 8, 8, wide: 1), ...wave(UnitType.tank, 34, 8, 8, wide: 1)], tag: 'reserve'),
        ], warning: 2),
      ]),
    ],
    triggers: const [
      // The troops from the sea need some rounds after the towers are taken: until then the paratroopers hold them alone
      // against the tanks, which come first.
      Trigger('sea', AllOf([InStage('relief'), StageAge(2)]), [
        Spawn('sea', [
          (UnitType.motorizedInfantry, 15, 1), (UnitType.motorizedInfantry, 16, 1), (UnitType.motorizedInfantry, 17, 1),
          (UnitType.motorizedInfantry, 18, 1), (UnitType.motorizedInfantry, 15, 2), (UnitType.motorizedInfantry, 16, 2),
          (UnitType.motorizedInfantry, 15, 22), (UnitType.motorizedInfantry, 16, 22), (UnitType.motorizedInfantry, 15, 21),
          (UnitType.motorizedInfantry, 16, 21),
          (UnitType.tank, 19, 1), (UnitType.tank, 20, 1), (UnitType.tank, 17, 22), (UnitType.tank, 18, 22),
        ], tag: 'sea'),
      ], warning: 2),
    ],
    orders: const [
      // Only while the towers are still theirs to defend: afterwards the guards stay back.
      Order('division', Assault(), groups: {'north'}, when: AllOf([InStage('take'), GroupStruck({'north'})])),
      Order('division', Assault(), groups: {'south'}, when: AllOf([InStage('take'), GroupStruck({'south'})])),
      // They stay once they are there: advancing, they fought their way past the towers and were never counted.
      Order('sea', Hold(_atTowers)),
    ],
    defeat: [
      const Not(Units(types: {UnitType.paratrooper}, min: 6)),
      AnyOf([_wrecked(_towers[0]), _wrecked(_towers[1])]),
      const AllOf([Fired('sea'), Not(GroupLeft({'sea'}, min: _enough))]),
    ],
    roundLimit: 50,
    stars: const [Goal('paras', LostAtMost(7, units: [UnitType.paratrooper])), Goal('fast', ByRound(26))],
    locks: ww2Locks,
    hints: const [Hint('planes', InStage('take'))],
  ),
);
