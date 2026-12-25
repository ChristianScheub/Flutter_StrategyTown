import 'package:game_core/game_core.dart';

import '../army_kit.dart';
import '../mission_kit.dart';
import '../powder_kit.dart';
import '../sketch.dart';

/// Marengo, 1800: give ground until Desaix arrives, then turn.
final napoleonMarengo = mission(
  id: 'napoleon_04',
  title: 'Marengo',
  rows: (Sketch(44, 22)
        ..forest(12, 1, 30, 4)
        ..forest(12, 17, 30, 20)
        ..food(3, 13, 5, 15))
      .rows,
  sides: [
    player([
      city(5, 10, level: 2), library(4, 10), barracks(5, 8), farm(3, 13), farm(4, 13), farm(5, 13),
      unit(UnitType.commander, 7, 11, 'army'),
      ...block(UnitType.musketeer, 25, 6, 18, width: 2, tag: 'army'), ...block(UnitType.dragoon, 23, 8, 4, tag: 'army'),
      ...block(UnitType.cannon, 23, 12, 4, tag: 'army'),
    ], techs: powderTechs, stock: stock(wood: 300, stone: 100, iron: 100, food: 5200)),
    scripted('desaix', 'Desaix', SeatRole.assault, const [], const {}, hostFood),
    scripted('austria', 'Austrians', SeatRole.assault, [
      ...block(UnitType.musketeer, 35, 5, 24, width: 2, tag: 'austrians'), ...block(UnitType.dragoon, 38, 8, 8, width: 1, tag: 'austrians'),
      ...block(UnitType.cannon, 39, 8, 4, width: 1, tag: 'austrians'),
    ], const {}, hostFood),
    scripted('flank', 'Flank column', SeatRole.assault, const [], const {}, hostFood),
  ],
  wars: const [War([you, 'austria']), War([you, 'flank']), War(['desaix', 'austria']), War(['desaix', 'flank'])],
  alliances: const [Alliance([you, 'desaix']), Alliance(['austria', 'flank'])],
  objectives: Objectives(
    stages: const [
      Stage('back', [Goal('back', AnyOf([GroupIn({'army'}, Area(10, 1, 17, 20), min: 10), RoundReached(12)]))]),
      Stage('turn', [Goal('turn', GroupBroken({'austrians'}, fewerThan: 18))]),
    ],
    triggers: const [
      Trigger('flank', AllOf([InStage('turn'), ByRound(5)]), [
        Spawn('flank', [
          (UnitType.musketeer, 30, 18), (UnitType.musketeer, 31, 18), (UnitType.musketeer, 32, 18), (UnitType.musketeer, 33, 18), (UnitType.musketeer, 34, 18),
          (UnitType.musketeer, 30, 19), (UnitType.musketeer, 31, 19), (UnitType.musketeer, 32, 19),
          (UnitType.dragoon, 33, 19), (UnitType.dragoon, 34, 19), (UnitType.dragoon, 35, 19), (UnitType.dragoon, 36, 19),
        ], tag: 'flank'),
      ]),
      Trigger('desaix', InStage('turn'), [
        Spawn('desaix', [
          (UnitType.commander, 8, 10), (UnitType.musketeer, 8, 7), (UnitType.musketeer, 8, 8), (UnitType.musketeer, 8, 9), (UnitType.musketeer, 8, 11),
          (UnitType.musketeer, 9, 7), (UnitType.musketeer, 9, 8), (UnitType.musketeer, 9, 9), (UnitType.musketeer, 9, 10),
          (UnitType.musketeer, 9, 11), (UnitType.musketeer, 9, 12), (UnitType.musketeer, 8, 12), (UnitType.musketeer, 8, 13),
        ], tag: 'desaix'),
        Spawn('you', [
          (UnitType.dragoon, 7, 7), (UnitType.dragoon, 7, 8), (UnitType.dragoon, 7, 9), (UnitType.dragoon, 7, 10),
          (UnitType.dragoon, 7, 11), (UnitType.dragoon, 7, 12), (UnitType.dragoon, 6, 7), (UnitType.dragoon, 6, 8),
        ], tag: 'army'),
      ]),
      // He leads one charge and falls.
      Trigger('falls', AllOf([Fired('desaix'), StageAge(4)]), [Rout({'desaix'})]),
    ],
    defeat: const [Not(HeldPlace(5, 10)), commanderLost],
    roundLimit: 45,
    stars: const [Goal('line', Units(min: 7)), Goal('fast', ByRound(28))],
    locks: powderAge,
    hints: const [Hint('back', InStage('back'))],
  ),
);
