import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'life_kit.dart';

/// Pharsalus, 48 BC: hold men back behind the open wing, stop the riders, take the camp.
final caesarPharsalus = mission(
  id: 'caesar_07',
  title: 'Pharsalus',
  rows: (Sketch(40, 26)
        ..water(1, 1, 38, 3)
        ..mountain(1, 23, 38, 24)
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
    scripted('allies', 'Gallic and German riders', SeatRole.assault, [...block(UnitType.rider, 7, 20, 3), ...block(UnitType.rider, 6, 20, 3)]),
    scripted('pompey', 'Pompey', SeatRole.guard, [
      ...block(UnitType.legionary, 24, 6, 13, tag: 'foot'), ...block(UnitType.legionary, 25, 6, 13, tag: 'foot'),
      ...block(UnitType.legionary, 26, 6, 14, tag: 'foot'), ...block(UnitType.soldierTroop, 27, 7, 12, tag: 'foot'),
      ...block(UnitType.archer, 28, 8, 8, tag: 'foot'),
      ...block(UnitType.rider, 24, 20, 10, width: 5, tag: 'horse'), ...block(UnitType.rider, 29, 20, 10, width: 5, tag: 'horse'),
      fortress(35, 12), wall(33, 10), wall(33, 11), wall(33, 13), wall(33, 14),
    ]),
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
      Trigger('break', GroupBroken({'foot', 'horse'}, fewerThan: 30), [Rout({'foot', 'horse'})]),
    ],
    orders: const [
      Order('pompey', Advance(Area(8, 16, 14, 22)), groups: {'horse'}, when: RoundReached(5)),
    ],
    defeat: const [commanderLost, Not(Units(min: 15))],
    roundLimit: 80,
    stars: const [Goal('legions', LostAtMost(6, units: {UnitType.legionary})), Goal('fast', ByRound(30))],
    locks: antiquity,
    hints: const [Hint('wait', InStage('horse'))],
  ),
);
