import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import '../ww1/kit.dart';
import 'kit.dart';

/// Beyond the hills: whoever is here is far from the beach.
const _inland = Area(23, 1, 43, 26);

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
    scripted('italians', 'Italian hill guard', SeatRole.guard, [
      house(19, 13), ...block(UnitType.soldierTroop, 17, 12, 8, wide: 2, tag: 'hill'), ...block(UnitType.machineGunTeam, 17, 17, 2, wide: 2, tag: 'hill'),
    ], ww2Techs, enemyFood),
    scripted('panzer', 'Panzer corps', SeatRole.assault, [
      ...block(UnitType.motorizedInfantry, 34, 4, 19, wide: 2, tag: 'thrust1'), ...block(UnitType.tank, 37, 4, 13, wide: 2, tag: 'thrust1'),
    ], ww2Techs, enemyFood),
  ],
  wars: const [War([you, 'italians']), War([you, 'panzer'])],
  objectives: Objectives(
    stages: const [
      Stage('first', [Goal('first', GroupBeaten('thrust1'))]),
      Stage('second', [Goal('second', GroupBeaten('thrust2'))]),
    ],
    triggers: [
      const Trigger('thrust1', RoundReached(4), []),
      const Trigger('armistice', RoundReached(8), [ChangeSide('italians')]),
      Trigger('thrust2', const RoundReached(12), [
        Spawn('panzer', [
          ...wave(UnitType.motorizedInfantry, 41, 17, 17, wide: 2), ...wave(UnitType.tank, 34, 25, 11, wide: 7),
          ...wave(UnitType.howitzer, 42, 14, 3, wide: 1),
        ], tag: 'thrust2'),
      ], warning: 2),
      // An army that runs out after the enemy leaves the beach bare: a column cuts in behind it.
      Trigger('raid', const GroupIn({'army'}, _inland, min: 4), [
        Spawn('panzer', [
          ...wave(UnitType.motorizedInfantry, 6, 1, 7, wide: 7), ...wave(UnitType.tank, 6, 2, 2, wide: 2),
          ...wave(UnitType.motorizedInfantry, 6, 26, 7, wide: 7), ...wave(UnitType.tank, 6, 25, 2, wide: 2),
        ], tag: 'raid'),
      ], warning: 2),
      // The second wave lands at both ends of the beach.
      Trigger('secondWave', const RoundReached(22), [
        Spawn('you', [...wave(UnitType.motorizedInfantry, 6, 1, 13, wide: 13), ...wave(UnitType.tank, 6, 26, 6, wide: 6)], tag: 'wave'),
      ], warning: 2),
    ],
    orders: const [
      Order('panzer', Hold(Area(34, 4, 38, 13)), groups: {'thrust1'}, when: Not(AnyOf([Fired('thrust1'), GroupStruck({'thrust1'})]))),
      // The column behind the army makes for the library.
      Order('panzer', Advance(Area(6, 13, 8, 15)), groups: {'raid'}),
      // The second thrust waits inland until it is shot at or its hour has come.
      Order('panzer', Hold(Area(30, 14, 42, 24)), groups: {'thrust2'}, when: Not(AnyOf([RoundReached(22), GroupStruck({'thrust2'})]))),
      Order('italians', Assault(), when: AllOf([Not(Fired('armistice')), GroupStruck({'hill'})])),
    ],
    defeat: const [Not(HeldPlace(7, 14)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 65,
    stars: const [Goal('fast', ByRound(46)), Goal('army', LostAtMost(32, units: [UnitType.marines, UnitType.motorizedInfantry, UnitType.tank, UnitType.antiTankGun]))],
    locks: ww2Locks,
    hints: const [Hint('air', InStage('first'))],
  ),
);
