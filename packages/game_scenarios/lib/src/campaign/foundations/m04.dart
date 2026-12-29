import 'package:game_core/game_core.dart';

import '../mission_kit.dart';

/// 4. The Right Weapon: three camps, three kinds of troops, no economy.
final rightWeapon = mission(
  id: 'foundations_04',
  title: 'The Right Weapon',
  rows: const [
    '~~~~~~~~~~~~~~~~~~~~~~~~~~',
    '~~~^^^^^^^^^^^^^^^^^^^^~~~',
    '~~...^^^^^^^^........^^^^~',
    '~....^^^^^^^^.........^^^~',
    '~....^^^^^^^^.........^^^~',
    '~....^^^^^^^^........^^^^~',
    '~....^.......ff......^^^^~',
    '~............ff......^^^^~',
    '~.........^^^^^^^^..^^^^^~',
    '~....^....^^^^^^^^.~~....~',
    '~....^....^^^^^^^..~~....~',
    '~....^^^^^^^^^...........~',
    '~~...^^^^^^^^^..........~~',
    '~~~~~~~~~~~~~~~~~~~~~~~~~~',
  ],
  sides: [
    player([
      unit(UnitType.pikeman, 3, 6), unit(UnitType.pikeman, 3, 7), unit(UnitType.pikeman, 3, 8),
      unit(UnitType.rider, 2, 6), unit(UnitType.rider, 2, 7), unit(UnitType.rider, 2, 8),
      unit(UnitType.archer, 1, 6), unit(UnitType.archer, 1, 7), unit(UnitType.archer, 1, 8),
    ], stock: stock(food: 900)),
    directed('camps', 'Outlaws', near: 4, [
      unit(UnitType.rider, 8, 7, 'riders'), unit(UnitType.rider, 8, 8, 'riders'),
      unit(UnitType.archer, 15, 4, 'archers'), unit(UnitType.archer, 16, 4, 'archers'),
      unit(UnitType.pikeman, 22, 9, 'pikes'), unit(UnitType.pikeman, 22, 10, 'pikes'),
    ]),
  ],
  wars: warWith(['camps']),
  objectives: const Objectives(
    places: [
      NamedPlace('riders_camp', 8, 7, stages: {'first'}),
      NamedPlace('archers_camp', 15, 4, stages: {'second'}),
      NamedPlace('pikes_camp', 22, 9, stages: {'third'}),
    ],
    stages: [
      Stage('first', [Goal('riders', GroupBeaten('riders'))]),
      Stage('second', [Goal('archers', GroupBeaten('archers'))]),
      Stage('third', [Goal('pikes', GroupBeaten('pikes'))]),
    ],
    // Each pair holds its own camp and only steps out to strike.
    orders: [
      Order('camps', Hold(Area(8, 7, 8, 8), leash: 2), groups: {'riders'}),
      Order('camps', Hold(Area(15, 4, 16, 4), leash: 2), groups: {'archers'}),
      Order('camps', Hold(Area(22, 9, 22, 10), leash: 2), groups: {'pikes'}),
    ],
    defeat: [Not(Units())],
    stars: [Goal('few', LostAtMost(2, units: UnitType.values)), Goal('fast', ByRound(15))],
    hints: [Hint('counter', Not(GroupBeaten('riders')))],
  ),
);
