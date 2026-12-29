import 'package:game_core/game_core.dart';

import '../army_kit.dart';
import '../mission_kit.dart';
import '../powder_kit.dart';
import '../sketch.dart';

/// Leipzig, 1813: throw back the storm on three gates while an ally turns, then out over the one bridge.
final napoleonLeipzig = mission(
  age: 3,
  id: 'napoleon_09',
  title: 'Leipzig',
  rows: (Sketch(40, 30)
        ..water(1, 22, 38, 24)
        ..grass(19, 22, 20, 24)
        ..food(16, 17, 17, 17))
      .rows,
  sides: [
    player([
      city(19, 13, level: 3), library(18, 13), barracks(21, 13), farm(17, 16), farm(18, 16), house(21, 16),
      tower(12, 13), tower(27, 13), tower(19, 7),
      unit(UnitType.commander, 19, 14, 'army'),
      ...block(UnitType.musketeer, 13, 9, 9, tag: 'army'), ...block(UnitType.musketeer, 14, 9, 9, tag: 'army'), ...block(UnitType.musketeer, 16, 8, 10, width: 5, tag: 'army'),
      ...block(UnitType.musketeer, 26, 9, 9, tag: 'army'), ...block(UnitType.dragoon, 15, 18, 8, width: 8, tag: 'army'),
      ...block(UnitType.cannon, 17, 11, 4, width: 4, tag: 'army'),
    ], techs: powderTechs, stock: stock(wood: 600, stone: 300, iron: 300, food: 8600)),
    scripted('saxons', 'Saxons', SeatRole.guard, [
      ...block(UnitType.musketeer, 14, 19, 10, width: 5), ...block(UnitType.cannon, 21, 19, 3, width: 3),
    ], const {}, hostFood),
    scripted('austrians', 'Austrians', SeatRole.assault, [
      ...block(UnitType.musketeer, 2, 8, 12, width: 2, tag: 'a1'), ...block(UnitType.dragoon, 4, 9, 4, tag: 'a1'),
    ], const {}, hostFood),
    scripted('prussians', 'Prussians', SeatRole.assault, [
      ...block(UnitType.musketeer, 15, 1, 10, width: 5, tag: 'p1'), ...block(UnitType.cannon, 25, 1, 3, width: 3, tag: 'p1'),
    ], const {}, hostFood),
    scripted('russians', 'Russians', SeatRole.assault, [
      ...block(UnitType.musketeer, 36, 8, 10, width: 2, tag: 'r1'), ...block(UnitType.dragoon, 34, 9, 4, tag: 'r1'),
    ], const {}, hostFood),
    scripted('raiders', 'Raiders', SeatRole.assault, const [], const {}, hostFood),
  ],
  wars: warWith(['austrians', 'prussians', 'russians', 'raiders']),
  alliances: const [Alliance([you, 'saxons']), Alliance(['austrians', 'prussians', 'russians', 'raiders'])],
  objectives: Objectives(
    places: const [
      NamedPlace('gate_west', 12, 13, stages: {'storm'}),
      NamedPlace('gate_north', 19, 7, stages: {'storm'}),
      NamedPlace('gate_east', 27, 13, stages: {'storm'}),
      NamedPlace('bridge_exit', 19, 25, stages: {'out'}),
    ],
    cityNames: const [CityName(19, 13, 'Leipzig')],
    stages: const [
      Stage('storm', [
        Goal('storm', AllOf([GroupBroken({'a1'}, fewerThan: 6), GroupBroken({'p1'}, fewerThan: 5), GroupBroken({'r1'}, fewerThan: 5)])),
      ]),
      Stage('out', [Goal('out', AllOf([StageAge(3), Units(area: Area(1, 25, 38, 28), min: 10)]))]),
    ],
    triggers: const [
      Trigger('turn', RoundReached(6), [ChangeSide('saxons', to: 'russians')]),
      Trigger('bridge', RoundReached(22), [
        Spawn('raiders', [
          (UnitType.rider, 1, 27), (UnitType.rider, 2, 27), (UnitType.rider, 3, 27), (UnitType.rider, 4, 27),
          (UnitType.rider, 2, 28), (UnitType.rider, 3, 28), (UnitType.rider, 4, 28), (UnitType.rider, 5, 28),
        ], tag: 'raiders'),
      ], warning: 2),
    ],
    defeat: const [AllOf([Not(HeldPlace(19, 13)), InStage('storm')]), Not(Units(min: 10))],
    roundLimit: 50,
    stars: const [Goal('army', Units(min: 20)), Goal('fast', ByRound(34))],
    locks: powderAge,
    hints: const [Hint('gates', InStage('storm'))],
  ),
);
