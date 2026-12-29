import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'hannibal_kit.dart';

/// The gate in the wall and the citadel behind it.
const _gate = Position(x: 26, y: 11), _citadel = Position(x: 35, y: 11);

/// 2. Saguntum, 219 BC: break the outer gate, then take the citadel, against two sallies.
final hannibalSaguntum = mission(
  id: 'hannibal_02',
  title: 'Saguntum',
  rows: (Sketch(42, 22)
        ..mountain(26, 1, 40, 6)
        ..mountain(26, 16, 40, 20)
        ..food(3, 16, 7, 18)
        ..forest(3, 2, 8, 4)
        ..stone(12, 18, 13, 19))
      .rows,
  sides: [
    player([
      city(5, 11, level: 2), library(4, 11), barracks(5, 9), farm(3, 16), farm(4, 16), farm(5, 16), farm(6, 16),
      unit(UnitType.commander, 7, 11),
      ...block(UnitType.soldierTroop, 9, 7, 12, width: 2), ...block(UnitType.archer, 11, 8, 4), ...block(UnitType.ram, 12, 10, 2),
      ...block(UnitType.catapult, 12, 12, 2), ...block(UnitType.rider, 8, 13, 2, width: 2),
    ], techs: siegeTechs, stock: stock(wood: 600, stone: 200, iron: 200, food: 4800)),
    directed('saguntum', 'Saguntum', [
      library(37, 9),
      for (var y = 7; y <= 15; y++) wall(_gate.x, y),
      tower(29, 7), tower(29, 15),
      fortress(_citadel.x, _citadel.y),
      ...block(UnitType.soldierTroop, 29, 9, 4, tag: 'sally1'), ...block(UnitType.soldierTroop, 30, 9, 4, tag: 'sally2'),
      ...block(UnitType.soldierTroop, 33, 10, 2, tag: 'keep'), ...block(UnitType.archer, 28, 9, 3, tag: 'wall'),
      ...block(UnitType.archer, 34, 10, 3, tag: 'keep'),
    ], techs: punicTechs, otherwise: const Stand()),
  ],
  wars: warWith(['saguntum']),
  objectives: Objectives(
    places: const [
      NamedPlace('outer_wall', 26, 11, stages: {'gate'}),
      NamedPlace('citadel', 35, 11, stages: {'citadel'}),
    ],
    stages: [
      // Any breach in the wall is a way in.
      Stage('gate', [Goal('gate', AnyOf([for (var y = 7; y <= 15; y++) Not(HeldPlace(_gate.x, y, side: 'saguntum'))]))]),
      Stage('citadel', [Goal('citadel', Not(HeldPlace(_citadel.x, _citadel.y, side: 'saguntum')))]),
    ],
    triggers: const [
      Trigger('first', AnyOf([RoundReached(12), Units(area: Area(20, 7, 25, 15), min: 4)]), []),
    ],
    orders: const [
      Order('saguntum', Assault(), groups: {'sally1'}, when: Fired('first')),
      Order('saguntum', Assault(), groups: {'sally2'}, when: InStage('citadel')),
      Order('saguntum', Hold(Area(27, 7, 36, 15))),
    ],
    defeat: const [commanderLost, Not(Buildings(BuildingType.cityCenter)), Not(Units(min: 8))],
    roundLimit: 80,
    stars: const [Goal('engines', LostAtMost(0, units: {UnitType.catapult})), Goal('fast', ByRound(45))],
    locks: antiquity,
    hints: const [Hint('engines', InStage('gate'))],
  ),
);
