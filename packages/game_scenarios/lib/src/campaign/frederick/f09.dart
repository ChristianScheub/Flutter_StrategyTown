import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'prussian_kit.dart';

/// Neumarkt, 1757: take the Austrian ovens, then march on to Leuthen.
final frederickNeumarkt = mission(
  age: 3,
  id: 'frederick_09',
  title: 'The Bakery of Neumarkt',
  rows: (Sketch(40, 22)
        ..water(11, 1, 11, 20)
        ..grass(11, 10, 11, 12)
        ..water(29, 1, 29, 20)
        ..grass(29, 10, 29, 12)
        ..forest(14, 2, 24, 5))
      .rows,
  sides: [
    player([
      library(2, 9), house(2, 13),
      unit(UnitType.commander, 4, 11, 'army'),
      ...block(UnitType.musketeer, 5, 6, 18, width: 2, tag: 'army'), ...block(UnitType.dragoon, 8, 7, 8, tag: 'army'),
      ...block(UnitType.rider, 8, 15, 4, tag: 'army'), ...block(UnitType.cannon, 3, 6, 3, tag: 'army'),
    ], techs: powderTechs, stock: stock(wood: 100, stone: 50, iron: 50, food: 5000)),
    scripted('garrison', 'Garrison of Neumarkt', SeatRole.guard, [
      house(21, 11), house(21, 9), house(21, 13),
      ...block(UnitType.musketeer, 19, 7, 10, tag: 'garrison'), ...block(UnitType.dragoon, 22, 10, 3, tag: 'garrison'),
    ], const {}, hostFood),
    scripted('croats', 'Croat outposts', SeatRole.assault, [
      ...block(UnitType.rider, 15, 17, 10, width: 5), ...block(UnitType.musketeer, 17, 2, 6, width: 3),
    ], const {}, hostFood),
    scripted('corps', 'Austrian corps', SeatRole.assault, const [], const {}, hostFood),
    scripted('tower', 'Watchtower', SeatRole.guard, [tower(36, 11)], const {}, hostFood),
  ],
  wars: warWith(['garrison', 'croats', 'corps']),
  alliances: const [Alliance(['garrison', 'croats', 'corps'])],
  objectives: Objectives(
    stages: const [
      Stage('bakery', [Goal('bakery', Not(HeldPlace(21, 11, side: 'garrison')))]),
      Stage('march', [Goal('march', AllOf([StageAge(3), GroupIn({'army'}, Area(32, 7, 38, 15), min: 18)]))], triggers: [
        Trigger('corps', StageAge(0), [
          Spawn('corps', [
            (UnitType.musketeer, 25, 1), (UnitType.musketeer, 26, 1), (UnitType.musketeer, 27, 1), (UnitType.musketeer, 28, 1),
            (UnitType.musketeer, 25, 2), (UnitType.musketeer, 26, 2), (UnitType.musketeer, 27, 2), (UnitType.musketeer, 28, 2),
            (UnitType.musketeer, 25, 3), (UnitType.musketeer, 26, 3),
            (UnitType.dragoon, 25, 18), (UnitType.dragoon, 26, 18), (UnitType.dragoon, 27, 18),
            (UnitType.dragoon, 25, 19), (UnitType.dragoon, 26, 19), (UnitType.dragoon, 27, 19),
          ], tag: 'corps'),
        ]),
      ]),
    ],
    defeat: const [Not(Units(min: 18))],
    roundLimit: 40,
    stars: const [Goal('strong', Units(min: 27)), Goal('fast', ByRound(36))],
    locks: powderAge,
    hints: const [Hint('bakery', InStage('bakery'))],
  ),
);
