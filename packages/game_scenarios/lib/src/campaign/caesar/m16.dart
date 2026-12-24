import 'package:game_core/game_core.dart';

import '../mission_kit.dart';

/// 16. Britain, 55 BC: land below the chalk cliffs and win a tribe over.
final acrossTheOcean = mission(
  id: 'caesar_16',
  title: 'The White Cliffs',
  rows: const [
    '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
    '~......~~~~~...^^................~',
    '~......~~~~~...^^.............s..~',
    '~......~~~~~...^^............sss.~',
    '~......~~~~~.....................~',
    '~......~~~~......................~',
    '~......~~~~......................~',
    '~......~~~~...^^.................~',
    '~......~~~~...^^....fff.^........~',
    '~......~~~~...^^...fffff^........~',
    '~......~~~~~..^^....fff^^...fff..~',
    '~......~~~~~..^^.....f..^...ffff.~',
    '~......~~~.~~..^^.......^...fff..~',
    '~......~~~.~~..^^................~',
    '~......~~~.~~..^^................~',
    '~......~~~.~~....................~',
    '~......~~~.~~...............www..~',
    '~......~~~~~................www..~',
    '~......~~~~~..^^.................~',
    '~......~~~~~..^^.................~',
    '~......~~~~~..^^.................~',
    '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
  ],
  sides: [
    player([
      city(3, 10, level: 3), library(2, 10), harbour(6, 10),
      unit(UnitType.galley, 8, 8), unit(UnitType.galley, 8, 9), unit(UnitType.galley, 8, 11),
      legion(5, 8), legion(5, 9), legion(5, 10), legion(5, 11), legion(5, 12), bowman(4, 9), bowman(4, 11),
      unit(UnitType.commander, 4, 10),
    ], techs: {...romanTechs, 'sawmilling', 'seafaring'}, stock: stock(wood: 300, stone: 100, iron: 200, food: 1500)),
    scripted('coast', 'Britons of the coast', SeatRole.guard, [city(23, 15, level: 2), troop(20, 14), troop(20, 16), bowman(22, 14)]),
    scripted('hills', 'Britons of the hills', SeatRole.guard, [city(25, 4, level: 2)]),
    scripted('raiders', 'British boats', SeatRole.assault),
  ],
  wars: warWith(['coast', 'hills', 'raiders']),
  objectives: Objectives(
    stages: const [
      Stage('coast', [Goal('village', Not(HeldPlace(23, 15, side: 'coast')))], triggers: [
        Trigger('boats', RoundReached(8), [
          Spawn('raiders', [(UnitType.galley, 10, 2), (UnitType.galley, 10, 19)], tag: 'boats'),
        ]),
        Trigger('envoy', Units(types: {UnitType.commander}, area: Area(22, 1, 28, 7)), [SetRelation('hills', DiplomaticStatus.alliance)]),
      ]),
      Stage('tribe', [Goal('hills', AnyOf([RelationIs('hills', DiplomaticStatus.alliance), Not(HeldPlace(25, 4, side: 'hills'))]))], triggers: [
        Trigger('envoy', Units(types: {UnitType.commander}, area: Area(22, 1, 28, 7)), [SetRelation('hills', DiplomaticStatus.alliance)]),
      ]),
    ],
    defeat: const [
      AllOf([Not(Units(types: {UnitType.galley})), Not(Units(area: Area(10, 1, 32, 20)))]),
      Not(Units(types: {UnitType.commander})),
    ],
    roundLimit: 35,
    stars: const [Goal('ships', LostAtMost(0, units: {UnitType.galley})), Goal('friend', RelationIs('hills', DiplomaticStatus.alliance))],
    locks: noRecruits,
    hints: const [Hint('envoy', Not(RelationIs('hills', DiplomaticStatus.alliance)))],
  ),
);
