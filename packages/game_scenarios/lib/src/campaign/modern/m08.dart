import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import '../ww1/kit.dart';
import 'kit.dart';

const _compound = (28, 11);

/// The player's coast, the whole western edge.
const _landing = Area(1, 1, 6, 22);

const _cells = [(27, 10), (27, 11), (27, 12), (26, 11)];

/// 8. Ninety minutes: raid the compound behind the air defences, free the aid workers and bring them to the coast
/// before the reserve closes the valley.
final rescue = mission(
  id: 'varga_08',
  title: 'Ninety Minutes',
  fogOfWar: true,
  rows: (Sketch(36, 24)
        ..forest(10, 2, 20, 8)
        ..forest(10, 15, 20, 21))
      .rows,
  sides: [
    player([
      library(2, 12), airbase(8, 12),
      unit(UnitType.commander, 3, 11, 'commander'),
      ...army(UnitType.specialForces, 6, 6, 8, wide: 2),
      ...army(UnitType.marines, 12, 9, 10, wide: 2),
      Piece.unit(UnitType.stealthFighter, 8, 10), Piece.unit(UnitType.stealthFighter, 8, 9), Piece.unit(UnitType.stealthFighter, 7, 10),
      Piece.unit(UnitType.stealthBomber, 8, 14), Piece.unit(UnitType.stealthBomber, 8, 15), Piece.unit(UnitType.stealthBomber, 7, 14),
      for (final y in const [11, 13, 16]) Piece.unit(UnitType.transportHelicopter, 9, y),
    ], techs: modernTechs, stock: stock(wood: 0, stone: 0, iron: 0, food: 9000)),
    // Holds its place; whatever moves has an order.
    directed('screen', 'Blocking force', [
      tower(_compound.$1, _compound.$2),
      for (final y in const [8, 14]) Piece.unit(UnitType.samLauncher, 27, y),
      for (final y in const [9, 13]) Piece.unit(UnitType.mobileFlak, 26, y),
      ...block(UnitType.motorizedInfantry, 25, 10, 4, wide: 1, tag: 'guards'),
    ], techs: modernTechs, otherwise: const Stand()),
    // Attacks as soon as it is there.
    directed('pursuit', 'Pursuit', const [], techs: modernTechs, quietRounds: 0, otherwise: const Assault()),
  ],
  wars: warWith(['screen', 'pursuit']),
  objectives: Objectives(
    orders: [
      // The air defence stays; the guards of the compound come out to whoever comes near.
      garrison('screen', const Area(25, 9, 29, 14), groups: {'guards'}, leash: 2),
    ],
    places: const [
      NamedPlace('tower', 28, 11, stages: {'compound'}),
      NamedPlace('your_coast', 4, 12, stages: {'out'}),
    ],
    named: {'workers'},
    stages: [
      // Taking the tower counts, and so does bringing it down.
      Stage('compound', [Goal('compound', AllOf([Not(HeldPlace(_compound.$1, _compound.$2, side: 'screen')), const GroupBeaten('guards')]))]),
      Stage('out', const [Goal('out', GroupIn({'workers'}, _landing, min: 3))], triggers: [
        // Named like its group: the screens show the workers waiting in the compound until it fires.
        Trigger('workers', const InStage('out'), [Spawn('you', [for (final (x, y) in _cells) (UnitType.farmer, x, y)], tag: 'workers')]),
        Trigger('chase', const InStage('out'), [
          Spawn('pursuit', [...wave(UnitType.mainBattleTank, 34, 2, 3, wide: 1), ...wave(UnitType.motorizedInfantry, 34, 16, 6, wide: 1)], tag: 'chasers'),
        ], warning: 2),
      ]),
    ],
    waiting: [for (final (x, y) in _cells) Waiting('workers', UnitType.farmer, x, y, goal: 'out')],
    triggers: [
      // Once the first men are through the forest the engineers lay a strip behind them: from the coast the
      // aircraft do not reach the compound.
      const Trigger('strip', Units(types: {UnitType.specialForces, UnitType.marines}, area: Area(14, 1, 36, 24)), [Lay(17, 12, level: 4)]),
      // The reserve closes the valley a few rounds after the prisoners are out, from both flanks over the map edge.
      Trigger('reserve', const AllOf([InStage('out'), StageAge(5)]), [
        Spawn('pursuit', [...wave(UnitType.mainBattleTank, 18, 1, 3, wide: 3), ...wave(UnitType.motorizedInfantry, 18, 21, 6, wide: 3)], tag: 'reserve'),
      ], warning: 2),
    ],
    defeat: const [
      AllOf([Fired('workers'), Not(GroupLeft({'workers'}, min: 3))]),
      Not(Units(types: {UnitType.commander})),
    ],
    roundLimit: 55,
    stars: const [Goal('workers', GroupLeft({'workers'}, min: 4)), Goal('fast', ByRound(30))],
    locks: modernLocks,
    notices: const [Notice('strip', Fired('strip'), at: Position(x: 17, y: 12))],
    hints: const [Hint('walk', InStage('compound'))],
  ),
);
