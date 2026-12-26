import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import '../ww1/kit.dart';
import 'kit.dart';

const _town = (30, 12);

/// Past the mountains: whoever is here is far from the beach.
const _inland = Area(20, 1, 40, 22);

/// 5. Sicily, July 1943: paratroopers and a landing, an armoured counter-attack on the beach, then the harbour town.
final sicily = mission(
  id: 'ike_05',
  title: 'Sicily',
  rows: (Sketch(42, 24)
        ..water(7, 1, 10, 22)
        ..mountain(24, 1, 25, 8)
        ..mountain(24, 16, 25, 22))
      .rows,
  sides: [
    player([
      library(2, 12), Piece.building(BuildingType.airfield, 3, 4, level: 4),
      unit(UnitType.commander, 3, 12, 'army'),
      ...army(UnitType.marines, 5, 6, 18, wide: 2),
      for (final y in const [7, 9, 11, 13]) Piece.unit(UnitType.scoutBoat, 7, y, tag: 'boat'),
      for (final y in const [15, 17, 19]) Piece.unit(UnitType.cruiser, 7, y, tag: 'boat'),
      for (final y in const [5, 12, 21]) Piece.unit(UnitType.warship, 9, y),
      Piece.unit(UnitType.transportPlane, 3, 4), Piece.unit(UnitType.transportPlane, 3, 5),
      ...army(UnitType.paratrooper, 2, 6, 8, wide: 2),
    ], techs: ww2Techs, stock: stock(wood: 0, stone: 0, iron: 0, food: 8000)),
    scripted('italy', 'Italian Sixth Army', SeatRole.guard, [
      house(_town.$1, _town.$2), tower(28, 11), tower(28, 14),
      ...block(UnitType.soldierTroop, 31, 8, 12, wide: 3, tag: 'town'), ...block(UnitType.machineGunTeam, 27, 9, 3, wide: 1, tag: 'town'),
      ...block(UnitType.antiTankGun, 29, 15, 3, wide: 3, tag: 'town'),
    ], ww2Techs, enemyFood),
    scripted('axis', 'Panzer counter-attack', SeatRole.assault, [
      ...block(UnitType.motorizedInfantry, 20, 2, 4, wide: 2, tag: 'counter'), ...block(UnitType.tank, 20, 19, 3, wide: 1, tag: 'counter'),
    ], ww2Techs, enemyFood),
  ],
  wars: warWith(['italy', 'axis']),
  objectives: Objectives(
    stages: [
      const Stage('beach', [Goal('beach', GroupBeaten('counter'))]),
      Stage('town', [Goal('town', Not(HeldPlace(_town.$1, _town.$2, side: 'italy')))]),
    ],
    triggers: [
      // With the army gone inland, German paratroopers come down behind it: on the airfield at home and on the beach.
      Trigger('drop', const GroupIn({'army'}, _inland, min: 4), [
        Spawn('axis', [
          ...wave(UnitType.paratrooper, 1, 6, 6, wide: 3), ...wave(UnitType.paratrooper, 14, 9, 8, wide: 2),
        ], tag: 'drop'),
      ], warning: 2),
      // The counter-attack rolls in when the first troops stand on the far shore, at the latest in round 6.
      Trigger('landed', const AnyOf([GroupIn({'army'}, Area(11, 1, 23, 22)), RoundReached(6)]), const []),
    ],
    orders: const [
      Order('axis', Hold(Area(20, 2, 21, 21)), groups: {'counter'}, when: Not(AnyOf([Fired('landed'), GroupStruck({'counter'})]))),
      Order('italy', Assault(), when: GroupStruck({'town'})),
    ],
    defeat: const [Not(Units(min: 12)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 65,
    stars: const [Goal('marines', LostAtMost(6, units: [UnitType.marines])), Goal('fast', ByRound(28))],
    locks: ww2Locks,
    hints: const [Hint('ships', InStage('beach'))],
  ),
);
