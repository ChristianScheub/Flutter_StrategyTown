import 'package:game_core/game_core.dart';

import '../mission_kit.dart';

const _north = Area(8, 5, 10, 7), _east = Area(22, 5, 24, 7), _south = Area(15, 17, 17, 19);
const _allHeld = AllOf([Units(area: _north), Units(area: _east), Units(area: _south)]);

/// 18. Avaricum, 52 BC: take the grain fields around the town and hold them for ten rounds.
final avaricum = mission(
  id: 'caesar_18',
  title: 'The Granaries',
  rows: const [
    '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
    '~....~..~~.....................~',
    '~.~.~~~~.......................~',
    '~~~~..........~~~~~.......ffff.~',
    '~...............~...........f..~',
    '~.......www...........www......~',
    '~.......www...........www......~',
    '~.......www...........www......~',
    '~..............................~',
    '~..............................~',
    '~..............................~',
    '~..............................~',
    '~..............................~',
    '~..............................~',
    '~........~~....................~',
    '~.....~~~~~~........~~~~~~.....~',
    '~........~.....................~',
    '~..............www.............~',
    '~.ffff.........www.........fff.~',
    '~..f...........www..........f..~',
    '~..............................~',
    '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
  ],
  sides: [
    player([
      legion(3, 9), legion(3, 10), legion(3, 11), legion(3, 12), legion(4, 9), legion(4, 10), legion(4, 11), legion(4, 12),
      legion(5, 10), legion(5, 11), bowman(2, 10), bowman(2, 11), bowman(2, 12), unit(UnitType.commander, 3, 8),
    ], stock: stock(wood: 200, stone: 100, iron: 200, food: 1800)),
    scripted('town', 'Avaricum', SeatRole.guard, [
      city(16, 11, level: 3), wall(14, 8), wall(15, 8), wall(17, 8), wall(18, 8), wall(12, 10), wall(12, 11), wall(12, 12),
      wall(14, 14), wall(15, 14), wall(16, 14), wall(17, 14), wall(18, 14), wall(20, 10), wall(20, 12),
      tower(16, 8), tower(20, 11), bowman(15, 11), bowman(17, 11),
    ]),
    scripted('sally', 'Sally from the town', SeatRole.assault),
  ],
  wars: warWith(['town', 'sally']),
  alliances: const [Alliance(['town', 'sally'])],
  objectives: Objectives(
    stages: const [
      Stage('grain', [
        Goal('hold', Lasting('grain', 10, _allHeld, paused: AllOf([_allHeld, AnyOf([
          Units(side: 'sally', area: _north), Units(side: 'sally', area: _east), Units(side: 'sally', area: _south),
          Units(side: 'town', area: _north), Units(side: 'town', area: _east), Units(side: 'town', area: _south),
        ])]))),
      ], triggers: [
        Trigger('sally4', AllOf([RoundReached(4), HeldPlace(16, 8, side: 'town')]), [
          Spawn('sally', [(UnitType.soldierTroop, 15, 7)], tag: 'sally'),
        ]),
        Trigger('sally7', AllOf([RoundReached(7), HeldPlace(20, 11, side: 'town')]), [
          Spawn('sally', [(UnitType.soldierTroop, 21, 11)], tag: 'sally'),
        ]),
        Trigger('sally10', AllOf([RoundReached(10), HeldPlace(16, 8, side: 'town')]), [
          Spawn('sally', [(UnitType.soldierTroop, 15, 7)], tag: 'sally'),
        ]),
        Trigger('sally13', AllOf([RoundReached(13), HeldPlace(20, 11, side: 'town')]), [
          Spawn('sally', [(UnitType.soldierTroop, 21, 11)], tag: 'sally'),
        ]),
        Trigger('sally16', AllOf([RoundReached(16), HeldPlace(16, 8, side: 'town')]), [
          Spawn('sally', [(UnitType.soldierTroop, 15, 7)], tag: 'sally'),
        ]),
        Trigger('sally19', AllOf([RoundReached(19), HeldPlace(20, 11, side: 'town')]), [
          Spawn('sally', [(UnitType.soldierTroop, 21, 11)], tag: 'sally'),
        ]),
        Trigger('sally22', AllOf([RoundReached(22), HeldPlace(16, 8, side: 'town')]), [
          Spawn('sally', [(UnitType.soldierTroop, 15, 7), (UnitType.soldierTroop, 16, 7)], tag: 'sally'),
        ]),
        Trigger('sally25', AllOf([RoundReached(25), HeldPlace(20, 11, side: 'town')]), [
          Spawn('sally', [(UnitType.soldierTroop, 21, 11), (UnitType.soldierTroop, 21, 10)], tag: 'sally'),
        ]),
        Trigger('sally28', AllOf([RoundReached(28), HeldPlace(16, 8, side: 'town')]), [
          Spawn('sally', [(UnitType.soldierTroop, 15, 7), (UnitType.soldierTroop, 16, 7)], tag: 'sally'),
        ]),
        Trigger('sally31', AllOf([RoundReached(31), HeldPlace(20, 11, side: 'town')]), [
          Spawn('sally', [(UnitType.soldierTroop, 21, 11), (UnitType.soldierTroop, 21, 10)], tag: 'sally'),
        ]),
        Trigger('sally34', AllOf([RoundReached(34), HeldPlace(16, 8, side: 'town')]), [
          Spawn('sally', [(UnitType.soldierTroop, 15, 7), (UnitType.soldierTroop, 16, 7)], tag: 'sally'),
        ]),
      ]),
    ],
    defeat: const [Not(Units(min: 3))],
    roundLimit: 35,
    stars: const [
      Goal('few', LostAtMost(4, units: {UnitType.legionary, UnitType.archer, UnitType.commander})),
      Goal('gate', AnyOf([Not(HeldPlace(16, 8, side: 'town')), Not(HeldPlace(20, 11, side: 'town'))])),
    ],
    locks: noRecruits,
    hints: const [Hint('grain', Not(RoundReached(8)))],
  ),
);
