import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'kit.dart';

/// The tiles round the sluice house, where the lock keepers have to get.
const _sluice = Area(9, 2, 12, 5);

/// 4. The Yser, October 1914: bring the lock keepers to the sluice house, then deal with the howitzers the flood
/// leaves stranded on the dike. The Germans hold the ground before the sluice: the keepers who walk ahead are lost,
/// and the army that goes there first has to clear it.
final yser = mission(
  id: 'foch_04',
  title: 'The Yser',
  rows: (Sketch(42, 24)
        ..water(1, 1, 6, 22)
        ..water(14, 6, 14, 17)
        ..water(22, 20, 40, 21)
        ..grass(28, 20, 29, 21))
      .rows,
  sides: [
    player([
      library(9, 21),
      unit(UnitType.commander, 10, 19, 'army'),
      Piece.unit(UnitType.farmer, 9, 19, tag: 'keepers'), Piece.unit(UnitType.farmer, 9, 20, tag: 'keepers'),
      ...army(UnitType.soldierTroop, 11, 18, 14, wide: 7),
      ...army(UnitType.cannon, 11, 21, 3, wide: 3),
      ...army(UnitType.dragoon, 15, 21, 3, wide: 3),
      Piece.unit(UnitType.warship, 4, 6), Piece.unit(UnitType.warship, 4, 11), Piece.unit(UnitType.warship, 4, 16),
      house(10, 3),
    ], techs: ww1Techs, stock: stock(wood: 0, stone: 0, iron: 0, food: 4000)),
    // They hold the river line.
    directed('belgians', 'Belgian army', [
      ...block(UnitType.soldierTroop, 16, 8, 14, wide: 2), ...block(UnitType.machineGunTeam, 18, 9, 3, wide: 1),
    ], techs: ww1Techs, quietRounds: 0, otherwise: const Stand()),
    // They hold their ground.
    directed('british', 'British corps', [
      ...block(UnitType.soldierTroop, 16, 3, 14, wide: 5), Piece.unit(UnitType.cannon, 18, 6), Piece.unit(UnitType.cannon, 20, 6),
    ], techs: ww1Techs, quietRounds: 0, otherwise: const Stand()),
    // The Fourth Army attacks from the first round.
    directed('fourth', 'Fourth Army', [
      ...block(UnitType.soldierTroop, 32, 3, 30, wide: 3, tag: 'fourth'),
      ...block(UnitType.machineGunTeam, 36, 6, 4, wide: 1, tag: 'fourth'),
      ...block(UnitType.cannon, 36, 12, 3, wide: 1, tag: 'fourth'),
    ], techs: ww1Techs, quietRounds: 0, otherwise: const Assault()),
    // The guns on the dike and the post at the sluice stay where they are; the men who cover the guns come out to whoever
    // comes near. A cannon across the water can still shell the post: no man on foot gets over to it.
    directed('dike', 'Dike battery', [
      for (final x in const [31, 33, 35, 37]) Piece.unit(UnitType.howitzer, x, 18, tag: 'dike'),
      ...block(UnitType.soldierTroop, 32, 16, 4, tag: 'cover'), ...block(UnitType.machineGunTeam, 31, 17, 2, tag: 'cover'),
      // Storm troops of theirs have got to the sluice house first; the flood does not reach them.
      ...block(UnitType.machineGunTeam, 9, 6, 2, tag: 'post'),
      ...block(UnitType.soldierTroop, 9, 7, 8, wide: 4, tag: 'post'),
    ], techs: ww1Techs, near: 3, otherwise: const Stand()),
  ],
  wars: const [
    War([you, 'fourth']), War([you, 'dike']), War(['belgians', 'fourth']), War(['belgians', 'dike']),
    War(['british', 'fourth']), War(['british', 'dike']),
  ],
  alliances: const [Alliance([you, 'belgians']), Alliance([you, 'british']), Alliance(['belgians', 'british']), Alliance(['fourth', 'dike'])],
  objectives: Objectives(
    places: const [
      NamedPlace('sluice_house', 10, 3, stages: {'water'}),
      NamedPlace('howitzers', 33, 18, stages: {'out'}),
    ],
    named: {'keepers'},
    stages: [
      const Stage('water', [Goal('water', GroupIn({'keepers'}, _sluice, min: 2))], triggers: [
        Trigger('flood', GroupIn({'keepers'}, _sluice, min: 2), [Rout({'fourth'})]),
      ]),
      const Stage('out', [Goal('out', GroupBeaten('dike'))]),
    ],
    orders: [
      // Shot at by guns that no army covers, the post comes out.
      Order('dike', const Assault(), groups: {'post'}, when: gunsAlone('post', const Area(6, 1, 16, 14))),
      // The men on the dike meet whoever comes at the battery; with a shorter leash cannons shoot them unanswered.
      garrison('dike', const Area(31, 16, 37, 18), groups: {'cover'}, leash: 2),
      const Order('belgians', Hold(Area(15, 7, 19, 15))),
      const Order('british', Hold(Area(15, 2, 22, 7))),
    ],
    defeat: const [Not(GroupLeft({'keepers'}, min: 2)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 50,
    stars: const [
      Goal('allies', AllOf([Units(side: 'belgians'), Units(side: 'british')])),
      Goal('fleet', LostAtMost(0, units: [UnitType.warship])),
    ],
    locks: ww1Locks,
    hints: const [Hint('fleet', InStage('water'))],
  ),
);
