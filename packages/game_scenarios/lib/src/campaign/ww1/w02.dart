import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'kit.dart';

/// Where the siege howitzers are rolling to: within reach of the town.
const _beforeNancy = Area(9, 9, 11, 16);

/// 2. Nancy, late August 1914: stop the siege howitzers before they reach the town, then hold off the storm.
///
/// Nancy lies behind a river with two crossings. The howitzers roll down the road; when they are gone the whole army
/// behind them comes on two roads.
final nancy = mission(
  id: 'foch_02',
  title: 'Nancy',
  rows: (Sketch(40, 26)
        ..water(12, 1, 12, 24)
        ..grass(12, 7)
        ..grass(12, 18)
        ..forest(26, 2, 31, 6)
        ..forest(26, 19, 31, 23)
        ..food(2, 9, 3, 16))
      .rows,
  sides: [
    player([
      city(5, 12, level: 3), library(4, 12), barracks(5, 10), farm(2, 10), farm(2, 12), farm(3, 14),
      unit(UnitType.commander, 7, 12, 'army'),
      ...army(UnitType.soldierTroop, 8, 8, 14, wide: 2),
      ...army(UnitType.machineGunTeam, 10, 11, 3, wide: 1),
      ...army(UnitType.cannon, 6, 14, 4, wide: 2),
      ...army(UnitType.dragoon, 10, 15, 3, wide: 1),
    ], techs: ww1Techs, stock: stock(wood: 600, stone: 600, iron: 600, food: 3500)),
    scripted('column', 'Siege column', SeatRole.guard, [
      for (final y in const [10, 12, 13, 15]) Piece.unit(UnitType.howitzer, 34, y, tag: 'guns'),
      ...block(UnitType.soldierTroop, 32, 9, 8, wide: 1),
      Piece.unit(UnitType.machineGunTeam, 33, 11), Piece.unit(UnitType.machineGunTeam, 33, 14),
    ], const {}, enemyFood),
    scripted('sixth', 'Sixth Army', SeatRole.assault, const [], const {}, enemyFood),
  ],
  wars: warWith(['column', 'sixth']),
  objectives: Objectives(
    stages: [
      const Stage('guns', [Goal('guns', GroupBeaten('guns'))]),
      Stage('assault', const [Goal('assault', GroupBeaten('assault'))], triggers: [
        Trigger('storm', const InStage('assault'), [
          Spawn('sixth', [
            ...wave(UnitType.soldierTroop, 36, 3, 6, wide: 2),
            ...wave(UnitType.soldierTroop, 36, 18, 6, wide: 2),
            ...wave(UnitType.cannon, 34, 4, 1),
            ...wave(UnitType.cannon, 34, 20, 1),
            ...wave(UnitType.dragoon, 33, 6, 2, wide: 1),
          ], tag: 'assault'),
        ]),
      ]),
    ],
    orders: const [Order('column', Advance(_beforeNancy))],
    defeat: const [Not(HeldPlace(5, 12)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 45,
    stars: const [
      Goal('farms', LostAtMost(0, buildings: {BuildingType.farm})),
      Goal('army', LostAtMost(15, units: [UnitType.soldierTroop, UnitType.machineGunTeam, UnitType.cannon, UnitType.dragoon])),
    ],
    locks: ww1Locks,
    hints: const [Hint('guns', InStage('guns'))],
  ),
);
