import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'kit.dart';

/// The city, which the storm is after.
const _nancy = Area(4, 11, 6, 13);

/// Where the siege howitzers are rolling to: within reach of the town.
const _beforeNancy = Area(9, 9, 11, 16);

/// 2. Nancy, late August 1914: stop the siege howitzers before they reach the town, then hold off the storm.
///
/// Nancy lies behind a river with two crossings. The howitzers roll down the road; when they are gone the whole army
/// behind them comes on two roads and makes for the city, and their horse comes round behind it: an army that has all
/// marched out, and fights in the open, is too late.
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
      // Guns of its own against theirs: the enemy hits harder than it used to.
      ...army(UnitType.howitzer, 6, 9, 2, wide: 2),
      ...army(UnitType.dragoon, 10, 15, 3, wide: 1),
    ], techs: ww1Techs, stock: stock(wood: 600, stone: 600, iron: 600, food: 2500)),
    // The escort goes with its guns: both have their orders from the first round.
    directed('column', 'Siege column', [
      for (final y in const [10, 12, 13, 15]) Piece.unit(UnitType.howitzer, 34, y, tag: 'guns'),
      ...block(UnitType.soldierTroop, 32, 9, 8, wide: 1, tag: 'column'),
      Piece.unit(UnitType.machineGunTeam, 33, 11, tag: 'column'), Piece.unit(UnitType.machineGunTeam, 33, 14, tag: 'column'),
    ], techs: ww1Techs, otherwise: const Stand()),
    // The storm and the horse attack as soon as they are there.
    directed('sixth', 'Sixth Army', const [], techs: ww1Techs, quietRounds: 0, otherwise: const Assault()),
  ],
  wars: warWith(['column', 'sixth']),
  objectives: Objectives(
    cityNames: const [CityName(5, 12, 'Nancy')],
    stages: [
      const Stage('guns', [Goal('guns', GroupBeaten('guns'))]),
      Stage('assault', const [Goal('assault', GroupBeaten('assault'))], triggers: [
        // Their horse has slipped round behind the city.
        Trigger('riders', const InStage('assault'), warning: 2, [
          Spawn('sixth', [...wave(UnitType.dragoon, 6, 1, 3, wide: 3), ...wave(UnitType.dragoon, 6, 24, 3, wide: 3)], tag: 'assault'),
        ]),
        // The army comes in over the far edge of the map.
        Trigger('storm', const InStage('assault'), warning: 2, [
          Spawn('sixth', [
            ...wave(UnitType.soldierTroop, 37, 3, 10, wide: 2),
            ...wave(UnitType.soldierTroop, 37, 18, 10, wide: 2),
            ...wave(UnitType.cannon, 38, 14, 1, wide: 1),
            ...wave(UnitType.dragoon, 38, 10, 3, wide: 1),
          ], tag: 'assault'),
        ]),
      ]),
    ],
    orders: [
      // Shot at by guns that nobody covers, the escort of the howitzers goes for them.
      Order('column', const Assault(), groups: {'column'}, when: gunsAlone('column', const Area(14, 1, 38, 24))),
      const Order('column', Advance(_beforeNancy)),
      // The storm does not look for the army: it makes for the city.
      const Order('sixth', Advance(_nancy)),
    ],
    defeat: const [Not(HeldPlace(5, 12)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 45,
    stars: const [
      Goal('farms', LostAtMost(0, buildings: {BuildingType.farm})),
      Goal('army', LostAtMost(16, units: [UnitType.soldierTroop, UnitType.machineGunTeam, UnitType.cannon, UnitType.howitzer, UnitType.dragoon])),
    ],
    locks: ww1Locks,
    hints: const [Hint('guns', InStage('guns'))],
  ),
);
