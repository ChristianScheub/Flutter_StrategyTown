import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import '../ww1/kit.dart';
import 'kit.dart';

const _station = (28, 11);
const _nearStation = Area(22, 6, 32, 17);
const _island = Area(13, 6, 32, 17);

/// 2. The radar island: land by boat, take the station, then sink the fleet that turns for the island.
final radarIsland = mission(
  id: 'varga_02',
  title: 'The Radar Island',
  rows: (Sketch(40, 24)
        ..water(8, 1, 38, 22)
        ..grass(13, 6, 32, 17))
      .rows,
  sides: [
    player([
      library(2, 12), airbase(4, 12),
      unit(UnitType.commander, 3, 12, 'commander'),
      ...army(UnitType.marines, 5, 4, 14, wide: 2),
      ...army(UnitType.mainBattleTank, 5, 14, 3, wide: 1),
      for (final y in const [6, 9, 12]) Piece.unit(UnitType.cruiser, 8, y, tag: 'boat'),
      for (final y in const [15, 17]) Piece.unit(UnitType.scoutBoat, 8, y, tag: 'boat'),
      Piece.unit(UnitType.carrier, 9, 3), Piece.unit(UnitType.destroyer, 10, 4), Piece.unit(UnitType.destroyer, 10, 20),
      Piece.unit(UnitType.attackHelicopter, 4, 12), Piece.unit(UnitType.attackHelicopter, 4, 13),
      Piece.unit(UnitType.stealthFighter, 4, 11), Piece.unit(UnitType.stealthFighter, 4, 10),
    ], techs: modernTechs, stock: stock(wood: 0, stone: 0, iron: 0, food: 8000)),
    // Holds its place; whatever moves has an order.
    directed('garrison', 'Island garrison', [
      house(_station.$1, _station.$2),
      ...block(UnitType.motorizedInfantry, 25, 8, 9, wide: 3, tag: 'garrison'), ...block(UnitType.motorizedInfantry, 25, 14, 3, wide: 3, tag: 'garrison'),
      for (final y in const [10, 12]) Piece.unit(UnitType.samLauncher, 29, y, tag: 'garrison'),
      Piece.unit(UnitType.mobileFlak, 27, 11, tag: 'garrison'), Piece.unit(UnitType.mobileFlak, 29, 9, tag: 'garrison'),
    ], techs: modernTechs, otherwise: const Stand()),
    // Attacks as soon as it is there.
    directed('korr', "Korr's fleet", const [], techs: modernTechs, quietRounds: 0, otherwise: const Assault()),
  ],
  wars: warWith(['garrison', 'korr']),
  objectives: Objectives(
    places: const [
      NamedPlace('radar_station', 28, 11, stages: {'radar'}),
    ],
    stages: [
      Stage('radar', [Goal('radar', Not(HeldPlace(_station.$1, _station.$2, side: 'garrison')))], triggers: [
        // Once men stand on the island the engineers lay a field there, out of reach of the garrison: from the
        // mainland the aircraft can hardly get anywhere.
        Trigger('strip', Units(types: landFighters, min: 3, area: _island), const [Lay(16, 11, level: 6)]),
      ]),
      Stage('fleet', const [Goal('fleet', GroupBeaten('fleet'))], triggers: [
        Trigger('turn', const InStage('fleet'), [
          Spawn('korr', [
            ...wave(UnitType.warship, 18, 1, 2, wide: 2), ...wave(UnitType.submarine, 18, 22, 1),
            ...wave(UnitType.seaDrone, 22, 22, 6, wide: 6),
          ], tag: 'fleet'),
        ], warning: 2),
      ]),
    ],
    // Troops near the station are counter-attacked. Shot at from further off, the garrison does not stand on the shore
    // and take it: it cannot reach a ship, so it falls back around the station, out of the reach of guns at sea.
    orders: const [
      Order('garrison', Assault(), groups: {'garrison'}, when: GroupIn({'army', 'commander'}, _nearStation)),
      Order('garrison', Hold(Area(26, 10, 29, 13)), groups: {'garrison'}, when: GroupStruck({'garrison'})),
    ],
    defeat: const [Not(Units(min: 8)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 60,
    stars: const [Goal('army', LostAtMost(8, units: [UnitType.marines, UnitType.mainBattleTank, UnitType.destroyer])), Goal('fast', ByRound(40))],
    locks: modernLocks,
    notices: const [Notice('strip', Fired('strip'), at: Position(x: 16, y: 11))],
    hints: const [Hint('flak', InStage('radar'))],
  ),
);
