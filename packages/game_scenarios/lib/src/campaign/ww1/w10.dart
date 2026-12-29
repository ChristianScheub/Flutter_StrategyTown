import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import 'kit.dart';

/// Where the tanks draw up before the attack.
const _startLine = Area(11, 4, 15, 26);

/// Where the reserve in the Argonne hides.
const _argonne = Area(29, 1, 33, 8);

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
      // The enemy hits harder than it used to: more men for the player.
      for (final (x, y) in const [(5, 21), (5, 20), (5, 22), (6, 24)]) Piece.unit(UnitType.howitzer, x, y, tag: 'army'),
    ], techs: ww1Techs, stock: stock(wood: 600, stone: 600, iron: 600, food: 20000)),
    // They advance only after the visit to their headquarters.
    directed('british', 'British', [
      house(_haig.$1, _haig.$2), ...block(UnitType.soldierTroop, 11, 1, 14, wide: 7), ...block(UnitType.tank, 18, 1, 3), ...block(UnitType.cannon, 11, 3, 2),
    ], techs: ww1Techs, quietRounds: 0, otherwise: const Stand()),
    // They advance only after the visit to their headquarters.
    directed('americans', 'Americans', [
      house(_pershing.$1, _pershing.$2), ...block(UnitType.soldierTroop, 11, 27, 18, wide: 9), ...block(UnitType.machineGunTeam, 9, 28, 2, wide: 2),
    ], techs: ww1Techs, quietRounds: 0, otherwise: const Stand()),
    // The line and the fortress are held; whatever moves has an order.
    directed('army', 'Army Group', [
      for (final (x, y) in _pillboxes) tower(x, y),
      for (final (x, y) in _pillboxes) ...[Piece.unit(UnitType.machineGunTeam, x + 1, y - 1, tag: 'amiens'), Piece.unit(UnitType.machineGunTeam, x + 1, y + 1, tag: 'amiens')],
      ...block(UnitType.soldierTroop, 24, 8, 16, wide: 2, tag: 'amiens'),
      Piece.unit(UnitType.cannon, 25, 17, tag: 'amiens'), Piece.unit(UnitType.cannon, 25, 19, tag: 'amiens'),
      fortress(_fortress.$1, _fortress.$2),
      ...wallLine(38, 12, 18, gaps: {15}),
      Piece.unit(UnitType.commander, 45, 15, tag: 'general'),
      for (final (x, y) in const [(45, 11), (45, 19), (46, 15)]) Piece.unit(UnitType.machineGunTeam, x, y, tag: 'garrison'),
      for (final y in const [11, 13, 14, 16, 17, 19]) Piece.unit(UnitType.machineGunTeam, 39, y, tag: 'garrison'),
      ...block(UnitType.soldierTroop, 40, 12, 8, wide: 1, tag: 'garrison'),
      ...block(UnitType.soldierTroop, 42, 17, 6, wide: 2, tag: 'garrison'),
      for (final y in const [10, 20]) Piece.unit(UnitType.gasArtillery, 42, y, tag: 'garrison'),
      // The reserve hidden in the Argonne.
      ...block(UnitType.soldierTroop, 30, 1, 16, wide: 4, tag: 'argonne'),
      ...block(UnitType.machineGunTeam, 31, 6, 3, wide: 3, tag: 'argonne'),
      ...block(UnitType.dragoon, 30, 7, 4, tag: 'argonne'),
    ], techs: ww1Techs, otherwise: const Stand()),
  ],
  wars: const [War([you, 'army']), War(['british', 'army']), War(['americans', 'army'])],
  alliances: const [Alliance([you, 'british']), Alliance([you, 'americans']), Alliance(['british', 'americans'])],
  objectives: Objectives(
    places: const [
      NamedPlace('start_line', 13, 15, stages: {'deploy'}),
      NamedPlace('pillbox_1', 21, 7, stages: {'battle'}),
      NamedPlace('pillbox_2', 21, 12, stages: {'battle'}),
      NamedPlace('pillbox_3', 21, 18, stages: {'battle'}),
      NamedPlace('pillbox_4', 21, 23, stages: {'battle'}),
      NamedPlace('argonne', 30, 4, stages: {'battle'}),
      NamedPlace('hindenburg', 41, 15, stages: {'decision'}),
      NamedPlace('british_hq', 8, 3),
      NamedPlace('american_hq', 8, 27),
    ],
    cityNames: const [CityName(5, 15, 'Amiens')],
    stages: [
      const Stage('deploy', [Goal('deploy', GroupIn({'tanks'}, _startLine, min: 6))]),
      Stage('battle', [
        Goal('pillboxes', AllOf([for (final (x, y) in _pillboxes) Not(HeldPlace(x, y, side: 'army'))])),
        const Goal('argonne', GroupBeaten('argonne')),
      ], triggers: [
        const Trigger('argonne', InStage('battle'), []),
      ]),
      const Stage('decision', [Goal('line', AnyOf([Not(HeldPlace(41, 15, side: 'army')), Fired('break')]))]),
    ],
    triggers: [
      // While the army is forward, the last reserve goes for the city.
      Trigger('lastReserve', const AllOf([InStage('battle'), StageAge(2), Not(Fired('break'))]), warning: 2, [
        Spawn('army', [...wave(UnitType.soldierTroop, 1, 3, 18, wide: 3), ...wave(UnitType.soldierTroop, 1, 20, 18, wide: 3), ...wave(UnitType.dragoon, 1, 26, 6, wide: 3)], tag: 'last'),
      ]),
      Trigger('counter', AllOf([InStage('battle'), AnyOf([for (final (x, y) in _pillboxes) Not(HeldPlace(x, y, side: 'army'))])]), const []),
      const Trigger('haig', GroupIn({'commander'}, Area(6, 1, 10, 5)), []),
      const Trigger('pershing', GroupIn({'commander'}, Area(6, 25, 10, 29)), []),
      // The size of the garrison counts in every act, the general only in the last.
      const Trigger('break', AnyOf([GroupBroken({'garrison'}, fewerThan: _fleesBelow), AllOf([InStage('decision'), GroupBeaten('general')])]), [
        Rout({'garrison', 'general', 'last'}),
      ]),
    ],
    orders: [
      // Shot at by guns that no army covers, the line and the fortress come out after them.
      Order('army', const Assault(), groups: {'garrison'}, when: gunsAlone('garrison', const Area(30, 1, 46, 28))),
      Order('army', const Assault(), groups: {'amiens'}, when: gunsAlone('amiens', const Area(15, 1, 46, 28))),
      const Order('british', Advance(Area(19, 5, 25, 11)), when: Fired('haig')),
      const Order('americans', Advance(Area(19, 19, 25, 25)), when: Fired('pershing')),
      const Order('army', Hold(_argonne), groups: {'argonne'}, when: Not(AnyOf([Fired('argonne'), GroupStruck({'argonne'})]))),
      const Order('army', Assault(), groups: {'argonne', 'last'}),
      // A fallen pillbox brings the army before Amiens forward.
      const Order('army', Assault(), groups: {'amiens'}, when: AnyOf([Fired('counter'), GroupStruck({'amiens'})])),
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
