import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import '../ww1/kit.dart';
import 'kit.dart';

/// Where the fishing boats with the townspeople are safe, the port with the tiles around it, and the army that breaks.
const _safe = Area(8, 1, 14, 6);
const _port = (38, 12);
const _beside = Area(33, 9, 39, 16);
const _fleesBelow = 14;
const _middleIsland = Area(19, 12, 21, 14);

/// 10. Port Ambry: blind the radar, hold the fleet while the townspeople leave, then land, stop the rocket launchers,
/// reach the port and put the siege army to flight.
final portAmbry = mission(
  id: 'varga_10',
  title: 'Port Ambry',
  rows: (Sketch(44, 28)
        ..water(8, 1, 27, 26)
        ..grass(19, 4, 21, 6)
        ..grass(19, 12, 21, 14)
        ..grass(19, 21, 21, 23)
        ..water(36, 18, 42, 26)
        // No way round by sea: hills close the edge of the map behind the siege.
        ..mountain(28, 0, 43, 0)
        ..mountain(43, 0, 43, 17)
        ..mountain(28, 27, 35, 27)
        ..food(1, 8, 2, 10))
      .rows,
  sides: [
    player([
      city(4, 14, level: 4), library(3, 14), barracks(4, 12), Piece.building(BuildingType.airfield, 6, 16, level: 10), Piece.building(BuildingType.harbour, 7, 10),
      farm(2, 11), farm(2, 13), farm(2, 15), farm(2, 17),
      unit(UnitType.commander, 5, 14, 'commander'),
      Piece.unit(UnitType.carrier, 8, 6),
      for (final y in const [7, 11, 17, 21]) Piece.unit(UnitType.destroyer, 11, y),
      for (final y in const [9, 13, 19]) Piece.unit(UnitType.warship, 12, y),
      Piece.unit(UnitType.unmannedSubmarine, 13, 8), Piece.unit(UnitType.unmannedSubmarine, 13, 20),
      Piece.unit(UnitType.stealthFighter, 6, 16), Piece.unit(UnitType.stealthFighter, 6, 15), Piece.unit(UnitType.stealthFighter, 6, 17), Piece.unit(UnitType.stealthFighter, 5, 16),
      Piece.unit(UnitType.stealthBomber, 6, 18), Piece.unit(UnitType.stealthBomber, 5, 18), Piece.unit(UnitType.stealthBomber, 5, 17),
      Piece.unit(UnitType.awacs, 6, 19), Piece.unit(UnitType.awacs, 5, 19),
      ...block(UnitType.combatDrone, 3, 3, 6, wide: 3), ...block(UnitType.reconDrone, 3, 6, 3, wide: 3),
      ...army(UnitType.marines, 4, 21, 14, wide: 3),
      ...army(UnitType.mainBattleTank, 2, 20, 8, wide: 2),
      for (var i = 0; i < 4; i++) Piece.unit(UnitType.attackHelicopter, 3 + i, 9),
      for (final y in const [21, 23, 25]) Piece.unit(UnitType.cruiser, 8, y, tag: 'boat'),
      for (final y in const [22, 24]) Piece.unit(UnitType.scoutBoat, 8, y, tag: 'boat'),
      for (var i = 0; i < 8; i++) Piece.unit(UnitType.fishingBoat, 26 + i % 2, 15 + i ~/ 2, tag: 'people'),
    ], techs: modernTechs, stock: stock(wood: 600, stone: 600, iron: 600, food: 30000)),
    // They hold the port from where they stand. With room to step out they fight the siege army down by themselves.
    directed('ambry', 'Coast Defence', [
      house(_port.$1, _port.$2),
      ...block(UnitType.motorizedInfantry, 39, 9, 12, wide: 3), ...block(UnitType.samLauncher, 41, 14, 3, wide: 1),
    ], techs: modernTechs, quietRounds: 0, otherwise: const Stand()),
    // The stations never move.
    directed('radar', 'Radar stations', [
      for (final y in const [5, 13, 22]) Piece.unit(UnitType.mobileRadar, 19, y, tag: 'radar'),
      for (final y in const [4, 12, 21]) Piece.unit(UnitType.samLauncher, 21, y),
      for (final y in const [6, 14, 23]) Piece.unit(UnitType.mobileFlak, 21, y),
    ], techs: modernTechs, otherwise: const Stand()),
    // Attacks as soon as it is there.
    directed('navy', "Korr's fleet", const [], techs: modernTechs, quietRounds: 0, otherwise: const Assault()),
    // The ring and the staff stay where they are but for the orders below. The coast defence stands four tiles off, so only
    // who comes nearer wakes them.
    directed('siege', 'Siege army', [
      ...block(UnitType.motorizedInfantry, 30, 7, 16, wide: 2, tag: 'ring'),
      ...block(UnitType.mainBattleTank, 33, 5, 6, wide: 2, tag: 'ring'),
      ...block(UnitType.howitzer, 34, 20, 2, wide: 2, tag: 'ring'),
      // Their general and his staff, far behind the siege lines: out of reach of a strike from the sea.
      Piece.building(BuildingType.fortress, 42, 1, level: 6),
      Piece.unit(UnitType.commander, 42, 1, tag: 'general'),
      Piece.unit(UnitType.samLauncher, 41, 1, tag: 'staff'), Piece.unit(UnitType.samLauncher, 42, 2, tag: 'staff'),
      Piece.unit(UnitType.mobileRadar, 41, 2, tag: 'staff'),
    ], techs: modernTechs, near: 3, otherwise: const Stand()),
    // The launchers stay at their site.
    directed('battery', 'Rocket battery', [
      for (final y in const [3, 4, 5]) Piece.unit(UnitType.rocketLauncher, 38, y, tag: 'rockets'),
      ...block(UnitType.motorizedInfantry, 37, 2, 3, wide: 1),
    ], techs: modernTechs, near: 4, otherwise: const Stand()),
    // It waits until the landing begins, striking back at who comes near, and then only leaves. Ships farther out can
    // shell it: no man on foot reaches them.
    directed('convoy', 'Retreating column', [...block(UnitType.motorizedInfantry, 29, 23, 8, wide: 4, tag: 'convoy')], techs: modernTechs, otherwise: const Stand()),
  ],
  wars: const [
    War([you, 'radar']), War([you, 'navy']), War([you, 'siege']), War([you, 'battery']), War([you, 'convoy']),
    War(['ambry', 'siege']), War(['ambry', 'battery']), War(['ambry', 'radar']), War(['ambry', 'navy']),
  ],
  alliances: const [Alliance([you, 'ambry'])],
  objectives: Objectives(
    places: const [
      NamedPlace('radar_north', 19, 5, stages: {'blind'}),
      NamedPlace('radar_middle', 19, 13, stages: {'blind'}),
      NamedPlace('radar_south', 19, 22, stages: {'blind'}),
      NamedPlace('safety', 11, 3, stages: {'corridor'}),
      NamedPlace('launchers', 38, 4, stages: {'port'}),
      NamedPlace('allies', 38, 12, stages: {'port'}),
    ],
    stages: [
      const Stage('blind', [Goal('blind', GroupBeaten('radar'))]),
      Stage('corridor', const [Goal('corridor', AllOf([GroupIn({'people'}, _safe, min: 6), GroupBeaten('swarm'), GroupBeaten('armada')]))], triggers: [
        Trigger('waves', const InStage('corridor'), [
          Spawn('navy', [...wave(UnitType.warship, 14, 26, 2, wide: 2), ...wave(UnitType.submarine, 16, 26, 2, wide: 2)], tag: 'armada'),
          Spawn('navy', [...wave(UnitType.seaDrone, 14, 1, 6, wide: 6)], tag: 'swarm'),
        ], warning: 2),
      ]),
      Stage('port', [
        Goal('port', AllOf([const GroupBeaten('rockets'), Units(types: landFighters, area: _beside, min: 3)])),
        // Nobody reaches the port past the siege army: it has to be fought until it flees.
        const Goal('siege', Fired('break')),
      ]),
    ],
    triggers: const [
      // With the radars blind and no gun left on the middle island, the engineers lay a strip there.
      Trigger('strip', AllOf([Not(InStage('blind')), Not(Units(side: 'radar', area: _middleIsland))]), [Lay(20, 13, level: 6)]),
      // The army flees when it is too small, in any act. His fall counts in the last act, and only once the army has
      // been fought: no strike from the air ends the battle before it began.
      Trigger('break', AnyOf([
        GroupBroken({'ring'}, fewerThan: _fleesBelow),
        AllOf([InStage('port'), GroupBeaten('general')]),
      ]), [
        Rout({'ring', 'general'}),
      ]),
    ],
    orders: [
      // The siege army does not wait to be rolled up: some rounds after the landing it comes for the beach.
      Order('siege', Assault(), groups: {'ring'}, when: AnyOf([AllOf([InStage('port'), StageAge(12)]), GroupStruck({'ring'})])),
      Order('convoy', Flee(Area(28, 25, 34, 26)), when: InStage('port')),
      // While it waits it drives at whoever comes up to it or shoots at it, and no further than one tile.
      garrison('convoy', Area(29, 23, 32, 24), groups: {'convoy'}),
    ],
    named: {'people'},
    defeat: const [
      Not(GroupLeft({'people'}, min: 6)),
      Not(Units(types: {UnitType.carrier})),
      Not(Units(types: {UnitType.commander})),
    ],
    roundLimit: 90,
    stars: const [Goal('people', GroupLeft({'people'}, min: 8)), Goal('spare', GroupLeft({'convoy'}, min: 4))],
    locks: modernLocks,
    notices: const [Notice('strip', Fired('strip'), at: Position(x: 20, y: 13))],
    hints: const [
      Hint('stealth', InStage('blind')),
      // The boats get no orders by themselves: the second act asks for them.
      Hint('boats', InStage('corridor'), at: Position(x: 11, y: 3), done: GroupIn({'people'}, _safe, min: 6)),
    ],
    battle: Battle(
      side: 'siege',
      army: {'ring'},
      general: 'general',
      fleesBelow: _fleesBelow,
      breaks: 'break',
      generalFrom: 'port',
      places: {
        'blind': const [Position(x: 20, y: 5), Position(x: 20, y: 13), Position(x: 20, y: 22)],
        'corridor': const [Position(x: 11, y: 3)],
        'port': [Position(x: _port.$1, y: _port.$2)],
      },
    ),
  ),
);
