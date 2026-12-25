import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'kit.dart';

/// Where the tanks draw up before the attack.
const _startLine = Area(11, 4, 15, 26);

/// The pillboxes before Amiens, the fortress on the Hindenburg Line.
const _pillboxes = [(21, 7), (21, 12), (21, 18), (21, 23)];
const _fortress = (41, 15);

/// The headquarters of the two allied armies.
const _haig = (8, 3);
const _pershing = (8, 27);

/// The army breaks when the garrison of the line has fewer fighters left than this, or its general falls.
const _fleesBelow = 8;

/// 10. The last offensive, August to November 1918: draw up before Amiens, break the pillboxes and the reserve in the
/// Argonne, then take the fortress on the Hindenburg Line. The two allied armies come in when the commander visits
/// their headquarters.
final lastOffensive = mission(
  id: 'foch_10',
  title: 'The Last Offensive',
  rows: (Sketch(48, 30)
        ..forest(27, 1, 33, 8)
        ..food(2, 10, 3, 19)
        ..water(36, 3, 36, 11)
        ..water(36, 19, 36, 27))
      .rows,
  sides: [
    player([
      city(5, 15, level: 4), library(4, 15), barracks(5, 13), Piece.building(BuildingType.airfield, 4, 17),
      farm(2, 11), farm(2, 13), farm(2, 16), farm(3, 18),
      unit(UnitType.commander, 8, 15, 'commander'),
      Piece.unit(UnitType.airship, 4, 17, tag: 'airship'),
      ...block(UnitType.tank, 8, 10, 8, wide: 2, tag: 'tanks'),
      ...army(UnitType.soldierTroop, 8, 17, 28, wide: 4),
      ...army(UnitType.machineGunTeam, 6, 10, 6, wide: 2),
      ...army(UnitType.cannon, 6, 19, 6, wide: 2),
      ...army(UnitType.howitzer, 6, 22, 4, wide: 2),
      ...army(UnitType.dragoon, 8, 24, 4),
    ], techs: ww1Techs, stock: stock(wood: 600, stone: 600, iron: 600, food: 20000)),
    scripted('british', 'British Fourth Army', SeatRole.guard, [
      house(_haig.$1, _haig.$2), ...block(UnitType.soldierTroop, 11, 1, 14, wide: 7), ...block(UnitType.tank, 18, 1, 3), ...block(UnitType.cannon, 11, 3, 2),
    ], ww1Techs, enemyFood),
    scripted('americans', 'American First Army', SeatRole.guard, [
      house(_pershing.$1, _pershing.$2), ...block(UnitType.soldierTroop, 11, 27, 18, wide: 9), ...block(UnitType.machineGunTeam, 9, 28, 2, wide: 2),
    ], ww1Techs, enemyFood),
    scripted('army', 'Army Group', SeatRole.guard, [
      for (final (x, y) in _pillboxes) tower(x, y),
      for (final (x, y) in _pillboxes) ...[Piece.unit(UnitType.machineGunTeam, x + 1, y - 1, tag: 'amiens'), Piece.unit(UnitType.machineGunTeam, x + 1, y + 1, tag: 'amiens')],
      ...block(UnitType.soldierTroop, 24, 8, 16, wide: 2, tag: 'amiens'),
      Piece.unit(UnitType.cannon, 25, 17, tag: 'amiens'), Piece.unit(UnitType.cannon, 25, 19, tag: 'amiens'),
      fortress(_fortress.$1, _fortress.$2),
      ...wallLine(38, 12, 18, gaps: {15}),
      Piece.unit(UnitType.commander, 43, 15, tag: 'general'),
      for (final y in const [11, 13, 14, 16, 17, 19]) Piece.unit(UnitType.machineGunTeam, 39, y, tag: 'garrison'),
      ...block(UnitType.soldierTroop, 40, 12, 8, wide: 1, tag: 'garrison'),
      ...block(UnitType.soldierTroop, 42, 17, 6, wide: 2, tag: 'garrison'),
      for (final y in const [10, 20]) Piece.unit(UnitType.gasArtillery, 42, y, tag: 'garrison'),
    ], ww1Techs, enemyFood),
  ],
  wars: const [War([you, 'army']), War(['british', 'army']), War(['americans', 'army'])],
  alliances: const [Alliance([you, 'british']), Alliance([you, 'americans']), Alliance(['british', 'americans'])],
  objectives: Objectives(
    stages: [
      const Stage('deploy', [Goal('deploy', GroupIn({'tanks'}, _startLine, min: 6))]),
      Stage('battle', [
        Goal('pillboxes', AllOf([for (final (x, y) in _pillboxes) Not(HeldPlace(x, y, side: 'army'))])),
        const Goal('argonne', GroupBeaten('argonne')),
      ], triggers: [
        Trigger('argonne', const InStage('battle'), [
          Spawn('army', [
            ...wave(UnitType.soldierTroop, 28, 2, 16, wide: 4), ...wave(UnitType.machineGunTeam, 32, 6, 3, wide: 3),
            ...wave(UnitType.dragoon, 28, 7, 4),
          ], tag: 'argonne'),
        ]),
      ]),
      const Stage('decision', [Goal('line', AnyOf([Not(HeldPlace(41, 15, side: 'army')), Fired('break')]))]),
    ],
    triggers: [
      // While the army is forward, the last reserve goes for the city.
      Trigger('lastReserve', const AllOf([InStage('battle'), StageAge(4)]), [
        Spawn('army', [...wave(UnitType.soldierTroop, 1, 3, 18, wide: 3), ...wave(UnitType.soldierTroop, 1, 20, 18, wide: 3), ...wave(UnitType.dragoon, 4, 20, 6, wide: 3)], tag: 'last'),
      ]),
      Trigger('counter', AllOf([InStage('battle'), AnyOf([for (final (x, y) in _pillboxes) Not(HeldPlace(x, y, side: 'army'))])]), const []),
      const Trigger('haig', GroupIn({'commander'}, Area(6, 1, 10, 5)), []),
      const Trigger('pershing', GroupIn({'commander'}, Area(6, 25, 10, 29)), []),
      const Trigger('break', AllOf([InStage('decision'), AnyOf([GroupBeaten('general'), GroupBroken({'garrison'}, fewerThan: _fleesBelow)])]), [
        Rout({'garrison', 'general', 'last'}),
      ]),
    ],
    orders: const [
      Order('british', Advance(Area(19, 5, 25, 11)), when: Fired('haig')),
      Order('americans', Advance(Area(19, 19, 25, 25)), when: Fired('pershing')),
      Order('army', Assault(), groups: {'argonne', 'last'}),
      // A fallen pillbox brings the army before Amiens forward.
      Order('army', Assault(), groups: {'amiens'}, when: Fired('counter')),
    ],
    defeat: const [Not(HeldPlace(5, 15)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 90,
    stars: const [
      Goal('allies', AllOf([Fired('haig'), Fired('pershing')])),
      Goal('fast', ByRound(55)),
    ],
    locks: ww1Locks,
    hints: const [
      Hint('headquarters', Not(Fired('haig')), at: Position(x: 8, y: 3)),
      Hint('pershing', Not(Fired('pershing')), at: Position(x: 8, y: 27)),
    ],
    battle: Battle(
      side: 'army',
      army: {'garrison'},
      general: 'general',
      fleesBelow: _fleesBelow,
      breaks: 'break',
      generalFrom: 'decision',
      places: {
        'deploy': const [Position(x: 13, y: 15)],
        'pillboxes': [for (final (x, y) in _pillboxes) Position(x: x, y: y)],
        'argonne': const [Position(x: 30, y: 4)],
        'line': const [Position(x: 41, y: 15)],
      },
    ),
  ),
);
