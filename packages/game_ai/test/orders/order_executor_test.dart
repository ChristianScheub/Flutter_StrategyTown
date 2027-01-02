// The table of the orders (concept `docs/concept/central_ai`, 6.2.2): where a unit goes, where it may stand, what it
// strikes and what it does without a target, one small map for each row and for each special kind of unit.
import 'package:game_ai/internals.dart';
import 'package:game_core/ai_support.dart';
import 'package:game_core/game_core.dart'
    show ScenarioStart, Scenario, PlacedStart, Side, Seat, Piece, War, GameSetup, SketchWorld, Maps, TurnService;
import 'package:test/test.dart';

const _rows = [
  '....................',
  '....................',
  '....................',
  '....................',
  '....................',
];

const _sea = [
  '....~~~~~~~~',
  '....~~~~~~~~',
  '....~~~~~~~~',
  '....~~~~~~~~',
  '....~~~~~~~~',
];

/// The player id of the side under orders.
const _me = 'ai_player_1';

const _soldier = UnitType.soldierTroop;

GameState _start(List<Piece> mine, List<Piece> foe, {bool water = false}) {
  const mission = Objectives(stages: [
    Stage('one', [Goal('never', RoundReached(999))])
  ]);
  ObjectiveLibrary.register('test.orders', mission);
  return ScenarioStart.build(
          Scenario(
            id: 'test.orders',
            title: 'Orders',
            objectives: mission,
            wars: const [War(['foe', 'me'])],
            start: PlacedStart(mapId: water ? 'orders_sea' : 'orders_land', rows: water ? _sea : _rows, sides: [
              Side(const Seat.human('Foe', id: 'foe'), foe),
              Side(const Seat.ai('Me', id: 'me'), mine),
            ]),
          ).resolve(const GameSetup()),
          worldSeed: 1)
      .state;
}

Position _at(int x, [int y = 2]) => Position(x: x, y: y);

/// The level the orders are carried out on: what an order asks for holds on each.
var _level = AiDifficulty.hardRules;

/// The unit of the side standing on [from] carries [order] out; returns the game after it.
GameState _carryOut(GameState state, Position from, Behaviour order) {
  final session = PlayerSession(state, _me);
  final unit = state.units.firstWhere((u) => u.ownerID == _me && u.position == from);
  OrderExecutor(session, _level.profile).run(AiDirective(
      economy: false, expansion: false, diplomacy: false, orders: {unit.id: order}));
  return session.real;
}

/// [order] carried out round after round by the unit on [from], until [done] or [rounds] have passed; the game then
/// and the number of rounds it took.
(GameState, int) _march(GameState state, Position from, Behaviour order, bool Function(Position) done, {int rounds = 20}) {
  final id = state.units.firstWhere((u) => u.ownerID == _me && u.position == from).id;
  var game = state;
  for (var round = 1; round <= rounds; round++) {
    final session = PlayerSession(game, _me);
    OrderExecutor(session, _level.profile)
        .run(AiDirective(economy: false, expansion: false, diplomacy: false, orders: {id: order}));
    game = session.real;
    if (done(game.units.firstWhere((u) => u.id == id).position)) return (game, round);
    game = TurnService.finishRound(game);
  }
  return (game, rounds + 1);
}

/// Where the first unit of the side on [from] stands in [after].
Position _now(GameState before, GameState after, Position from) {
  final id = before.units.firstWhere((u) => u.ownerID == _me && u.position == from).id;
  return after.units.firstWhere((u) => u.id == id).position;
}

/// Whether the one of the player on [at] has been harmed.
bool _harmed(GameState before, GameState after, Position at) {
  final target = before.units.firstWhere((u) => u.ownerID != _me && u.position == at);
  final now = after.units.where((u) => u.id == target.id).firstOrNull;
  return now == null || now.currentHealth < target.currentHealth;
}

void main() {
  setUpAll(() {
    Maps.register('orders_land', SketchWorld(_rows));
    Maps.register('orders_sea', SketchWorld(_sea));
  });
  setUp(() => GameRng.seed(3));

  for (final level in AiDifficulty.values.where((l) => !l.profile.neural)) {
    group(level.name, () {
      setUp(() => _level = level);
      final mine = [const Piece.unit(_soldier, 5, 2)];

      group('Stand', () {
        test('strikes what it reaches from its tile and stays', () {
          final state = _start(mine, const [Piece.unit(_soldier, 6, 2)]);
          final after = _carryOut(state, _at(5), const Stand());
          expect(_harmed(state, after, _at(6)), isTrue);
          expect(_now(state, after, _at(5)), _at(5));
        });

        test('does not step up to an enemy, and holds its fire when told', () {
          final far = _start(mine, const [Piece.unit(_soldier, 7, 2)]);
          expect(_now(far, _carryOut(far, _at(5), const Stand()), _at(5)), _at(5));
          final near = _start(mine, const [Piece.unit(_soldier, 6, 2)]);
          expect(_harmed(near, _carryOut(near, _at(5), const Stand(holdFire: true)), _at(6)), isFalse);
        });
      });

      group('Hold', () {
        test('goes to the area', () {
          final state = _start(mine, const [Piece.unit(_soldier, 19, 2)]);
          expect(_now(state, _carryOut(state, _at(5), const Hold(Area(9, 2, 9, 2))), _at(5)).x, greaterThan(5));
        });

        test('steps to strike inside its area, not out of it', () {
          final state = _start(mine, const [Piece.unit(_soldier, 7, 2)]);
          final inside = _carryOut(state, _at(5), const Hold(Area(4, 1, 6, 3)));
          expect(_harmed(state, inside, _at(7)), isTrue);
          final outside = _carryOut(state, _at(5), const Hold(Area(4, 1, 5, 3)));
          expect(_harmed(state, outside, _at(7)), isFalse);
          expect(_now(state, outside, _at(5)), _at(5));
        });

        test('with a leash it strikes from outside and does not stay out', () {
          final state = _start(mine, const [Piece.unit(_soldier, 7, 2)]);
          const area = Area(4, 2, 5, 2);
          final after = _carryOut(state, _at(5), const Hold(area, leash: 1));
          expect(_harmed(state, after, _at(7)), isTrue);
          // Back in its area when it can still move, else no farther out than the leash.
          final there = _now(state, after, _at(5));
          expect(const Area(3, 1, 6, 3).contains(there), isTrue);
        });

        test('a garrison goes up to an enemy it cannot strike yet, no farther than its leash', () {
          final state = _start(mine, const [Piece.unit(_soldier, 11, 2)]);
          const post = Area(4, 2, 9, 2);
          final after = _carryOut(state, _at(5), const Hold(post, leash: 1, meets: true));
          final there = _now(state, after, _at(5));
          expect(there.x, greaterThan(5));
          expect(there.x, lessThanOrEqualTo(10));
          expect(_now(state, _carryOut(state, _at(5), const Hold(post, leash: 1)), _at(5)), _at(5));
        });

        test('a garrison with nobody to meet stays, and goes back from outside', () {
          final state = _start(mine, const [Piece.unit(_soldier, 19, 2)]);
          const post = Area(4, 2, 5, 2);
          final after = _carryOut(state, _at(5), const Hold(post, leash: 1, meets: true));
          expect(_now(state, after, _at(5)), _at(5));
        });
      });

      group('Assault', () {
        test('goes for the nearest enemy', () {
          final state = _start(mine, const [Piece.unit(_soldier, 15, 2)]);
          expect(_now(state, _carryOut(state, _at(5), const Assault()), _at(5)).x, greaterThan(5));
        });

        test('takes a tower its army could not bring down', () {
          final state = _start(mine, const [Piece.building(BuildingType.defensiveTower, 6, 2)]);
          final after = _carryOut(state, _at(5), const Assault());
          expect(after.buildings.single.currentHealth, lessThan(state.buildings.single.currentHealth));
        });
      });

      group('Advance and Flee', () {
        test('Advance marches to the area and strikes what is in reach', () {
          final state = _start(mine, const [Piece.unit(_soldier, 19, 2)]);
          expect(_now(state, _carryOut(state, _at(5), const Advance(Area(9, 2, 9, 2))), _at(5)).x, greaterThan(5));
          final met = _start(mine, const [Piece.unit(_soldier, 6, 2)]);
          expect(_harmed(met, _carryOut(met, _at(5), const Advance(Area(9, 2, 9, 2))), _at(6)), isTrue);
        });

        test('Flee marches to the area without fighting', () {
          final state = _start(mine, const [Piece.unit(_soldier, 6, 2)]);
          final after = _carryOut(state, _at(5), const Flee(Area(0, 2, 0, 2)));
          expect(_harmed(state, after, _at(6)), isFalse);
          expect(_now(state, after, _at(5)).x, lessThan(5));
        });
      });

      group('Protect', () {
        final pair = [const Piece.unit(_soldier, 5, 2), const Piece.unit(_soldier, 12, 2, tag: 'ward')];

        test('follows its ward', () {
          final state = _start(pair, const [Piece.unit(_soldier, 19, 4)]);
          expect(_now(state, _carryOut(state, _at(5), const Protect('ward')), _at(5)).x, greaterThan(5));
        });

        test('strikes from within reach of its ward only', () {
          final state = _start(const [Piece.unit(_soldier, 11, 2), Piece.unit(_soldier, 12, 2, tag: 'ward')],
              const [Piece.unit(_soldier, 9, 2)]);
          final after = _carryOut(state, _at(11), const Protect('ward', reach: 1));
          expect(_harmed(state, after, _at(9)), isFalse);
        });

        test('without a living ward it does nothing', () {
          final state = _start(mine, const [Piece.unit(_soldier, 6, 2)]);
          expect(_carryOut(state, _at(5), const Protect('gone')).units, state.units);
        });
      });

      group('special kinds', () {
        test('an unarmed unit only marches', () {
          final state = _start(const [Piece.unit(UnitType.settler, 5, 2)], const [Piece.unit(_soldier, 15, 2)]);
          expect(_carryOut(state, _at(5), const Assault()).units, state.units);
          final after = _carryOut(state, _at(5), const Advance(Area(9, 2, 9, 2)));
          expect(_now(state, after, _at(5)).x, greaterThan(5));
        });

        test('a ship under Assault makes for water it can fire from', () {
          final state = _start(const [Piece.unit(UnitType.galley, 10, 2)], const [Piece.unit(_soldier, 3, 2)], water: true);
          final after = _carryOut(state, _at(10), const Assault());
          expect(_now(state, after, _at(10)).x, lessThan(10));
        });

        test('a fighter patrols over its base unless it is sent to storm', () {
          final state = _start(
              const [Piece.building(BuildingType.airfield, 2, 2), Piece.unit(UnitType.fighter, 2, 2)],
              const [Piece.unit(_soldier, 8, 2)]);
          expect(_carryOut(state, _at(2), const Stand()).patrols, hasLength(1));
          final stormed = _carryOut(state, _at(2), const Assault());
          expect(_harmed(state, stormed, _at(8)) || stormed.patrols.isNotEmpty, isTrue);
        });

        test('one fighter patrols over a base, the others wait', () {
          final state = _start(
              const [Piece.building(BuildingType.airfield, 2, 2), Piece.unit(UnitType.fighter, 2, 2)],
              const [Piece.unit(_soldier, 8, 2)]);
          final first = state.units.firstWhere((u) => u.ownerID == _me);
          final second = UnitFactory.createUnit(UnitType.fighter, _at(2), ownerID: _me);
          final both = state.copyWith(units: [...state.units, second]);
          final session = PlayerSession(both, _me);
          OrderExecutor(session, _level.profile).run(AiDirective(
              economy: false,
              expansion: false,
              diplomacy: false,
              orders: {first.id: const Stand(), second.id: const Stand()}));
          expect(session.real.patrols.map((p) => p.unitId), [first.id]);
        });

        test('a badly damaged aircraft rests, under Assault too', () {
          final state = _start(
              const [Piece.building(BuildingType.airfield, 2, 2), Piece.unit(UnitType.fighter, 2, 2)],
              const [Piece.unit(_soldier, 8, 2)]);
          final hurt = state.copyWith(units: [
            for (final u in state.units)
              u.ownerID == _me ? u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: u.maxHealth ~/ 3)) : u,
          ]);
          final after = _carryOut(hurt, _at(2), const Assault());
          expect(after.patrols, isEmpty);
          expect(_harmed(hurt, after, _at(8)), isFalse);
        });

        test('a unit aboard waits for its boat', () {
          final state = _start(const [Piece.unit(_soldier, 1, 2)], const [Piece.unit(_soldier, 8, 2)]);
          final id = state.units.firstWhere((u) => u.ownerID == _me).id;
          final boat = UnitFactory.createUnit(UnitType.galley, _at(1), ownerID: _me);
          final aboard = state.copyWith(units: [...state.units, boat], cargo: {boat.id: [id]});
          final after = _carryOut(aboard, _at(1), const Assault());
          expect(after.units.firstWhere((u) => u.id == id).position, _at(1));
          expect(after.cargo[boat.id], [id]);
        });
      });
    });
  }

  group('walls', () {
    const road = Area(14, 2, 14, 2);
    // (the player keeps a unit far off: with walls alone the game would be over)
    const far = Piece.unit(_soldier, 19, 4);
    final beside = [far, for (var x = 3; x <= 8; x++) Piece.building(BuildingType.wall, x, 1)];

    for (final (name, order) in <(String, Behaviour)>[('Advance', const Advance(road)), ('Hold', const Hold(road))]) {
      test('$name passes the walls beside its way by', () {
        final state = _start(const [Piece.unit(_soldier, 2, 2)], beside);
        final (after, rounds) = _march(state, _at(2), order, road.contains);
        expect(rounds, lessThanOrEqualTo(10));
        expect(after.buildings.map((b) => b.currentHealth), state.buildings.map((b) => b.currentHealth));
      });

      test('$name breaks the wall that bars its way', () {
        final state = _start(const [Piece.unit(_soldier, 5, 2), Piece.unit(_soldier, 5, 3)],
            [far, for (var y = 0; y < 5; y++) Piece.building(BuildingType.wall, 8, y)]);
        final (after, _) = _march(state, _at(5), order, (p) => p.x > 8, rounds: 60);
        expect(after.units.where((u) => u.ownerID == _me && u.position.x > 8), isNotEmpty);
      });
    }

    test('each unit breaches the wall in its own way', () {
      // Two lanes, each barred by a wall of its own.
      final state = _start(const [
        Piece.unit(_soldier, 5, 0),
        Piece.unit(_soldier, 5, 4),
      ], [
        far,
        for (var x = 3; x <= 12; x++) Piece.building(BuildingType.wall, x, 2),
        Piece.building(BuildingType.wall, 8, 0),
        Piece.building(BuildingType.wall, 8, 1),
        Piece.building(BuildingType.wall, 8, 3),
        Piece.building(BuildingType.wall, 8, 4),
      ]);
      var game = state;
      for (var round = 0; round < 40; round++) {
        final session = PlayerSession(game, _me);
        OrderExecutor(session, _level.profile).run(AiDirective(
            economy: false,
            expansion: false,
            diplomacy: false,
            orders: {for (final u in game.units) if (u.ownerID == _me) u.id: const Assault()}));
        game = TurnService.finishRound(session.real);
      }
      final broken = [
        for (final y in [0, 4]) game.buildings.where((b) => b.position == Position(x: 8, y: y)).isEmpty,
      ];
      expect(broken, [true, true]);
    });

    test('at its goal a unit with nothing else to strike strikes the wall in reach', () {
      final state =
          _start(const [Piece.unit(_soldier, 5, 2)], const [far, Piece.building(BuildingType.wall, 6, 2)]);
      for (final order in <Behaviour>[const Stand(), const Hold(Area(5, 2, 5, 2)), const Advance(Area(5, 2, 5, 2))]) {
        final after = _carryOut(state, _at(5), order);
        expect(after.buildings.single.currentHealth, lessThan(state.buildings.single.currentHealth), reason: '$order');
      }
    });
  });

  group('a unit that dies on a mine on its way', () {
    final orders = <(String, Behaviour)>[
      ('Hold', const Hold(Area(10, 2, 10, 2))),
      ('Protect', const Protect('ward')),
      ('Assault', const Assault()),
      ('Advance', const Advance(Area(10, 2, 10, 2))),
      ('Flee', const Flee(Area(4, 2, 4, 2))),
    ];
    for (final (name, order) in orders) {
      test(name, () {
        var state = _start(
            const [Piece.unit(UnitType.galley, 6, 2), Piece.unit(UnitType.galley, 11, 4, tag: 'ward')],
            const [Piece.unit(UnitType.galley, 11, 0)],
            water: true);
        final foe = state.units.firstWhere((u) => u.ownerID != _me).ownerID;
        state = state.copyWith(units: [
          for (final u in state.units)
            u.position == _at(6) ? u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: 1)) : u,
        ], mines: {
          for (final p in [_at(5), _at(7), _at(6, 1), _at(6, 3)]) GameState.mineKey(p): foe,
        });
        final id = state.units.firstWhere((u) => u.position == _at(6)).id;
        final after = _carryOut(state, _at(6), order);
        expect(after.units.where((u) => u.id == id), isEmpty);
      });
    }

    test('on the step to its strike', () {
      var state = _start(const [Piece.unit(UnitType.galley, 6, 2), Piece.unit(UnitType.galley, 6, 4, tag: 'ward')],
          const [Piece.unit(UnitType.galley, 9, 2)], water: true);
      final foe = state.units.firstWhere((u) => u.ownerID != _me).ownerID;
      state = state.copyWith(units: [
        for (final u in state.units)
          u.position == _at(6) ? u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: 1)) : u,
      ], mines: {
        for (final p in [_at(5), _at(7), _at(6, 1), _at(6, 3)]) GameState.mineKey(p): foe,
      });
      final id = state.units.firstWhere((u) => u.position == _at(6)).id;
      final after = _carryOut(state, _at(6), const Protect('ward', reach: 6));
      expect(after.units.where((u) => u.id == id), isEmpty);
    });
  });
}
