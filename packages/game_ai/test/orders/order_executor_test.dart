// The table of the orders (concept `docs/concept/central_ai`, 6.2.2): where a unit goes, where it may stand, what it
// strikes and what it does without a target, one small map for each row and for each special kind of unit.
import 'package:game_ai/internals.dart';
import 'package:game_core/ai_support.dart';
import 'package:game_core/game_core.dart'
    show ScenarioStart, Scenario, PlacedStart, Side, Seat, Piece, War, GameSetup, SketchWorld, Maps;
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
      });
    });
  }
}
