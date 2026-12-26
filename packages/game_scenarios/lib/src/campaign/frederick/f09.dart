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
    scripted('garrison', 'Garrison', SeatRole.guard, [
      house(21, 11), house(21, 9), house(21, 13),
      ...block(UnitType.musketeer, 19, 7, 10, tag: 'garrison'), ...block(UnitType.dragoon, 22, 10, 3, tag: 'garrison'),
    ], const {}, hostFood),
    scripted('croats', 'Croats', SeatRole.assault, [
      ...block(UnitType.rider, 15, 17, 10, width: 5), ...block(UnitType.musketeer, 17, 2, 6, width: 3),
    ], const {}, hostFood),
    scripted('corps', 'Austrian corps', SeatRole.assault, const [], const {}, hostFood),
    scripted('tower', 'Tower guard', SeatRole.guard, [tower(36, 11)], const {}, hostFood),
  ],
  wars: warWith(['garrison', 'croats', 'corps']),
  alliances: const [Alliance(['garrison', 'croats', 'corps'])],
  objectives: Objectives(
    stages: [
      Stage('bakery', [Goal('bakery', Not(HeldPlace(21, 11, side: 'garrison')))]),
      Stage('march', [Goal('march', AllOf([StageAge(3), GroupIn({'army'}, Area(32, 7, 38, 15), min: 18), GroupBroken({'corps'}, fewerThan: 4)]))], triggers: [
        Trigger('corps', StageAge(0), [
          // They draw up across the road beyond the stream. Whoever is past them already still has to beat them.
          Spawn('corps', [
            (UnitType.musketeer, 30, 7), (UnitType.musketeer, 31, 7), (UnitType.musketeer, 30, 8), (UnitType.musketeer, 31, 8),
            (UnitType.musketeer, 30, 9), (UnitType.musketeer, 31, 9), (UnitType.musketeer, 30, 10), (UnitType.musketeer, 31, 10),
            (UnitType.musketeer, 30, 11), (UnitType.musketeer, 31, 11),
          ], tag: 'corps'),
          Spawn('corps', [
            (UnitType.dragoon, 30, 12), (UnitType.dragoon, 31, 12), (UnitType.dragoon, 30, 13),
            (UnitType.dragoon, 31, 13), (UnitType.dragoon, 30, 14), (UnitType.dragoon, 31, 14),
          ], tag: 'corps'),
        ], warning: 2),
      ]),
    ],
    triggers: const [
      Trigger('garrisonStruck', GroupStruck({'garrison'}), []),
      Trigger('corpsStruck', GroupStruck({'corps'}), []),
    ],
    orders: [
      // The corps bars the road until it is shot at, then it falls on you.
      const Order('corps', Hold(Area(30, 7, 31, 14)), when: Not(Fired('corpsStruck'))),
      ...sally('garrison', 'garrison', 'garrisonStruck', post: const Area(19, 7, 23, 17)),
    ],
    defeat: const [Not(Units(min: 18))],
    roundLimit: 40,
    stars: const [Goal('strong', Units(min: 24)), Goal('fast', ByRound(36))],
    locks: powderAge,
    hints: const [Hint('bakery', InStage('bakery'))],
  ),
);
