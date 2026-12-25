import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import '../ww1/kit.dart';
import 'kit.dart';

/// 6. Salerno, September 1943: break two armoured thrusts on a thin beachhead; the Italians change sides and a second
/// wave lands.
final salerno = mission(
  id: 'ike_06',
  title: 'Salerno',
  rows: (Sketch(44, 28)
        ..water(1, 1, 5, 26)
        ..mountain(20, 12, 22, 15))
      .rows,
  sides: [
    player([
      library(7, 14), Piece.building(BuildingType.airfield, 9, 17),
      unit(UnitType.commander, 8, 13, 'army'),
      ...army(UnitType.marines, 12, 6, 16, wide: 2),
      ...army(UnitType.motorizedInfantry, 10, 8, 8, wide: 2),
      ...army(UnitType.tank, 9, 19, 6, wide: 2),
      ...army(UnitType.antiTankGun, 14, 8, 3, wide: 1),
      Piece.unit(UnitType.fighter, 9, 17), Piece.unit(UnitType.fighter, 9, 16), Piece.unit(UnitType.fighter, 8, 17),
      Piece.unit(UnitType.bomber, 10, 17), Piece.unit(UnitType.bomber, 9, 18),
      Piece.unit(UnitType.warship, 4, 8), Piece.unit(UnitType.warship, 4, 14), Piece.unit(UnitType.warship, 4, 20),
    ], techs: ww2Techs, stock: stock(wood: 0, stone: 0, iron: 0, food: 15000)),
    scripted('italians', 'Italian hill garrison', SeatRole.guard, [
      house(19, 13), ...block(UnitType.soldierTroop, 17, 12, 8, wide: 2), ...block(UnitType.machineGunTeam, 17, 17, 2, wide: 2),
    ], const {}, enemyFood),
    scripted('panzer', 'Panzer corps', SeatRole.assault, const [], const {}, enemyFood),
  ],
  wars: const [War([you, 'italians']), War([you, 'panzer'])],
  objectives: Objectives(
    stages: const [
      Stage('first', [Goal('first', GroupBeaten('thrust1'))]),
      Stage('second', [Goal('second', GroupBeaten('thrust2'))]),
    ],
    triggers: [
      Trigger('thrust1', const RoundReached(4), [
        Spawn('panzer', [...wave(UnitType.motorizedInfantry, 34, 4, 12, wide: 2), ...wave(UnitType.tank, 37, 4, 6, wide: 2)], tag: 'thrust1'),
      ]),
      const Trigger('armistice', RoundReached(8), [ChangeSide('italians')]),
      Trigger('thrust2', const RoundReached(14), [
        Spawn('panzer', [
          ...wave(UnitType.motorizedInfantry, 34, 20, 12, wide: 2), ...wave(UnitType.tank, 37, 20, 8, wide: 2),
          ...wave(UnitType.howitzer, 40, 22, 2, wide: 1),
        ], tag: 'thrust2'),
      ]),
      Trigger('secondWave', const RoundReached(24), [
        Spawn('you', [...wave(UnitType.motorizedInfantry, 7, 3, 8, wide: 4), ...wave(UnitType.tank, 7, 24, 4, wide: 4)], tag: 'wave'),
      ]),
    ],
    defeat: const [Not(HeldPlace(7, 14)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 65,
    stars: const [Goal('fleet', LostAtMost(0, units: [UnitType.warship])), Goal('army', LostAtMost(14, units: [UnitType.marines, UnitType.motorizedInfantry, UnitType.tank, UnitType.antiTankGun]))],
    locks: ww2Locks,
    hints: const [Hint('air', InStage('first'))],
  ),
);
