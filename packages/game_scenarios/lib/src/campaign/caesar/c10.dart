import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'life_kit.dart';

/// Munda, 45 BC: cross the stream, break the line on the plateau, take the camp.
final caesarMunda = mission(
  id: 'caesar_10',
  title: 'Munda',
  rows: (Sketch(46, 30)
        ..water(15, 1, 16, 8)
        ..water(15, 11, 16, 18)
        ..water(15, 21, 16, 28)
        ..mountain(22, 1, 23, 6)
        ..mountain(22, 12, 23, 14)
        ..mountain(22, 23, 23, 28)
        ..food(2, 12, 4, 14)
        ..forest(34, 24, 38, 27))
      .rows,
  sides: [
    player([
      city(6, 15, level: 3), library(5, 15), farm(2, 12), farm(2, 13), farm(2, 14),
      unit(UnitType.commander, 8, 14),
      ...block(UnitType.legionary, 10, 6, 14), ...block(UnitType.legionary, 11, 6, 14), ...block(UnitType.legionary, 12, 6, 14),
      ...block(UnitType.archer, 9, 7, 8), ...block(UnitType.rider, 8, 18, 4, width: 2), ...block(UnitType.rider, 8, 20, 4, width: 2),
    ], techs: {...romanTechs, 'ironworking', 'drill'}, stock: stock(wood: 700, stone: 400, iron: 400, food: 14500)),
    scripted('pompeians', 'Sons of Pompey', SeatRole.guard, [
      ...block(UnitType.legionary, 27, 7, 16, width: 1, tag: 'line'), ...block(UnitType.legionary, 28, 7, 16, width: 1, tag: 'line'),
      ...block(UnitType.legionary, 29, 7, 16, width: 1, tag: 'line'), ...block(UnitType.soldierTroop, 30, 7, 16, tag: 'line'),
      ...block(UnitType.archer, 31, 10, 8, tag: 'line'), ...block(UnitType.rider, 32, 12, 6, tag: 'line'),
      fortress(40, 15), wall(38, 13), wall(38, 14), wall(38, 16), wall(38, 17),
    ]),
    scripted('bogud', 'King Bogud', SeatRole.assault),
  ],
  wars: const [War([you, 'pompeians']), War(['bogud', 'pompeians'])],
  alliances: const [Alliance([you, 'bogud'])],
  objectives: Objectives(
    stages: const [
      Stage('stream', [Goal('stream', Units(min: 10, area: Area(17, 1, 25, 28)))]),
      Stage('line', [Goal('line', AnyOf([GroupBroken({'line'}, fewerThan: 60), Fired('break')]))]),
      Stage('camp', [Goal('camp', Not(HeldPlace(40, 15, side: 'pompeians')))]),
    ],
    triggers: const [
      Trigger('bogud', AnyOf([RoundReached(10), Units(min: 6, area: Area(24, 1, 33, 28))]), [
        Spawn('bogud', [(UnitType.rider, 43, 22), (UnitType.rider, 43, 23), (UnitType.rider, 43, 24), (UnitType.rider, 43, 25),
          (UnitType.rider, 42, 22), (UnitType.rider, 42, 23), (UnitType.rider, 42, 24), (UnitType.rider, 42, 25)], tag: 'bogud'),
      ]),
      Trigger('break', GroupBroken({'line'}, fewerThan: 52), [Rout({'line'})]),
    ],
    orders: const [
      // Men go back to the camp when Bogud strikes it.
      // Bogud raids the rear and stays there: the camp is the player's to take.
      Order('bogud', Hold(Area(34, 20, 38, 24))),
      Order('pompeians', Hold(Area(37, 12, 40, 18)), groups: {'line'}, when: AllOf([Fired('bogud'), Not(InStage('camp'))])),
    ],
    defeat: const [commanderLost, Not(Units(min: 15))],
    roundLimit: 90,
    stars: const [Goal('legions', LostAtMost(8, units: {UnitType.legionary})), Goal('fast', ByRound(40))],
    locks: antiquity,
    hints: const [Hint('bogud', Not(Fired('bogud')))],
  ),
);
