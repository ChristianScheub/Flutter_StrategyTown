import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'kit.dart';

/// Where the player's army has to be when it has got back over the river.
const _home = Area(1, 1, 7, 22);

/// The crossing, and the ground before it where a rearguard stands.
const _ford = Area(8, 11, 9, 12);
const _rear = Area(10, 8, 16, 16);

/// So many make a rearguard.
const _rearguard = 3;
const _unguarded = Not(Units(min: _rearguard, area: _rear));

/// The rounds between the corps being there with nobody before the crossing and the crossing being closed.
const _closingRounds = 4;

/// The ridge guard strikes back when its machine guns are hit, and in this round at the latest.
const _counterattack = 12;

/// 1. Lorraine, August 1914: the attack on the machine guns, and the way out when a corps comes out of the wood.
///
/// A river with one crossing lies behind the player. The ridge is wire (walls) with machine guns behind it; half of the
/// troops behind them come out to strike back. When the second machine gun is gone the flank corps is on its way through
/// the wood from the northern edge, and the army has to get back over the crossing. A rearguard before the crossing
/// draws the corps upon itself; without one the corps closes the crossing a few rounds after it is there.
final lorraine = mission(
  id: 'foch_01',
  title: 'Lorraine',
  rows: (Sketch(40, 24)
        ..water(8, 1, 9, 22)
        ..grass(8, 11, 9, 12)
        ..forest(15, 1, 27, 4)
        ..forest(22, 19, 27, 22))
      .rows,
  sides: [
    player([
      unit(UnitType.commander, 15, 12, 'army'),
      library(2, 12),
      ...army(UnitType.soldierTroop, 11, 8, 14),
      ...army(UnitType.cannon, 11, 13, 5, wide: 5),
      ...army(UnitType.dragoon, 11, 16, 3, wide: 3),
      // The enemy hits harder than it used to: more men for the player.
      for (final (x, y) in const [(10, 7), (11, 7), (12, 7), (13, 7), (10, 8)]) Piece.unit(UnitType.soldierTroop, x, y, tag: 'army'),
    ], techs: ww1Techs, stock: stock(wood: 0, stone: 0, iron: 0, food: 3000)),
    // Dug in behind the wire: it goes out only by its orders.
    directed('ridge', 'Ridge guard', [
      ...wallLine(29, 5, 18, gaps: {11, 12}),
      for (final y in const [8, 10, 13, 15]) Piece.unit(UnitType.machineGunTeam, 31, y, tag: 'mg'),
      ...block(UnitType.soldierTroop, 32, 7, 5, wide: 2, tag: 'ridge'),
      ...block(UnitType.soldierTroop, 32, 14, 5, wide: 2, tag: 'sortie'),
      Piece.unit(UnitType.cannon, 34, 10, tag: 'ridge'), Piece.unit(UnitType.cannon, 34, 13, tag: 'ridge'),
    ], techs: ww1Techs, otherwise: const Stand()),
    // The corps attacks as soon as it is there.
    directed('flank', 'Flank corps', const [], techs: ww1Techs, quietRounds: 0, otherwise: const Assault()),
  ],
  wars: warWith(['ridge', 'flank']),
  objectives: Objectives(
    places: const [
      NamedPlace('mg_wall', 31, 10, stages: {'guns'}),
      NamedPlace('over_crossing', 6, 11, stages: {'out'}),
    ],
    stages: [
      Stage('guns', const [Goal('guns', GroupBeaten('mg'))], triggers: [
        // The corps comes through the wood, over the northern edge.
        Trigger('flank', const GroupBroken({'mg'}, fewerThan: 3), warning: 2, [
          Spawn('flank', [...wave(UnitType.soldierTroop, 17, 1, 10, wide: 5), ...wave(UnitType.dragoon, 25, 1, 3, wide: 2)], tag: 'corps'),
        ]),
      ]),
      const Stage('out', [Goal('out', GroupIn({'army'}, _home, min: 12))]),
    ],
    triggers: const [
      Trigger('sortie', AnyOf([GroupStruck({'mg'}), RoundReached(_counterattack)]), []),
      // Nobody watches the crossing once the corps is there: a few rounds later it makes for the crossing and closes it.
      // Not before: the notice and those rounds are the time to get across or to send a rearguard.
      // (not where the crossing is closed already, as in a save from before there was a notice)
      Trigger('closing', AllOf([GroupLeft({'corps'}), Not(Fired('cut')), _unguarded]), [], warning: _closingRounds),
      // A rearguard that stands there when the time is up keeps the crossing open for good.
      Trigger('held', AllOf([Fired('closing'), Not(_unguarded)]), []),
      Trigger('cut', AllOf([Fired('closing'), Not(Fired('held')), GroupLeft({'corps'})]), []),
    ],
    orders: [
      // Shot at by guns that no troops cover, the ridge guard comes out after them.
      Order('ridge', const Assault(), when: gunsAlone('ridge', const Area(20, 1, 38, 22))),
      const Order('ridge', Assault(), groups: {'sortie'}, when: Fired('sortie')),
      // Else the role applies: it storms the nearest.
      const Order('flank', Hold(_ford), groups: {'corps'}, when: Fired('cut')),
    ],
    defeat: const [Not(GroupLeft({'army'}, min: 12)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 45,
    stars: const [Goal('army', GroupLeft({'army'}, min: 18)), Goal('fast', ByRound(36))],
    locks: ww1Locks,
    hints: const [
      // While the crossing is still open and nobody guards it: from the notice of the corps on.
      Hint('rearguard', AllOf([AnyOf([Announced('flank'), GroupLeft({'corps'})]), Not(Fired('cut')), Not(Fired('held')), _unguarded])),
      Hint('flank', Not(InStage('out'))),
    ],
    notices: const [
      Notice('sortie', AllOf([Fired('sortie'), GroupLeft({'sortie'})]), at: Position(x: 32, y: 14)),
      // Only in the round the time begins: its number of rounds is true then.
      Notice('closing', AllOf([Announced('closing'), Not(Announced('closing', within: _closingRounds - 1)), GroupLeft({'corps'})]),
          at: Position(x: 9, y: 11)),
      Notice('lastRound', AllOf([Announced('closing', within: 1), GroupLeft({'corps'}), _unguarded]), at: Position(x: 9, y: 11)),
    ],
  ),
);
