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
      ...block(UnitType.musketeer, 1, 2, 4), ...block(UnitType.cannon, 1, 16, 3),
    ], techs: powderTechs, stock: stock(wood: 100, stone: 50, iron: 50, food: 5300)),
    directed('garrison', 'Garrison', [
      house(21, 11), house(21, 9), house(21, 13),
      ...block(UnitType.musketeer, 19, 7, 10, tag: 'garrison'), ...block(UnitType.dragoon, 22, 10, 3, tag: 'garrison'),
    ]),
    directed('croats', 'Croats', [
      ...block(UnitType.rider, 15, 17, 10, width: 5), ...block(UnitType.musketeer, 17, 2, 6, width: 3),
    ], quietRounds: 0, otherwise: const Assault()),
    // It stands across the road beyond the stream from the first round. Whoever is past it still has to beat it.
    directed('corps', 'Austrian corps', [
      ...block(UnitType.musketeer, 30, 7, 10, width: 2, tag: 'corps'), ...block(UnitType.dragoon, 30, 12, 6, width: 2, tag: 'corps'),
    ], quietRounds: 0, otherwise: const Assault()),
    directed('tower', 'Tower guard', [tower(36, 11)]),
  ],
  wars: warWith(['garrison', 'croats', 'corps']),
  alliances: const [Alliance(['garrison', 'croats', 'corps'])],
  objectives: Objectives(
    places: const [
      NamedPlace('neumarkt', 21, 11, stages: {'bakery'}),
      NamedPlace('watchtower', 36, 11, stages: {'march'}),
    ],
    stages: [
      Stage('bakery', [Goal('bakery', Not(HeldPlace(21, 11, side: 'garrison')))]),
      Stage('march', [Goal('march', AllOf([StageAge(3), GroupIn({'army'}, Area(32, 7, 38, 15), min: 18), GroupBroken({'corps'}, fewerThan: 4)]))]),
    ],
    triggers: const [
      Trigger('corpsStruck', GroupStruck({'corps'}), []),
    ],
    orders: [
      // The corps bars the road until it is shot at, then it falls on you.
      const Order('corps', Hold(Area(30, 7, 31, 14)), when: Not(Fired('corpsStruck'))),
      // The garrison stays in Neumarkt until it is hit.
      const Order('garrison', Hold(Area(19, 7, 23, 17)), id: 'garrisonStays', until: GroupStruck({'garrison'})),
    ],
    defeat: const [Not(Units(min: 18))],
    roundLimit: 40,
    stars: const [Goal('strong', Units(min: 24)), Goal('fast', ByRound(36))],
    locks: powderAge,
    hints: const [Hint('bakery', InStage('bakery'))],
  ),
);
