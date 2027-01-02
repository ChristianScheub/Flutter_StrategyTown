import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import '../ww1/kit.dart';
import 'kit.dart';

const _hills = [(27, 8), (27, 18)];

/// 4. The Tunis pocket, April 1943: take the two fortified hills, then stop the evacuation ships.
final tunisPocket = mission(
  id: 'ike_04',
  title: 'The Tunis Pocket',
  rows: (Sketch(46, 26)
        ..water(36, 1, 44, 24)
        ..water(8, 22, 35, 24))
      .rows,
  sides: [
    player([
      library(3, 12), Piece.building(BuildingType.airfield, 20, 13, level: 6),
      unit(UnitType.commander, 8, 12, 'army'),
      ...army(UnitType.motorizedInfantry, 10, 4, 18, wide: 2),
      ...army(UnitType.tank, 13, 8, 8, wide: 2),
      ...army(UnitType.howitzer, 8, 14, 4, wide: 2),
      Piece.unit(UnitType.fighter, 20, 13), Piece.unit(UnitType.fighter, 20, 14), Piece.unit(UnitType.fighter, 20, 12),
      Piece.unit(UnitType.bomber, 21, 13), Piece.unit(UnitType.bomber, 19, 13),
      Piece.unit(UnitType.warship, 14, 23), Piece.unit(UnitType.warship, 17, 23), Piece.unit(UnitType.warship, 20, 23),
      Piece.unit(UnitType.destroyer, 9, 23), Piece.unit(UnitType.destroyer, 11, 23),
      // The enemy hits harder than it used to: more men for the player.
      for (final (x, y) in const [(12, 7), (13, 7), (12, 8), (12, 9)]) Piece.unit(UnitType.tank, x, y, tag: 'army'),
    ], techs: ww2Techs, stock: stock(wood: 0, stone: 0, iron: 0, food: 13000)),
    // Garrisons of the two forts.
    directed('hill', 'Hill garrison', [
      for (final (x, y) in _hills) fortress(x, y),
      ...block(UnitType.soldierTroop, 29, 6, 9, wide: 3, tag: 'north'), ...block(UnitType.soldierTroop, 29, 17, 9, wide: 3, tag: 'south'),
      Piece.unit(UnitType.soldierTroop, 28, 5, tag: 'north'), Piece.unit(UnitType.machineGunTeam, 28, 10, tag: 'north'),
      Piece.unit(UnitType.machineGunTeam, 28, 16, tag: 'south'), Piece.unit(UnitType.soldierTroop, 28, 21, tag: 'south'),
      Piece.unit(UnitType.antiTankGun, 26, 9, tag: 'north'), Piece.unit(UnitType.antiTankGun, 26, 17, tag: 'south'),
    ], techs: ww2Techs, otherwise: const Stand()),
    // The reserve attacks as soon as it is there.
    directed('reserve', 'Tunis reserve', [house(33, 13)], techs: ww2Techs, quietRounds: 0, otherwise: const Assault()),
    // The ships only sail.
    directed('ships', 'Evacuation ships', const [], techs: ww2Techs, otherwise: const Stand()),
  ],
  wars: warWith(['hill', 'reserve', 'ships']),
  objectives: Objectives(
    places: const [
      NamedPlace('fort_north', 27, 8, stages: {'hills'}),
      NamedPlace('fort_south', 27, 18, stages: {'hills'}),
    ],
    stages: [
      Stage('hills', [Goal('hills', AllOf([for (final (x, y) in _hills) Not(HeldPlace(x, y, side: 'hill'))]))]),
      const Stage('sea', [Goal('sea', GroupBeaten('fleet'))]),
    ],
    triggers: [
      // The first fort to fall sends the reserve forward and calls the ships.
      Trigger('breakout', AnyOf([for (final (x, y) in _hills) Not(HeldPlace(x, y, side: 'hill'))]), const []),
      // The reserve comes down from the north.
      Trigger('reserve', const Fired('breakout'), [
        Spawn('reserve', [...wave(UnitType.motorizedInfantry, 29, 1, 16, wide: 7), ...wave(UnitType.tank, 31, 3, 5, wide: 5)], tag: 'reserve'),
      ], warning: 2),
      const Trigger('evacuation', Fired('breakout'), [
        Spawn('ships', [
          (UnitType.warship, 45, 3), (UnitType.warship, 45, 4), (UnitType.warship, 45, 5), (UnitType.warship, 45, 6),
          (UnitType.submarine, 45, 20), (UnitType.submarine, 45, 21), (UnitType.submarine, 45, 22),
        ], tag: 'fleet'),
      ], warning: 2),
    ],
    orders: [
      const Order('hill', Assault(), groups: {'north'}, when: GroupStruck({'north'})),
      const Order('hill', Assault(), groups: {'south'}, when: GroupStruck({'south'})),
      // Before that the guard of a fort comes out to whoever shells it: howitzers reach five fields.
      garrison('hill', const Area(26, 5, 31, 10), groups: {'north'}, leash: 4),
      garrison('hill', const Area(26, 16, 31, 21), groups: {'south'}, leash: 4),
      const Order('ships', Flee(Area(36, 1, 38, 24))),
    ],
    defeat: const [
      Not(Units(min: 14)),
      Not(Units(types: {UnitType.commander})),
      // Without a ship the fleet gets away.
      AllOf([Not(Units(types: {UnitType.warship, UnitType.destroyer})), Not(GroupBeaten('fleet'))]),
    ],
    roundLimit: 65,
    stars: const [Goal('fleet', LostAtMost(1, units: [UnitType.warship])), Goal('army', LostAtMost(12, units: [UnitType.motorizedInfantry, UnitType.tank, UnitType.howitzer]))],
    locks: ww2Locks,
    hints: const [Hint('sea', InStage('sea'))],
  ),
);
