// `March` judges the state it is told to look at: with the session's it does not see what stealth hides. A ship passes by
// the buildings it cannot harm.
import 'package:game_ai/internals.dart';
import 'package:game_core/ai_support.dart';
import 'package:game_core/game_core.dart' show ScenarioStart, Scenario, PlacedStart, Side, Seat, Piece, War, GameSetup, SketchWorld, Maps;
import 'package:test/test.dart';

const _rows = [
  '.....................',
  '.....................',
  '.....................',
];

/// The player id of the side that marches.
const _me = 'ai_player_1';

/// A rider in the middle, hidden special forces four tiles east of it and a soldier eight tiles west.
GameState _start() => ScenarioStart.build(
        Scenario(
          id: 'test.march',
          title: 'March',
          wars: const [War(['foe', 'me'])],
          start: PlacedStart(mapId: 'march_sketch', rows: _rows, sides: const [
            Side(Seat.human('Foe', id: 'foe'), [
              Piece.unit(UnitType.specialForces, 14, 1),
              Piece.unit(UnitType.soldierTroop, 2, 1),
            ]),
            Side(Seat.ai('Me', id: 'me'), [Piece.unit(UnitType.rider, 10, 1)]),
          ]),
        ).resolve(const GameSetup()),
        worldSeed: 1)
    .state;

const _coast = [
  '......~~~~~~~~~~~~~~~',
  '......~~~~~~~~~~~~~~~',
  '......~~~~~~~~~~~~~~~',
];

/// The place of a submarine at (9,1) after one march after the nearest enemy; [foe] is what the enemy has.
Position _sailed(List<Piece> foe) {
  final game = ScenarioStart.build(
          Scenario(
            id: 'test.sail',
            title: 'Sail',
            wars: const [War(['foe', 'me'])],
            start: PlacedStart(mapId: 'march_coast', rows: _coast, sides: [
              Side(const Seat.human('Foe', id: 'foe'), foe),
              const Side(Seat.ai('Me', id: 'me'), [Piece.unit(UnitType.submarine, 9, 1)]),
            ]),
          ).resolve(const GameSetup()),
          worldSeed: 1)
      .state;
  final id = game.units.firstWhere((u) => u.ownerID == _me).id;
  final session = PlayerSession(game, _me);
  March(look: (s) => s.state).toEnemy(session, id);
  return session.real.units.firstWhere((u) => u.id == id).position;
}

/// The column the rider stands in after marching after the nearest enemy it sees in [look].
int _marched(GameState Function(PlayerSession) look) {
  final session = PlayerSession(_start(), _me);
  final rider = session.real.units.firstWhere((u) => u.ownerID == _me);
  March(look: look).toEnemy(session, rider.id);
  return session.real.units.firstWhere((u) => u.id == rider.id).position.x;
}

void main() {
  setUpAll(() {
    Maps.register('march_sketch', SketchWorld(_rows));
    Maps.register('march_coast', SketchWorld(_coast));
  });
  setUp(() => GameRng.seed(3));

  test('looking at the real state it goes for the hidden unit', () {
    expect(_marched((s) => s.real), greaterThan(10));
  });

  test('looking at what the side sees it goes for the soldier', () {
    expect(_marched((s) => s.state), lessThan(10));
  });

  group('a ship', () {
    const harbour = Piece.building(BuildingType.harbour, 5, 1);

    test('passes by the harbour beside it, which it cannot harm, and makes for the ship behind', () {
      expect(_sailed(const [harbour, Piece.unit(UnitType.scoutBoat, 20, 1)]).x, greaterThan(9));
    });

    test('makes for a soldier on the harbour', () {
      expect(_sailed(const [harbour, Piece.unit(UnitType.soldierTroop, 5, 1), Piece.unit(UnitType.scoutBoat, 20, 1)]).x, lessThan(9));
    });

    test('makes for a tower, which it can harm', () {
      expect(_sailed(const [Piece.building(BuildingType.defensiveTower, 5, 1), Piece.unit(UnitType.scoutBoat, 20, 1)]).x, lessThan(9));
    });

    test('stays where it is when there is nothing else', () {
      expect(_sailed(const [harbour]), const Position(x: 9, y: 1));
    });
  });
}
