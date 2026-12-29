import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'steppe_kit.dart';

/// 1202: beat the Tatar army, then take the tents. Nobody loots before that.
final genghisTatars = mission(
  age: 2,
  id: 'genghis_03',
  title: 'The Tatar Reckoning',
  rows: (Sketch(40, 24)
        ..mountain(14, 6, 17, 7)
        ..mountain(19, 16, 22, 17)
        ..water(31, 1, 31, 22)
        ..grass(31, 6, 31, 7)
        ..grass(31, 14, 31, 15)
        ..food(3, 15, 5, 16)
        ..food(24, 19, 28, 21))
      .rows,
  sides: [
    player([
      city(4, 11), library(3, 11), barracks(3, 9), farm(3, 15), farm(4, 15), farm(5, 15),
      unit(UnitType.commander, 6, 11),
      ...block(UnitType.rider, 8, 6, 11, width: 2), ...block(UnitType.archer, 7, 9, 6), ...block(UnitType.knight, 6, 12, 2),
      ...block(UnitType.archer, 1, 4, 6),
    ], techs: steppeTechs, stock: stock(wood: 300, stone: 100, iron: 100, food: 2900)),
    directed('tatars', 'Tatars', [
      ...block(UnitType.rider, 26, 7, 9, width: 2, tag: 'army'), ...block(UnitType.archer, 28, 8, 6, tag: 'army'),
      ...block(UnitType.soldierTroop, 29, 10, 3, tag: 'army'),
    ], quietRounds: 0, otherwise: const Assault()),
    directed('tents', 'Tatar camp', [
      house(36, 10), house(36, 12), house(37, 9),
      ...block(UnitType.soldierTroop, 35, 9, 4, tag: 'tents'),
    ]),
    directed('band', 'Returning band', const [], quietRounds: 0, otherwise: const Assault()),
  ],
  // The camp stands at peace until the army is broken: it cannot be taken first.
  wars: warWith(['tatars', 'band']),
  alliances: const [Alliance(['tatars', 'tents', 'band'])],
  objectives: Objectives(
    places: const [
      NamedPlace('tatar_camp', 36, 10, stages: {'tents'}),
    ],
    stages: const [
      Stage('army', [Goal('army', Fired('broken'))]),
      Stage('tents', [Goal('tents', Not(HeldPlace(36, 10, side: 'tents')))], triggers: [
        Trigger('band', StageAge(0), [
          Spawn('band', [
            (UnitType.rider, 1, 2), (UnitType.rider, 2, 2), (UnitType.rider, 3, 2), (UnitType.rider, 4, 2),
            (UnitType.rider, 1, 3), (UnitType.rider, 2, 3), (UnitType.rider, 3, 3), (UnitType.rider, 4, 3),
          ], tag: 'band'),
        ], warning: 2),
      ]),
    ],
    triggers: const [
      // The herds feed whoever goes for them before the battle is won, and cost the discipline star.
      Trigger('looted', AllOf([InStage('army'), Units(area: Area(24, 19, 28, 21))]), [Give({ResourceType.food: 400})]),
      Trigger('broken', GroupBroken({'army'}, fewerThan: 5), [Rout({'army'}), SetRelation('tents', DiplomaticStatus.war)]),
    ],
    defeat: const [Not(Units())],
    roundLimit: 45,
    stars: const [
      Goal('discipline', Not(Fired('looted'))),
      Goal('few', LostAtMost(8, units: {UnitType.rider, UnitType.archer, UnitType.knight, UnitType.commander})),
    ],
    locks: steppeAge,
    hints: const [Hint('lure', InStage('army'))],
  ),
);
