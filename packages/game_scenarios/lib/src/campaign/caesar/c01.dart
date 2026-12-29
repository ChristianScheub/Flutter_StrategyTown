import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'life_kit.dart';

/// The pirates, 75 BC: fetch ships from two friendly harbours, sink the squadron, take the haven.
final caesarPirates = mission(
  id: 'caesar_01',
  title: 'The Pirates',
  rows: (Sketch(36, 24)
        ..water(14, 1, 26, 22)
        ..water(27, 1, 34, 6)
        ..water(27, 18, 34, 22)
        ..mountain(20, 8)
        ..mountain(20, 16)
        ..food(3, 10, 3, 13)
        ..forest(2, 2, 4, 3))
      .rows,
  sides: [
    player([
      city(6, 12, level: 3), library(5, 12), farm(3, 11), farm(3, 12), harbour(13, 12),
      unit(UnitType.commander, 8, 12), ...block(UnitType.soldierTroop, 9, 10, 4), ...block(UnitType.archer, 10, 11, 2),
      ...block(UnitType.galley, 15, 9, 6, width: 1),
    ], techs: {...romanTechs, 'sawmilling', 'seafaring'}.difference({'writing', 'mathematics'}), stock: stock(wood: 600, stone: 200, iron: 100, food: 900)),
    // Friendly harbours: they never fight.
    directed('friends', 'Friendly harbours', [harbour(13, 4), house(12, 4), harbour(13, 20), house(12, 20)], quietRounds: 0, otherwise: const Stand(holdFire: true)),
    // The squadron waits at its station until it is hit; the men of the haven are its garrison.
    directed('pirates', 'Pirates', [
      unit(UnitType.galley, 24, 10, 'squadron'), unit(UnitType.galley, 24, 12, 'squadron'), unit(UnitType.galley, 24, 14, 'squadron'),
      tower(32, 12),
      ...block(UnitType.soldierTroop, 30, 9, 2), ...block(UnitType.soldierTroop, 30, 14, 2), unit(UnitType.archer, 33, 11),
    ]),
    // The raiders attack as soon as they are there.
    directed('raiders', 'Pirate raiders', [], quietRounds: 0, otherwise: const Assault()),
  ],
  wars: warWith(['pirates', 'raiders']),
  alliances: const [Alliance([you, 'friends']), Alliance(['pirates', 'raiders'])],
  objectives: Objectives(
    places: const [
      NamedPlace('harbour_north', 13, 4, stages: {'ships'}),
      NamedPlace('harbour_south', 13, 20, stages: {'ships'}),
      NamedPlace('pirate_tower', 32, 12, stages: {'haven'}),
    ],
    stages: const [
      Stage('ships', [Goal('harbours', AllOf([Fired('first'), Fired('second')]))], triggers: [
        Trigger('first', Units(area: Area(10, 3, 13, 6)), [Spawn(you, [(UnitType.galley, 15, 4)], tag: 'ally')]),
        Trigger('second', Units(area: Area(10, 18, 13, 21)), [Spawn(you, [(UnitType.galley, 15, 20)], tag: 'ally')]),
      ]),
      Stage('squadron', [Goal('sink', GroupBeaten('squadron'))]),
      Stage('haven', [Goal('tower', Not(HeldPlace(32, 12, side: 'pirates')))], triggers: [
        Trigger('raid', StageAge(0), [Spawn('raiders', [(UnitType.galley, 18, 2), (UnitType.galley, 18, 22)], tag: 'raid')], warning: 2),
      ]),
    ],
    // The ships of the two harbours lie there from the start.
    waiting: const [Waiting('first', UnitType.galley, 15, 4, goal: 'harbours'), Waiting('second', UnitType.galley, 15, 20, goal: 'harbours')],
    orders: const [
      Order('pirates', Hold(Area(24, 10, 24, 14)), groups: {'squadron'}, id: 'squadronWaits', until: GroupStruck({'squadron'})),
      Order('pirates', Stand()),
    ],
    defeat: const [Not(HeldPlace(6, 12)), commanderLost, Not(Units(min: 3))],
    // (room for the fight with the announced raiders)
    roundLimit: 75,
    stars: const [Goal('ships', LostAtMost(0, units: {UnitType.galley})), Goal('fast', ByRound(25))],
    locks: antiquity,
    hints: const [Hint('sail', InStage('squadron'))],
  ),
);
