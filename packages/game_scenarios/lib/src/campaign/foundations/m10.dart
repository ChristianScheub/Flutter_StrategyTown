import 'package:game_core/game_core.dart';

import '../mission_kit.dart';

/// 10. The Rival: take Varnheim.
final rivalHouse = mission(
  id: 'foundations_10',
  title: 'The Rival',
  rows: const [
    '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
    '~~~............^^^...II.......~~~~',
    '~~.............^^^^..II........~~~',
    '~...............^^^^.......sss..~~',
    '~....fffff......^^^^.......sss...~',
    '~....ffff........^^^^............~',
    '~.................^^^............~',
    '~................^^^.............~',
    '~................^^..............~',
    '~................................~',
    '~................................~',
    '~................................~',
    '~...www..........^^..............~',
    '~...www.........^^^^.......www...~',
    '~..............^^^^^.......www...~',
    '~.............^^^^^.......ffff...~',
    '~...sss.......^^^^........ffff...~',
    '~...sss..................fffff...~',
    '~..........II...................~~',
    '~~.........II.^^^^.............~~~',
    '~~~...........^^^^...........~~~~~',
    '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
  ],
  sides: [
    player([
      city(7, 10, level: 3), library(6, 10), farm(5, 9), farm(5, 10), farm(5, 11), barracks(9, 10),
      unit(UnitType.settler, 8, 12), unit(UnitType.commander, 10, 10), unit(UnitType.soldierTroop, 10, 11),
    ], techs: {'tools', 'writing'}, stock: stock(wood: 800, stone: 400, iron: 200, food: 600)),
    rival('varn', 'House Varn', 'medium', [
      city(26, 11, level: 3), library(27, 11), farm(29, 10), farm(29, 11), farm(29, 12), barracks(24, 11),
      unit(UnitType.settler, 25, 9), unit(UnitType.soldierTroop, 23, 11),
    ], style: 'balanced', techs: {'tools', 'writing'}),
  ],
  wars: warWith(['varn']),
  objectives: const Objectives(
    cityNames: [CityName(26, 11, 'Varnheim')],
    stages: [
      Stage('war', [Goal('varnheim', Not(HeldPlace(26, 11, side: 'varn')))]),
    ],
    defeat: [Not(HeldPlace(7, 10))],
    stars: [Goal('fast', ByRound(60)), Goal('learned', LostAtMost(0, buildings: {BuildingType.library}))],
    hints: [Hint('free', HeldPlace(26, 11, side: 'varn'))],
  ),
);
