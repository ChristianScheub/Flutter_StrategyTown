import 'package:game_core/game_core.dart';

import '../mission_kit.dart';

/// 19. Gergovia, 52 BC: take the outwork, then get back down while your allies turn.
final gergovia = mission(
  id: 'caesar_19',
  title: 'Gergovia',
  rows: const [
    '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
    '~..............................~',
    '~....................^....^...^~',
    '~.............^^^^^^^^^^^^^^^^^~',
    '~......fffff..^^^^^^^^^^^^^^^^^~',
    '~.w...........^^.............^^~',
    '~.w...........^^.............^^~',
    '~.w...........^^.............^^~',
    '~.............^^...ff........^^~',
    '~............................^^~',
    '~...........................^^^~',
    '~............................^^~',
    '~.............^^.............^^~',
    '~www..........^^.............^^~',
    '~.............^^.............^^~',
    '~.............^^.............^^~',
    '~........f....^^.............^^~',
    '~......fffff..^^....^.^....^.^^~',
    '~........f....^^^^^^^^^^...^^^^~',
    '~.............^^^^^^^^^^...^^^^~',
    '~..............................~',
    '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
  ],
  sides: [
    player([
      city(4, 10, level: 3), library(3, 10), farm(2, 5), farm(2, 6), farm(2, 7),
      legion(10, 8), legion(10, 9), legion(10, 10), legion(10, 11), legion(10, 12), legion(11, 9), legion(11, 10), legion(11, 11),
      bowman(9, 9), bowman(9, 11), unit(UnitType.rider, 11, 8), unit(UnitType.commander, 9, 10),
    ], techs: romanTechs, stock: stock(wood: 300, stone: 200, iron: 300, food: 1500)),
    // They hold the heights.
    directed('heights', 'Arverni on the heights', [
      tower(22, 10), troop(21, 9, 'outwork'), troop(21, 11, 'outwork'), bowman(23, 10, 'outwork'), city(27, 7, level: 3), troop(26, 8, 'town'),
    ]),
    // They stand along the short way, friends at first.
    directed('aedui', 'Aedui', [troop(13, 8), troop(13, 12), troop(12, 8), troop(12, 12), bowman(17, 8), bowman(17, 12)], quietRounds: 0, otherwise: const Hold(Area(12, 8, 17, 12), leash: 2)),
  ],
  wars: warWith(['heights']),
  alliances: const [Alliance([you, 'aedui'])],
  objectives: Objectives(
    orders: [
      garrison('heights', const Area(21, 9, 23, 11), groups: {'outwork'}, leash: 2),
      garrison('heights', const Area(26, 7, 28, 8), groups: {'town'}, leash: 2),
    ],
    cityNames: const [CityName(27, 7, 'Gergovia')],
    places: const [
      NamedPlace('outwork', 22, 10, stages: {'outwork'}),
      NamedPlace('second_way', 25, 18, stages: {'back'}),
    ],
    stages: const [
      Stage('outwork', [Goal('take', Not(HeldPlace(22, 10, side: 'heights')))]),
      Stage('back', [Goal('home', AllOf([Units(min: 6, area: Area(1, 1, 8, 20)), Not(Units(area: Area(12, 1, 30, 20)))]))], triggers: [
        Trigger('betray', RoundReached(2), [SetRelation('aedui', DiplomaticStatus.war)]),
      ]),
    ],
    defeat: const [Not(HeldPlace(4, 10)), Not(Units(min: 6))],
    roundLimit: 60,
    stars: const [Goal('army', Units(min: 10)), Goal('commander', LostAtMost(0, units: {UnitType.commander}))],
    locks: antiquity,
    hints: const [Hint('ways', Not(HeldPlace(22, 10, side: 'heights')))],
  ),
);
