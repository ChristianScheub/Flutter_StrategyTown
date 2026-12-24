import 'package:game_core/game_core.dart';

import '../mission_kit.dart';

const _north = Area(8, 5, 10, 7), _east = Area(22, 5, 24, 7), _south = Area(15, 17, 17, 19);
const _allHeld = AllOf([Units(area: _north), Units(area: _east), Units(area: _south)]);

Trigger _sally(int i) {
  final round = 4 + 3 * i;
  final (gateX, gateY) = i.isEven ? (16, 8) : (20, 11);
  final spots = i.isEven ? const [(15, 7), (16, 7), (17, 7)] : const [(21, 11), (21, 10), (21, 12)];
  final strength = round < 19 ? 1 : (round < 31 ? 2 : 3);
  return Trigger('sally$round', AllOf([RoundReached(round), HeldPlace(gateX, gateY, side: 'town')]), [
    Spawn('sally', [for (final (x, y) in spots.take(strength)) (UnitType.soldierTroop, x, y)], tag: 'sally'),
  ]);
}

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
    stages: [
      Stage('grain', [
        const Goal('hold', Lasting('grain', 10, _allHeld, paused: AllOf([_allHeld, AnyOf([
          Units(side: 'sally', area: _north), Units(side: 'sally', area: _east), Units(side: 'sally', area: _south),
          Units(side: 'town', area: _north), Units(side: 'town', area: _east), Units(side: 'town', area: _south),
        ])]))),
      ], triggers: [
        // A sally every third round, by turns from the north and the east gate, while that gate's tower stands.
        for (var i = 0; i < 11; i++) _sally(i),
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
