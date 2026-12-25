import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import '../ww1/kit.dart';
import 'kit.dart';

const _fields = [(15, 10), (15, 14)];

/// 7. The air war, spring 1944: blind the coast, and keep your own base while their fast boats come for it.
final airWar = mission(
  id: 'ike_07',
  title: 'The Air War',
  rows: (Sketch(32, 24)
        ..water(10, 1, 13, 22)
        ..water(1, 1, 30, 2)
        ..water(1, 21, 30, 22)
        ..food(2, 8, 3, 16))
      .rows,
  sides: [
    player([
      city(5, 12, level: 3), library(4, 12), barracks(5, 10), Piece.building(BuildingType.airfield, 7, 12, level: 4),
      Piece.building(BuildingType.harbour, 9, 16), farm(2, 9), farm(2, 12), farm(2, 15),
      unit(UnitType.commander, 6, 12, 'army'),
      ...block(UnitType.fighter, 8, 6, 8, wide: 2, tag: 'air'),
      ...block(UnitType.bomber, 8, 17, 6, wide: 2, tag: 'air'),
      ...block(UnitType.mobileFlak, 8, 11, 3, wide: 1),
      ...block(UnitType.soldierTroop, 6, 17, 4, wide: 2),
      Piece.unit(UnitType.destroyer, 11, 5), Piece.unit(UnitType.destroyer, 11, 12), Piece.unit(UnitType.destroyer, 11, 18),
      Piece.unit(UnitType.warship, 12, 8), Piece.unit(UnitType.warship, 12, 15),
    ], techs: ww2Techs, stock: stock(wood: 600, stone: 600, iron: 600, food: 9000)),
    scripted('coast', 'Coast fighters', SeatRole.guard, [
      for (final (x, y) in _fields) ...[
        Piece.building(BuildingType.airfield, x, y),
        Piece.unit(UnitType.fighter, x, y - 1), Piece.unit(UnitType.fighter, x, y + 1),
        Piece.unit(UnitType.mobileFlak, x + 1, y),
        ...block(UnitType.antiTankGun, x + 2, y < 12 ? y - 1 : y + 1, 4, wide: 2),
        ...block(UnitType.mobileFlak, x + 4, y < 12 ? y - 1 : y + 1, 2, wide: 1),
      ],
    ], ww2Techs, enemyFood),
    scripted('battery', 'Coastal battery', SeatRole.guard, [
      for (final y in const [11, 13]) Piece.unit(UnitType.howitzer, 17, y, tag: 'battery'),
      Piece.unit(UnitType.howitzer, 17, 12, tag: 'battery'), Piece.unit(UnitType.machineGunTeam, 15, 12),
    ], ww2Techs, enemyFood),
    scripted('boats', 'Fast boats', SeatRole.assault, const [], ww2Techs, enemyFood),
  ],
  wars: warWith(['coast', 'battery', 'boats']),
  objectives: Objectives(
    stages: [
      Stage('fields', [Goal('fields', AllOf([for (final (x, y) in _fields) Not(HeldPlace(x, y, side: 'coast'))]))]),
      const Stage('battery', [Goal('battery', GroupBeaten('battery'))]),
    ],
    triggers: [
      Trigger('raid', AnyOf([for (final (x, y) in _fields) Not(HeldPlace(x, y, side: 'coast'))]), [
        Spawn('boats', wave(UnitType.warship, 10, 0, 4), tag: 'raid'),
      ], warning: 2),
    ],
    orders: const [Order('boats', Advance(Area(10, 14, 11, 18)))],
    defeat: const [Not(HeldPlace(9, 16)), Not(HeldPlace(7, 12)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 70,
    stars: const [
      Goal('air', LostAtMost(5, units: [UnitType.fighter, UnitType.bomber])),
      Goal('harbour', LostAtMost(2, units: [UnitType.warship, UnitType.destroyer])),
    ],
    locks: ww2Locks,
    hints: const [Hint('fighters', InStage('fields'))],
  ),
);
