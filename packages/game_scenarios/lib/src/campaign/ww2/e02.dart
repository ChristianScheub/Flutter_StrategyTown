import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import '../ww1/kit.dart';
import 'kit.dart';

const _theirField = (38, 12);

/// 2. The race for Tunis, November 1942: push through the pass to their airfield, then deal with the paratroopers
/// who drop behind.
final raceForTunis = mission(
  id: 'ike_02',
  title: 'The Race for Tunis',
  rows: (Sketch(44, 26)
        ..mountain(24, 1, 26, 24)
        ..grass(24, 11, 26, 14)
        ..food(2, 9, 3, 17))
      .rows,
  sides: [
    player([
      city(5, 12, level: 3), library(4, 12), barracks(5, 10), Piece.building(BuildingType.airfield, 7, 14),
      farm(2, 10), farm(2, 12), farm(2, 15),
      unit(UnitType.commander, 9, 12, 'army'),
      ...army(UnitType.motorizedInfantry, 12, 8, 14, wide: 2),
      ...army(UnitType.tank, 15, 9, 4, wide: 1),
      ...army(UnitType.antiTankGun, 10, 16, 2, wide: 2),
      ...army(UnitType.howitzer, 10, 9, 2, wide: 1),
      Piece.unit(UnitType.fighter, 7, 14), Piece.unit(UnitType.fighter, 7, 15),
      // The enemy hits harder than it used to: more men for the player.
      for (final (x, y) in const [(14, 8), (14, 9)]) Piece.unit(UnitType.tank, x, y, tag: 'army'),
    ], techs: ww2Techs, stock: stock(wood: 600, stone: 600, iron: 600, food: 7000)),
    // The corps holds beyond the pass until it is hit or the army crosses it.
    directed('corps', 'Panzer corps', [
      tower(28, 10), tower(28, 15),
      ...block(UnitType.motorizedInfantry, 30, 8, 14, wide: 2, tag: 'corps'),
      ...block(UnitType.tank, 33, 9, 4, wide: 1, tag: 'corps'),
      Piece.unit(UnitType.antiTankGun, 29, 11, tag: 'guns'), Piece.unit(UnitType.antiTankGun, 29, 14, tag: 'guns'),
    ], techs: ww2Techs, otherwise: const Stand()),
    // The guard of the airfield.
    directed('field', 'Airfield guard', [
      Piece.building(BuildingType.airfield, _theirField.$1, _theirField.$2),
      ...block(UnitType.soldierTroop, 36, 10, 4, wide: 1, tag: 'field'), Piece.unit(UnitType.antiTankGun, 37, 14, tag: 'field'),
    ], techs: ww2Techs, otherwise: const Stand()),
    // They attack as soon as they have landed.
    directed('paras', 'Paratroopers', const [], techs: ww2Techs, quietRounds: 0, otherwise: const Assault()),
  ],
  wars: warWith(['corps', 'field', 'paras']),
  objectives: Objectives(
    places: const [
      NamedPlace('their_airfield', 38, 12, stages: {'airfield'}),
      NamedPlace('pass', 25, 12, stages: {'airfield'}),
    ],
    stages: [
      Stage('airfield', [Goal('airfield', Not(HeldPlace(_theirField.$1, _theirField.$2, side: 'field')))]),
      Stage('rear', const [Goal('rear', GroupBeaten('drop'))], triggers: [
        Trigger('drop', const InStage('rear'), [
          Spawn('paras', [
            // Around the city, on both sides of it.
            ...wave(UnitType.paratrooper, 3, 5, 3, wide: 4), ...wave(UnitType.paratrooper, 3, 20, 3, wide: 4),
          ], tag: 'drop'),
        ], warning: 2),
      ]),
    ],
    triggers: const [
      Trigger('pass', Units(area: Area(22, 1, 44, 26), side: 'you'), []),
    ],
    orders: [
      const Order('corps', Assault(), when: AnyOf([Fired('pass'), GroupStruck({'corps'})])),
      const Order('corps', Assault(), groups: {'guns'}, when: GroupStruck({'guns'})),
      const Order('field', Assault(), when: GroupStruck({'field'})),
      // Until then they hold their ground beyond the pass.
      const Order('corps', Hold(Area(29, 8, 34, 14)), id: 'corpsWaits', until: GroupStruck({'corps'})),
      // Until one of them is hit: then they all storm (the order above).
      garrison('field', const Area(35, 9, 38, 14), groups: {'field'}, leash: 4),
    ],
    defeat: const [Not(HeldPlace(5, 12)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 55,
    stars: const [Goal('city', LostAtMost(0, buildings: {BuildingType.farm, BuildingType.cityCenter, BuildingType.barracks})), Goal('fast', ByRound(46))],
    locks: ww2Locks,
    hints: const [Hint('home', InStage('airfield'))],
  ),
);
