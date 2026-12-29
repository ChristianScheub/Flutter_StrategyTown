import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'kit.dart';

/// Everything on the near side of the river.
const _across = Area(1, 1, 13, 24);

/// 8. The Chemin des Dames, May 1918: fall back over the river, then silence the gas guns that follow.
final chemin = mission(
  id: 'foch_08',
  title: 'The Chemin des Dames',
  rows: (Sketch(42, 26)
        ..water(14, 1, 15, 24)
        ..grass(14, 8, 15, 8)
        ..grass(14, 18, 15, 18)
        ..forest(3, 2, 8, 4))
      .rows,
  sides: [
    player([
      library(3, 13),
      unit(UnitType.commander, 20, 13, 'army'),
      ...army(UnitType.soldierTroop, 22, 4, 11, wide: 2),
      ...army(UnitType.soldierTroop, 22, 15, 11, wide: 2),
      ...army(UnitType.machineGunTeam, 20, 7, 5, wide: 1),
      ...army(UnitType.cannon, 19, 14, 4, wide: 1),
      ...army(UnitType.dragoon, 23, 12, 3, wide: 1),
    ], techs: ww1Techs, stock: stock(wood: 0, stone: 0, iron: 0, food: 6500)),
    // They help at the river.
    directed('americans', 'Americans', const [], techs: ww1Techs, quietRounds: 0, otherwise: const Stand()),
    // The pursuit attacks as soon as it is there.
    directed('seventh', 'Seventh Army', const [], techs: ww1Techs, quietRounds: 0, otherwise: const Assault()),
    // The gas guns follow the army: they are not on the field before it is back over the river.
    // The gas guns fire from where they are once they have come up.
    directed('gas', 'Gas battery', const [], techs: ww1Techs, otherwise: const Stand()),
  ],
  wars: const [
    War([you, 'seventh']), War([you, 'gas']), War(['americans', 'seventh']), War(['americans', 'gas']),
  ],
  alliances: const [Alliance([you, 'americans']), Alliance(['seventh', 'gas'])],
  objectives: Objectives(
    places: const [
      NamedPlace('across_river', 12, 8, stages: {'back'}),
    ],
    stages: [
      const Stage('back', [Goal('back', GroupIn({'army'}, _across, min: 14))]),
      Stage('gas', const [Goal('gas', GroupBeaten('gas'))], triggers: [
        Trigger('guns', const InStage('gas'), warning: 2, [
          Spawn('gas', [for (final y in const [9, 13, 17]) (UnitType.gasArtillery, 39, y)], tag: 'gas'),
          Spawn('gas', wave(UnitType.soldierTroop, 38, 11, 4, wide: 1), tag: 'escort'),
        ]),
        Trigger('americans', const InStage('gas'), warning: 2, [
          Spawn('americans', [
            ...wave(UnitType.soldierTroop, 1, 6, 8, wide: 2), ...wave(UnitType.soldierTroop, 1, 16, 6, wide: 2),
            ...wave(UnitType.machineGunTeam, 1, 12, 2, wide: 1),
          ], tag: 'americans'),
        ]),
      ]),
    ],
    triggers: [
      // The Seventh Army follows the broken line over the far edge.
      Trigger('pursuit', const RoundReached(1), warning: 2, [
        Spawn('seventh', [
          ...wave(UnitType.soldierTroop, 39, 6, 14, wide: 2), ...wave(UnitType.soldierTroop, 39, 13, 14, wide: 2),
          ...wave(UnitType.machineGunTeam, 38, 8, 4, wide: 1), ...wave(UnitType.howitzer, 38, 20, 2, wide: 1),
          ...wave(UnitType.dragoon, 38, 12, 4, wide: 1),
        ], tag: 'seventh'),
      ]),
    ],
    orders: const [
      Order('americans', Advance(Area(28, 9, 36, 17))),
      Order('gas', Advance(Area(20, 8, 26, 18)), when: AnyOf([InStage('gas'), GroupStruck({'gas'})])),
    ],
    defeat: const [
      AllOf([InStage('back'), Not(GroupLeft({'army'}, min: 14))]),
      Not(Units(types: {UnitType.commander})),
    ],
    roundLimit: 60,
    stars: const [Goal('army', GroupLeft({'army'}, min: 22)), Goal('fast', ByRound(30))],
    locks: ww1Locks,
    hints: const [Hint('gas', InStage('gas'))],
  ),
);
