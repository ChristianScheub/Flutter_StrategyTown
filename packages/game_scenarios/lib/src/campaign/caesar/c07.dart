import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'life_kit.dart';

/// Pompey's army with everything that leaves with it when it breaks, and his own place behind it.
const _army = {'foot', 'horse', 'guard'}, _general = 'general';

/// Half of the 80 fighters of his army.
const _fleesBelow = 40;

/// Pharsalus, 48 BC: hold men back behind the open wing, stop the riders, take the camp.
final caesarPharsalus = mission(
  id: 'caesar_07',
  title: 'Pharsalus',
  rows: (Sketch(40, 26)
        ..water(1, 1, 38, 3)
        ..mountain(1, 23, 38, 24)
        // The corner of Pompey's tents, open only to the west.
        ..mountain(33, 8, 38, 8)
        ..mountain(33, 4, 33, 4)
        ..mountain(33, 7, 33, 7)
        ..food(3, 8, 4, 10))
      .rows,
  sides: [
    player([
      library(2, 12), tower(10, 19),
      unit(UnitType.commander, 8, 12),
      ...block(UnitType.legionary, 10, 6, 11), ...block(UnitType.legionary, 11, 6, 11),
      ...block(UnitType.legionary, 8, 14, 8, width: 2),
      ...block(UnitType.soldierTroop, 12, 7, 6), ...block(UnitType.archer, 7, 8, 8),
      ...block(UnitType.rider, 9, 19, 4),
    ], techs: {...romanTechs, 'drill'}, stock: stock(wood: 300, stone: 100, iron: 200, food: 11000)),
    scripted('allies', 'Allied riders', SeatRole.assault, [...block(UnitType.rider, 7, 20, 3), ...block(UnitType.rider, 6, 20, 3)]),
    scripted('pompey', 'Pompey', SeatRole.guard, [
      ...block(UnitType.legionary, 24, 6, 13, tag: 'foot'), ...block(UnitType.legionary, 25, 6, 13, tag: 'foot'),
      ...block(UnitType.legionary, 26, 6, 14, tag: 'foot'), ...block(UnitType.soldierTroop, 27, 10, 6, tag: 'foot'),
      ...block(UnitType.archer, 28, 8, 8, tag: 'foot'),
      ...block(UnitType.rider, 24, 20, 10, width: 5, tag: 'horse'), ...block(UnitType.rider, 29, 20, 10, width: 5, tag: 'horse'),
      // Pompey himself stays behind the camp; his guard holds the way in.
      unit(UnitType.commander, 38, 5, _general),
      ...block(UnitType.soldierTroop, 33, 5, 2, tag: 'guard'), ...block(UnitType.soldierTroop, 34, 5, 2, tag: 'guard'),
      ...block(UnitType.soldierTroop, 35, 5, 2, tag: 'guard'),
      fortress(35, 12), wall(33, 10), wall(33, 11), wall(33, 13), wall(33, 14),
      library(38, 21),
    ], {...romanTechs}),
  ],
  wars: const [War([you, 'pompey']), War(['allies', 'pompey'])],
  alliances: const [Alliance([you, 'allies'])],
  objectives: Objectives(
    stages: const [
      Stage('wing', [Goal('wing', AnyOf([Units(min: 8, area: Area(7, 19, 13, 22), types: {UnitType.legionary}), Fired('break')]))]),
      Stage('horse', [Goal('horse', AnyOf([GroupBroken({'horse'}, fewerThan: 6), Fired('break')]))]),
      Stage('camp', [Goal('camp', Not(HeldPlace(35, 12, side: 'pompey')))]),
    ],
    triggers: const [
      // The army breaks: its general is beaten, or half of its fighters are gone.
      Trigger('break', AnyOf([GroupBeaten(_general), GroupBroken(_army, fewerThan: _fleesBelow)]), [
        Rout({..._army, _general}),
      ]),
    ],
    orders: const [
      Order('pompey', Assault(), groups: {'horse'}, when: RoundReached(5)),
    ],
    defeat: const [commanderLost, Not(Units(min: 15))],
    roundLimit: 80,
    stars: const [Goal('legions', LostAtMost(6, units: {UnitType.legionary})), Goal('fast', ByRound(30))],
    locks: antiquity,
    hints: const [Hint('wait', InStage('horse'))],
    battle: Battle(
      side: 'pompey',
      army: _army,
      general: _general,
      fleesBelow: _fleesBelow,
      breaks: 'break',
      places: {
        'wing': const [Position(x: 10, y: 20)],
        'horse': const [Position(x: 24, y: 20)],
        'camp': const [Position(x: 35, y: 12)],
      },
    ),
  ),
);
