// `March` judges the state it is told to look at: with the session's it does not see what stealth hides.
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

/// The column the rider stands in after marching after the nearest enemy it sees in [look].
int _marched(GameState Function(PlayerSession) look) {
  final session = PlayerSession(_start(), _me);
  final rider = session.real.units.firstWhere((u) => u.ownerID == _me);
  March(look: look).toEnemy(session, rider.id);
  return session.real.units.firstWhere((u) => u.id == rider.id).position.x;
}

void main() {
  setUpAll(() => Maps.register('march_sketch', SketchWorld(_rows)));
  setUp(() => GameRng.seed(3));

  test('looking at the real state it goes for the hidden unit', () {
    expect(_marched((s) => s.real), greaterThan(10));
  });

  test('looking at what the side sees it goes for the soldier', () {
    expect(_marched((s) => s.state), lessThan(10));
  });
}
