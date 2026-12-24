import 'package:game_core/game_core.dart';

import '../mission_kit.dart';

/// 14. The Veneti, 56 BC: hunt their squadrons down in the inlets of a ragged coast.
final veneti = mission(
  id: 'caesar_14',
  title: 'Sails of the Veneti',
  rows: const [
    '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
    '~...........~~~~~~~~~~~~......f..~',
    '~...........~~~~~~~~~~~~.....ff..~',
    '~..fff......~~~~~~~~~~~~~~~~~.f..~',
    '~............~~~~~~~~~~~~~~~~....~',
    '~............~~~~~~~~~~~~~~~~....~',
    '~...........~~~~~^~~~~~~.........~',
    '~...........~~~~~^~~~~~~~~~~~~~~~~',
    '~...........~~~~~^~~~~~~~~~~~~~~~~',
    '~...........~~~~~~~~~~~~~~.......~',
    '~...........~~~~~~~~~~~~~~.......~',
    '~...........~~~~~~~~~~~~~~~~~~~..~',
    '~...........~~~~~~~~~~~~~~~~~~~..~',
    '~...........~~~~~~~~~~~~~~.......~',
    '~...........~~~~~~~^~~~~~~.......~',
    '~...........~~~~~~~~~~~~~~~~~~~~~~',
    '~...........~~~~~~~~~~...........~',
    '~...........~~~~~~~~~~~~~~~......~',
    '~...........~~~~~~~~~~~~~~~......~',
    '~...........~~~~~~~~~~~~~~~...f..~',
    '~...........~~~~~~~~~~...........~',
    '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
  ],
  sides: [
    player([
      city(8, 11, level: 3), library(7, 11), harbour(11, 11), house(6, 4),
      unit(UnitType.galley, 13, 9), unit(UnitType.galley, 13, 10), unit(UnitType.galley, 13, 11), unit(UnitType.galley, 13, 12),
      unit(UnitType.galley, 13, 13),
    ], techs: {...romanTechs, 'sawmilling', 'seafaring'}, stock: stock(wood: 300, stone: 100, iron: 100, food: 1200)),
    scripted('inlets', 'Veneti in the inlets', SeatRole.guard, [
      unit(UnitType.galley, 26, 3, 'north'), unit(UnitType.galley, 26, 4, 'north'), unit(UnitType.galley, 26, 5, 'north'),
      unit(UnitType.galley, 25, 17, 'south'), unit(UnitType.galley, 25, 18, 'south'), unit(UnitType.galley, 25, 19, 'south'),
    ]),
    scripted('raiders', 'Veneti raiders', SeatRole.assault),
  ],
  wars: warWith(['inlets', 'raiders']),
  alliances: const [Alliance(['inlets', 'raiders'])],
  objectives: Objectives(
    stages: const [
      Stage('hunt', [Goal('north', GroupBeaten('north')), Goal('south', GroupBeaten('south')), Goal('rear', GroupBeaten('rear'))], triggers: [
        Trigger('behind', AllOf([GroupBeaten('north'), GroupBeaten('south')]), [
          Spawn('raiders', [(UnitType.galley, 15, 3), (UnitType.galley, 16, 2), (UnitType.galley, 17, 3)], tag: 'rear'),
        ]),
      ]),
    ],
    defeat: const [Not(Buildings(BuildingType.harbour)), Not(Units(types: {UnitType.galley}))],
    roundLimit: 35,
    stars: const [Goal('ships', LostAtMost(1, units: {UnitType.galley})), Goal('fast', ByRound(20))],
    locks: Locks(units: {...UnitType.values}..remove(UnitType.galley), techs: laterTechs),
    hints: const [Hint('inlets', Not(RoundReached(6)))],
  ),
);
