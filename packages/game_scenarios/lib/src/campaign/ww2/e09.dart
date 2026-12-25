import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import '../ww1/kit.dart';
import 'kit.dart';

const _towers = [(19, 9), (19, 15)];

/// Beside the two towers.
const _atTowers = Area(18, 9, 20, 15);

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
      library(2, 12), Piece.building(BuildingType.airfield, 7, 12, level: 4),
      for (final y in const [11, 12, 13, 14]) Piece.unit(UnitType.transportPlane, 7, y, tag: 'planes'),
      ...army(UnitType.paratrooper, 6, 3, 16, wide: 2),
      Piece.unit(UnitType.bomber, 6, 14), Piece.unit(UnitType.bomber, 6, 15), Piece.unit(UnitType.bomber, 6, 16),
      Piece.unit(UnitType.fighter, 6, 17), Piece.unit(UnitType.fighter, 6, 18),
    ], techs: ww2Techs, stock: stock(wood: 0, stone: 0, iron: 0, food: 6000)),
    scripted('sea', 'Seaborne troops', SeatRole.guard, const [], ww2Techs, enemyFood),
    scripted('division', 'Coastal division', SeatRole.guard, [
      // Strong towers: a few bombs do not fell them.
      for (final (x, y) in _towers) Piece.building(BuildingType.defensiveTower, x, y, level: 5),
      ...block(UnitType.soldierTroop, 22, 7, 4, wide: 1), ...block(UnitType.soldierTroop, 22, 14, 4, wide: 1),
      Piece.unit(UnitType.machineGunTeam, 20, 7), Piece.unit(UnitType.machineGunTeam, 20, 17),
    ], ww2Techs, enemyFood),
    scripted('panzer', 'Panzer reserve', SeatRole.assault, const [], ww2Techs, enemyFood),
  ],
  wars: const [War([you, 'division']), War([you, 'panzer']), War(['sea', 'panzer']), War(['sea', 'division'])],
  alliances: const [Alliance([you, 'sea'])],
  objectives: Objectives(
    stages: [
      Stage('take', [Goal('take', AllOf([for (final (x, y) in _towers) HeldPlace(x, y)]))]),
      Stage('relief', [
        Goal('relief', AllOf([const GroupIn({'sea'}, _atTowers, min: 2), for (final (x, y) in _towers) HeldPlace(x, y)])),
      ], triggers: [
        Trigger('panzer', const InStage('relief'), [
          Spawn('panzer', [...wave(UnitType.tank, 33, 6, 2, wide: 1), ...wave(UnitType.motorizedInfantry, 34, 6, 3, wide: 1)], tag: 'reserve'),
        ]),
      ]),
    ],
    triggers: const [
      // The boats come in some rounds after the towers are taken: until then the paratroopers hold them alone.
      Trigger('sea', AllOf([InStage('relief'), StageAge(3)]), [
        Spawn('sea', [
          (UnitType.motorizedInfantry, 15, 4), (UnitType.motorizedInfantry, 15, 5), (UnitType.motorizedInfantry, 16, 4),
          (UnitType.motorizedInfantry, 16, 5), (UnitType.motorizedInfantry, 15, 19), (UnitType.motorizedInfantry, 16, 19),
          (UnitType.tank, 15, 6), (UnitType.tank, 16, 6), (UnitType.tank, 15, 18), (UnitType.tank, 16, 18),
        ], tag: 'sea'),
      ]),
    ],
    orders: const [Order('sea', Advance(_atTowers))],
    defeat: [
      const Not(Units(types: {UnitType.paratrooper}, min: 6)),
      AnyOf([_wrecked(_towers[0]), _wrecked(_towers[1])]),
      const AllOf([Fired('sea'), Not(GroupLeft({'sea'}, min: 2))]),
    ],
    roundLimit: 50,
    stars: const [Goal('paras', LostAtMost(11, units: [UnitType.paratrooper])), Goal('fast', ByRound(26))],
    locks: ww2Locks,
    hints: const [Hint('planes', InStage('take'))],
  ),
);
