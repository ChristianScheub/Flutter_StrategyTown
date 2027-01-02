import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import '../ww1/kit.dart';
import 'kit.dart';

const _town = Area(14, 9, 18, 13);

/// 5. The wrong strike: the launchers are not in the market town. Look, call it off, and find the real ones before the
/// time is up. Striking the town means declaring war on civilians and loses the mission.
final wrongStrike = mission(
  id: 'varga_05',
  title: 'The Wrong Strike',
  fogOfWar: true,
  rows: (Sketch(36, 24)
        ..mountain(22, 1, 23, 8)
        ..mountain(22, 15, 23, 22))
      .rows,
  sides: [
    player([
      // The airfield is forward, within reach of the launchers: the troops have to screen it.
      library(2, 12), Piece.building(BuildingType.airfield, 10, 12, level: 10),
      unit(UnitType.commander, 3, 12, 'commander'),
      ...block(UnitType.reconDrone, 6, 8, 4, wide: 4, tag: 'eyes'),
      ...block(UnitType.combatDrone, 6, 15, 6, wide: 3, tag: 'eyes'),
      Piece.unit(UnitType.stealthBomber, 6, 10), Piece.unit(UnitType.stealthBomber, 7, 10), Piece.unit(UnitType.stealthBomber, 5, 10),
      ...army(UnitType.specialForces, 8, 12, 4, wide: 2),
      for (final x in const [4, 5, 6, 7]) Piece.unit(UnitType.attackHelicopter, x, 17),
      ...army(UnitType.motorizedInfantry, 8, 5, 6, wide: 2),
    ], techs: modernTechs, stock: stock(wood: 0, stone: 0, iron: 0, food: 7000)),
    // Holds its place; whatever moves has an order.
    directed('town', 'Market town', [
      house(16, 11), Piece.unit(UnitType.farmer, 15, 10), Piece.unit(UnitType.farmer, 17, 12),
    ], techs: modernTechs, otherwise: const Stand()),
    // Holds its place; whatever moves has an order.
    directed('launchers', 'Launcher group', [
      for (final (x, y) in [(18, 4), (18, 19), (19, 7), (19, 16)]) Piece.unit(UnitType.rocketLauncher, x, y, tag: 'launchers'),
      Piece.unit(UnitType.samLauncher, 19, 4, tag: 'airdefence'), Piece.unit(UnitType.samLauncher, 19, 19, tag: 'airdefence'),
      Piece.unit(UnitType.mobileFlak, 20, 11, tag: 'airdefence'),
    ], techs: modernTechs, otherwise: const Stand()),
    // Holds its place; whatever moves has an order.
    directed('screen', 'Guard detail', [
      ...block(UnitType.mainBattleTank, 25, 9, 3, wide: 1), ...block(UnitType.motorizedInfantry, 26, 9, 3, wide: 1),
    ], techs: modernTechs),
    // Attacks as soon as it is there.
    directed('flank', 'Flank column', const [], techs: modernTechs, quietRounds: 0, otherwise: const Assault()),
  ],
  wars: const [War([you, 'launchers']), War([you, 'screen']), War([you, 'flank'])],
  objectives: Objectives(
    orders: [
      // The launchers are batteries and stay; their screen comes out to whoever comes near.
      garrison('screen', const Area(25, 9, 26, 11), leash: 2),
    ],
    places: const [
      NamedPlace('market_town', 16, 11, stages: {'check'}),
    ],
    stages: [
      // A scouting flight over the town looks. With every drone shot down, a fighter on foot may go and look: the mission
      // never gets stuck.
      const Stage('check', [
        Goal('check', AnyOf([Scouted(_town), AllOf([Not(GroupLeft({'eyes'})), Units(area: _town)])])),
      ]),
      // The flank column has to be beaten too, however early the launchers were hit.
      const Stage('real', [Goal('real', GroupBeaten('launchers')), Goal('flank', GroupBeaten('column'))]),
    ],
    triggers: [
      Trigger('flank', const InStage('real'), [
        Spawn('flank', [...wave(UnitType.motorizedInfantry, 33, 6, 10, wide: 2), ...wave(UnitType.mainBattleTank, 34, 12, 3, wide: 1)], tag: 'column'),
      ], warning: 2),
    ],
    defeat: const [
      RelationIs('town', DiplomaticStatus.war),
      Not(Units(types: {UnitType.commander})),
    ],
    roundLimit: 45,
    stars: const [Goal('bombers', LostAtMost(2, units: [UnitType.stealthBomber])), Goal('fast', ByRound(28))],
    locks: modernLocks,
    notices: const [Notice('airfield', Not(RoundReached(2)), at: Position(x: 10, y: 12))],
    hints: const [Hint('town', InStage('check'))],
  ),
);
