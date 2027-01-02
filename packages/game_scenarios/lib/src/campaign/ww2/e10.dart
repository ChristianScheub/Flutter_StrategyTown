import 'package:game_core/game_core.dart';

import '../mission_kit.dart';
import '../sketch.dart';
import '../ww1/kit.dart';
import 'kit.dart';

/// The six bunkers of the three beaches.
const _bunkers = [(14, 4), (14, 7), (14, 14), (14, 17), (14, 24), (14, 27)];
const _port = (26, 4);

/// The player's airfields: on the coast, each opposite one of the beaches, else the aircraft reach next to nothing. They
/// start in the middle and can be moved to the other two.
const _airfield = (7, 18), _spareAirfields = [(7, 5), (7, 26)];
const _gap = Area(37, 20, 40, 26);

/// The strip of beach where the British and Canadians stand from the first round.
const _thirdBeach = Area(12, 19, 13, 30);

/// The army that breaks: fewer of the hedgerow army and the armoured reserve than this and they flee.
const _fleesBelow = 12;

/// 10. Normandy, June to August 1944: land on three beaches, take Cherbourg, close the gap at Falaise.
final normandy = mission(
  id: 'ike_10',
  title: 'Normandy',
  rows: (Sketch(48, 32)
        ..water(8, 1, 11, 30)
        ..water(28, 1, 46, 2)
        ..forest(18, 8, 20, 12)
        ..forest(18, 18, 20, 22)
        ..forest(22, 14, 23, 17)
        ..food(2, 12, 3, 20))
      .rows,
  sides: [
    player([
      city(4, 16, level: 4), library(3, 16), barracks(4, 14), Piece.building(BuildingType.airfield, _airfield.$1, _airfield.$2, level: 4),
      for (final (x, y) in _spareAirfields) Piece.building(BuildingType.airfield, x, y),
      Piece.building(BuildingType.harbour, 7, 16), farm(2, 13), farm(2, 15), farm(2, 18), farm(3, 20),
      unit(UnitType.commander, 5, 16, 'army'),
      ...army(UnitType.marines, 6, 2, 6, wide: 2), ...army(UnitType.marines, 6, 6, 14, wide: 2),
      ...army(UnitType.motorizedInfantry, 5, 22, 10, wide: 2),
      ...army(UnitType.tank, 3, 22, 8, wide: 2),
      ...army(UnitType.howitzer, 3, 2, 4, wide: 2),
      for (var i = 0; i < 4; i++) Piece.unit(UnitType.fighter, _airfield.$1, _airfield.$2),
      for (var i = 0; i < 3; i++) Piece.unit(UnitType.bomber, _airfield.$1, _airfield.$2),
      for (final y in const [6, 16, 25]) Piece.unit(UnitType.warship, 10, y),
      for (final y in const [3, 8, 13, 18]) Piece.unit(UnitType.cruiser, 8, y, tag: 'boat'),
      for (final y in const [23, 28]) Piece.unit(UnitType.scoutBoat, 8, y, tag: 'boat'),
    ], techs: ww2Techs, stock: stock(wood: 600, stone: 600, iron: 600, food: 20000)),
    // Every unit of theirs is under an order.
    directed('british', 'British and Canadians', [
      // None of them stands beside a bunker: they wait for the order to advance.
      ...block(UnitType.motorizedInfantry, 12, 19, 8, wide: 2),
      for (final (x, y) in const [(12, 23), (12, 24), (12, 25), (13, 25), (12, 26), (13, 26)]) Piece.unit(UnitType.motorizedInfantry, x, y),
      Piece.unit(UnitType.tank, 12, 27), Piece.unit(UnitType.tank, 12, 28), ...block(UnitType.tank, 12, 29, 4, wide: 2),
    ], techs: ww2Techs, quietRounds: 0, otherwise: const Assault()),
    // They move to the gap.
    directed('french', 'French armour', const [], techs: ww2Techs, quietRounds: 0, otherwise: const Stand()),
    // They move to the gap.
    directed('polish', 'Polish armour', const [], techs: ww2Techs, quietRounds: 0, otherwise: const Stand()),
    // The bunkers and their crews.
    directed('beach', 'Coast defence', [
      for (final (x, y) in _bunkers) tower(x, y),
      for (final (x, y) in _bunkers) Piece.unit(UnitType.machineGunTeam, x + 1, y, tag: 'coast'),
      Piece.unit(UnitType.antiTankGun, 16, 6, tag: 'coast'), Piece.unit(UnitType.antiTankGun, 16, 15, tag: 'coast'),
      Piece.unit(UnitType.antiTankGun, 16, 25, tag: 'coast'),
    ], techs: ww2Techs, otherwise: const Stand(), near: 2),
    // Fortress and hedgerows are held; the armour and the general have their orders.
    directed('seventh', 'Seventh Army', [
      ...block(UnitType.motorizedInfantry, 21, 5, 6, wide: 1, tag: 'hedge'),
      ...block(UnitType.motorizedInfantry, 21, 13, 8, wide: 1, tag: 'hedge'),
      ...block(UnitType.motorizedInfantry, 21, 23, 6, wide: 1, tag: 'hedge'),
      ...block(UnitType.antiTankGun, 24, 12, 3, wide: 1, tag: 'hedge'),
      ...block(UnitType.howitzer, 26, 14, 2, wide: 1, tag: 'hedge'),
      fortress(_port.$1, _port.$2),
      Piece.unit(UnitType.commander, 27, 16, tag: 'general'),
      ...block(UnitType.soldierTroop, 28, 3, 6, wide: 3, tag: 'garrison'), ...block(UnitType.antiTankGun, 24, 4, 2, wide: 1, tag: 'garrison'),
    ], techs: ww2Techs, otherwise: const Stand()),
    // They wait, and flee or fight by their orders.
    directed('columns', 'Retreating columns', [
      house(38, 23), ...block(UnitType.motorizedInfantry, 30, 16, 14, wide: 2, tag: 'columns'),
    ], techs: ww2Techs, otherwise: const Stand()),
  ],
  wars: const [
    War([you, 'beach']), War([you, 'seventh']), War([you, 'columns']),
    War(['british', 'beach']), War(['british', 'seventh']), War(['french', 'columns']), War(['french', 'seventh']),
    War(['polish', 'columns']), War(['polish', 'seventh']),
  ],
  alliances: const [Alliance([you, 'british']), Alliance([you, 'french']), Alliance([you, 'polish'])],
  objectives: Objectives(
    places: const [
      NamedPlace('bunker_1', 14, 4, stages: {'beaches'}),
      NamedPlace('bunker_2', 14, 7, stages: {'beaches'}),
      NamedPlace('bunker_3', 14, 14, stages: {'beaches'}),
      NamedPlace('bunker_4', 14, 17, stages: {'beaches'}),
      NamedPlace('bunker_5', 14, 24, stages: {'beaches'}),
      NamedPlace('bunker_6', 14, 27, stages: {'beaches'}),
      NamedPlace('cherbourg', 26, 4, stages: {'port'}),
      NamedPlace('falaise_gap', 38, 23, stages: {'pocket'}),
    ],
    stages: [
      Stage('beaches', [Goal('beaches', AllOf([for (final (x, y) in _bunkers) Not(HeldPlace(x, y, side: 'beach'))]))]),
      Stage('port', [Goal('port', Not(HeldPlace(_port.$1, _port.$2, side: 'seventh')))], triggers: [
        // The armoured reserve drives in from the north and the east.
        Trigger('reserve', const AllOf([InStage('port'), Not(Fired('break'))]), [
          Spawn('seventh', [
            ...wave(UnitType.tank, 20, 1, 8, wide: 8), ...wave(UnitType.heavyTank, 24, 2, 4, wide: 4),
            ...wave(UnitType.motorizedInfantry, 45, 20, 6, wide: 2),
          ], tag: 'armour'),
        ], warning: 2),
      ]),
      Stage('pocket', const [
        Goal('pocket', Units(types: {UnitType.marines, UnitType.motorizedInfantry, UnitType.tank, UnitType.howitzer, UnitType.commander}, area: _gap, min: 8)),
      ], triggers: [
        Trigger('allies', const InStage('pocket'), [
          Spawn('french', [(UnitType.tank, 17, 30), (UnitType.tank, 18, 30), (UnitType.motorizedInfantry, 19, 30), (UnitType.motorizedInfantry, 20, 30)], tag: 'french'),
          Spawn('polish', [(UnitType.tank, 22, 30), (UnitType.tank, 23, 30), (UnitType.motorizedInfantry, 24, 30), (UnitType.motorizedInfantry, 25, 30)], tag: 'polish'),
        ], warning: 2),
      ]),
    ],
    triggers: const [
      // The size counts once the armour has arrived, the general's fall in the last act.
      Trigger('break', AllOf([Fired('reserve'), AnyOf([GroupBroken({'hedge', 'armour'}, fewerThan: _fleesBelow), AllOf([InStage('pocket'), GroupBeaten('general')])])]), [Rout({'hedge', 'armour', 'general'})]),
    ],
    orders: [
      const Order('british', Hold(_thirdBeach), when: Not(RoundReached(3))),
      const Order('british', Advance(Area(24, 20, 30, 26))),
      const Order('seventh', Assault(), groups: {'armour'}),
      const Order('seventh', Assault(), groups: {'hedge'}, when: GroupStruck({'hedge'})),
      const Order('seventh', Assault(), groups: {'garrison'}, when: GroupStruck({'garrison'})),
      const Order('beach', Assault(), when: GroupStruck({'coast'})),
      // Once his fall would break the army, their general gets away when he is shot at.
      const Order('seventh', Flee(Area(42, 14, 46, 18)), groups: {'general'}, when: AllOf([InStage('pocket'), GroupStruck({'general'})])),
      const Order('columns', Flee(Area(42, 26, 46, 30)), when: InStage('pocket')),
      // Shot at before the pocket, they do not wait to be picked off.
      const Order('columns', Assault(), when: GroupStruck({'columns'})),
      const Order('french', Advance(_gap)),
      const Order('polish', Advance(_gap)),
      // Until they are shot at, the crews and the men of the fortress meet whoever comes to them.
      garrison('beach', const Area(14, 4, 16, 27), groups: {'coast'}, leash: 0),
      garrison('seventh', const Area(24, 3, 30, 5), groups: {'garrison'}, leash: 0),
    ],
    defeat: const [Not(Units(min: 20)), Not(Units(types: {UnitType.commander}))],
    roundLimit: 100,
    stars: const [
      Goal('columns', GroupBroken({'columns'}, fewerThan: 5)),
      Goal('fast', ByRound(60)),
    ],
    locks: ww2Locks,
    hints: const [Hint('ships', InStage('beaches'))],
    battle: Battle(
      side: 'seventh',
      army: {'hedge', 'armour'},
      general: 'general',
      fleesBelow: _fleesBelow,
      breaks: 'break',
      waitsFor: 'reserve',
      generalFrom: 'pocket',
      places: {
        'beaches': [for (final (x, y) in _bunkers) Position(x: x, y: y)],
        'port': const [Position(x: 26, y: 4)],
        'pocket': const [Position(x: 38, y: 23)],
      },
    ),
  ),
);
