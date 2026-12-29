import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'hannibal_kit.dart';

/// The sections of the Roman army, and its consul.
const _legions = 'rome.legions', _horse = 'rome.horse', _bows = 'rome.bows', _consul = 'rome.consul';
const _sections = {_legions, _horse, _bows};

/// The army breaks below this many of the 64 of its sections: half of them.
const _fleesBelow = 32;

/// The ring closes only once their army is down to this many of its 64.
const _worn = 48;

/// The rocks behind the Romans, where the ring closes.
const _rocks = Position(x: 40, y: 13);

/// 10. Cannae, 216 BC: let the centre give way, close the ring with the riders and destroy the army.
final hannibalCannae = mission(
  id: 'hannibal_10',
  title: 'Cannae',
  rows: (Sketch(46, 30)
        ..water(1, 26, 44, 28)
        ..mountain(1, 1, 44, 2)
        ..stone(_rocks.x, _rocks.y)
        ..stone(12, 9, 12, 18) // the line the centre may give way to
        ..food(3, 20, 8, 23))
      .rows,
  sides: [
    player([
      city(5, 13, level: 3), library(4, 13), barracks(5, 11), farm(3, 20), farm(4, 20), farm(5, 20), farm(6, 20), farm(7, 20),
      unit(UnitType.commander, 9, 13),
      // The crescent: the middle stands furthest forward.
      ...block(UnitType.soldierTroop, 16, 9, 4, width: 1), ...block(UnitType.soldierTroop, 17, 11, 8, width: 2),
      ...block(UnitType.soldierTroop, 16, 15, 4, width: 1),
      ...block(UnitType.legionary, 15, 5, 7, width: 2), ...block(UnitType.legionary, 15, 19, 7, width: 2),
      ...block(UnitType.rider, 16, 3, 12, width: 6), ...block(UnitType.rider, 16, 23, 10, width: 5),
      ...block(UnitType.archer, 13, 10, 6),
    ], techs: punicTechs, stock: stock(food: 14500)),
    directed('numidians', 'Numidians', [
      ...block(UnitType.rider, 24, 23, 8, width: 4),
    ], quietRounds: 0, otherwise: const Assault()),
    directed('rome', 'Paullus and Varro', [
      library(43, 4), house(43, 13),
      ...block(UnitType.legionary, 24, 8, 48, width: 4, tag: _legions),
      ...block(UnitType.archer, 30, 8, 10, width: 1, tag: _bows),
      ...block(UnitType.rider, 28, 3, 3, width: 3, tag: _horse), ...block(UnitType.rider, 28, 24, 3, width: 3, tag: _horse),
      unit(UnitType.commander, 36, 13, _consul),
    ], techs: romanTechs, quietRounds: 0, otherwise: const Stand()),
  ],
  wars: const [War([you, 'rome']), War(['numidians', 'rome'])],
  alliances: const [Alliance([you, 'numidians'])],
  objectives: Objectives(
    places: const [
      NamedPlace('stones', 12, 13, stages: {'hold'}),
      NamedPlace('rocks', 40, 13, stages: {'ring'}),
    ],
    stages: const [
      // Set up: the crescent gives way until the legions are deep in it.
      Stage('hold', [Goal('hold', AnyOf([Fired('deep'), Fired('break')]))]),
      Stage('ring', [
        Goal('ring', AnyOf([
          AllOf([
            GroupBroken(_sections, fewerThan: _worn + 1),
            Units(types: {UnitType.rider}, min: 6, area: Area(34, 7, 42, 19)),
            Units(types: {UnitType.soldierTroop}, min: 8),
          ]),
          Fired('break'),
        ])),
      ]),
      Stage('destroy', [Goal('break', Fired('break'))]),
    ],
    triggers: const [
      Trigger('advance', AnyOf([RoundReached(4), Units(area: Area(21, 5, 30, 21), min: 8)]), []),
      // The legions have pushed deep enough: now the ring can be closed.
      Trigger('deep', GroupIn({_legions}, Area(1, 1, 15, 25), min: 6), []),
      // The ring was closed while their army still stood: the act's goal, asked for again by a star.
      Trigger('closed', AllOf([
        Not(Fired('break')),
        GroupBroken(_sections, fewerThan: _worn + 1),
        Units(types: {UnitType.rider}, min: 6, area: Area(34, 7, 42, 19)),
        Units(types: {UnitType.soldierTroop}, min: 8),
      ]), []),
      // The consul's fall counts once the ring is closed: no ride past the army ends the battle.
      Trigger('break', AnyOf([AllOf([InStage('destroy'), GroupBeaten(_consul)]), GroupBroken(_sections, fewerThan: _fleesBelow)]), [
        Rout({..._sections, _consul}),
      ]),
    ],
    orders: const [Order('rome', Assault(), groups: {_legions, _horse}, when: Fired('advance'))],
    defeat: const [
      commanderLost,
      AllOf([Not(InStage('destroy')), Not(Units(types: {UnitType.soldierTroop}, min: 8))]),
      Not(Units(min: 15)),
    ],
    roundLimit: 90,
    stars: const [
      Goal('closed', Fired('closed')),
      Goal('centre', Units(types: {UnitType.soldierTroop}, min: 10)),
    ],
    locks: antiquity,
    hints: const [
      Hint('wings', InStage('hold'), at: _rocks),
      Hint('close', InStage('ring'), at: _rocks),
    ],
    battle: Battle(
      side: 'rome',
      army: _sections,
      general: _consul,
      fleesBelow: _fleesBelow,
      breaks: 'break',
      generalFrom: 'destroy',
      places: {'hold': const [Position(x: 12, y: 13)], 'ring': const [_rocks], 'break': const [Position(x: 36, y: 13)]},
    ),
  ),
);
