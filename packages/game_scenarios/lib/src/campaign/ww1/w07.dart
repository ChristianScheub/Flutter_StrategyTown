import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'kit.dart';

/// The two villages before Amiens.
const _villages = [(22, 7), (22, 19)];

/// 7. Amiens in danger, March 1918: take back the two villages before the town, then beat the last wave.
final amiens = mission(
  id: 'foch_07',
  title: 'Amiens in Danger',
  rows: (Sketch(44, 28)
        ..water(14, 1, 14, 26)
        ..grass(14, 7)
        ..grass(14, 19)
        ..food(2, 10, 3, 17)
        ..forest(26, 11, 30, 15))
      .rows,
  sides: [
    player([
      city(6, 13, level: 4), library(5, 13), barracks(6, 11), farm(2, 11), farm(2, 13), farm(3, 15),
      unit(UnitType.commander, 9, 13, 'army'),
      ...army(UnitType.soldierTroop, 10, 5, 9, wide: 1),
      ...army(UnitType.soldierTroop, 10, 15, 9, wide: 1),
      ...army(UnitType.machineGunTeam, 8, 9, 4, wide: 1),
      ...army(UnitType.cannon, 11, 9, 5, wide: 1),
      ...army(UnitType.dragoon, 9, 17, 3, wide: 1),
      ...army(UnitType.armouredCar, 9, 10, 2, wide: 1),
      // The enemy hits harder than it used to: more men for the player.
      for (final (x, y) in const [(11, 8), (9, 8)]) Piece.unit(UnitType.cannon, x, y, tag: 'army'),
      for (final (x, y) in const [(8, 16), (8, 17)]) Piece.unit(UnitType.dragoon, x, y, tag: 'army'),
    ], techs: ww1Techs, stock: stock(wood: 600, stone: 600, iron: 600, food: 6000)),
    // They stay on their flank.
    directed('british', 'British Fifth Army', [
      house(18, 24), ...block(UnitType.soldierTroop, 16, 22, 10, wide: 5), Piece.unit(UnitType.cannon, 16, 24), Piece.unit(UnitType.cannon, 17, 24),
    ], techs: ww1Techs, quietRounds: 0, otherwise: const Stand()),
    // They hold before the town.
    directed('australians', 'Australians', const [], techs: ww1Techs, quietRounds: 0, otherwise: const Stand()),
    // Garrisons of the two villages.
    directed('villages', 'Village garrisons', [
      for (final (x, y) in _villages) house(x, y),
      ...block(UnitType.soldierTroop, 23, 6, 5, wide: 1, tag: 'garrisons'), ...block(UnitType.soldierTroop, 23, 18, 5, wide: 1, tag: 'garrisons'),
      for (final (x, y) in _villages) ...[Piece.unit(UnitType.machineGunTeam, x + 2, y - 1, tag: 'garrisons'), Piece.unit(UnitType.machineGunTeam, x + 2, y + 1, tag: 'garrisons')],
    ], techs: ww1Techs, otherwise: const Stand(), near: 2),
    // Every wave attacks as soon as it is there.
    directed('eighteenth', 'Eighteenth Army', const [], techs: ww1Techs, quietRounds: 0, otherwise: const Assault()),
  ],
  wars: const [
    War([you, 'villages']), War([you, 'eighteenth']), War(['british', 'villages']), War(['british', 'eighteenth']),
    War(['australians', 'eighteenth']), War(['australians', 'villages']),
  ],
  alliances: const [
    Alliance([you, 'british']), Alliance([you, 'australians']), Alliance(['british', 'australians']),
    Alliance(['villages', 'eighteenth']),
  ],
  objectives: Objectives(
    places: const [
      NamedPlace('village_north', 22, 7, stages: {'villages'}),
      NamedPlace('village_south', 22, 19, stages: {'villages'}),
    ],
    cityNames: const [CityName(6, 13, 'Amiens')],
    stages: [
      // Taken or shot down: neither the garrisons nor their army holds a village any more.
      Stage('villages', [
        Goal('villages', AllOf([for (final (x, y) in _villages) ...[Not(HeldPlace(x, y, side: 'villages')), Not(HeldPlace(x, y, side: 'eighteenth'))]])),
      ]),
      Stage('wave', const [Goal('wave', GroupBeaten('last'))], triggers: [
        // The wave comes in over the far edge, the Australians over the southern one.
        // Never before the second wave is on the field.
        Trigger('last', const AllOf([InStage('wave'), Fired('second')]), warning: 2, [
          Spawn('eighteenth', [
            ...wave(UnitType.soldierTroop, 41, 8, 22, wide: 2), ...wave(UnitType.machineGunTeam, 41, 20, 3, wide: 2),
            ...wave(UnitType.howitzer, 42, 23, 2, wide: 1),
          ], tag: 'last'),
          const Spawn('australians', [
            (UnitType.soldierTroop, 2, 25), (UnitType.soldierTroop, 3, 25), (UnitType.soldierTroop, 4, 25),
            (UnitType.soldierTroop, 5, 25), (UnitType.soldierTroop, 6, 25), (UnitType.soldierTroop, 7, 25),
            (UnitType.soldierTroop, 2, 26), (UnitType.soldierTroop, 3, 26), (UnitType.soldierTroop, 4, 26),
            (UnitType.soldierTroop, 5, 26), (UnitType.machineGunTeam, 6, 26), (UnitType.machineGunTeam, 7, 26),
          ], tag: 'australians'),
        ]),
      ]),
    ],
    triggers: [
      // The waves come in over the far edge.
      Trigger('first', const RoundReached(1), warning: 2, [
        Spawn('eighteenth', [...wave(UnitType.soldierTroop, 41, 15, 13, wide: 2), ...wave(UnitType.cannon, 40, 17, 2, wide: 1)], tag: 'first'),
      ]),
      Trigger('second', const RoundReached(8), warning: 2, [
        Spawn('eighteenth', [...wave(UnitType.soldierTroop, 41, 3, 13, wide: 2), ...wave(UnitType.machineGunTeam, 40, 26, 3)], tag: 'second'),
      ]),
    ],
    orders: [
      Order('villages', const Assault(), when: gunsAlone('garrisons', const Area(15, 1, 42, 26))),
      const Order('british', Hold(Area(15, 21, 22, 26))),
      Order('australians', Hold(Area(4, 9, 10, 17))),
    ],
    defeat: const [Not(HeldPlace(6, 13)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 60,
    stars: const [
      Goal('british', Units(side: 'british')),
      Goal('army', LostAtMost(34, units: [UnitType.soldierTroop, UnitType.machineGunTeam, UnitType.cannon, UnitType.dragoon, UnitType.armouredCar])),
    ],
    locks: ww1Locks,
    hints: const [Hint('villages', InStage('villages'))],
  ),
);
