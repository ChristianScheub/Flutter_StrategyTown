import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// The work counters of the performance gate (arsenal concept, N-02 (1), PR 0.3b): `PathFinder.pathNodes` and
/// `PathFinder.reachNodes` beside `pathCalls` and `reachCalls`, and `GameState.gameOverRuns`. All are counted only
/// while their measure flag is on.

Position pos(int x, int y) => Position(x: x, y: y);

/// An open field of grass of 20 x 20 tiles (0 to 19) with one soldier of 'a' on (10, 10) and one city of 'a' far away.
GameState field() {
  final tiles = [
    for (var x = 0; x < 20; x++)
      for (var y = 0; y < 20; y++) Tile(position: pos(x, y), type: TileType.grass),
  ];
  return GameState.empty().withEveryoneAtWar().copyWith(
        map: TileMap.generated(seed: 1, style: WorldStyle.classic).withTiles(tiles),
        units: [UnitFactory.createUnit(UnitType.soldierTroop, pos(10, 10), ownerID: 'a')],
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: 'a',
        turn: 5,
      );
}

void resetCounters() {
  PathFinder.pathCalls = PathFinder.reachCalls = PathFinder.pathNodes = PathFinder.reachNodes = 0;
  GameState.gameOverRuns = 0;
}

void main() {
  tearDown(() {
    PathFinder.measure = false;
    PathFinder.memoize = false;
    GameState.measure = false;
    resetCounters();
  });

  group('PathFinder counters', () {
    test('one reach query of budget 3 on an open field gives reachCalls 1 and reachNodes 25 (2r(r + 1) + 1)', () {
      final s = field();
      PathFinder.measure = true;
      resetCounters();
      final reached = PathFinder.reachable(s, s.units.single, 3);
      expect(reached.length, 25);
      expect(PathFinder.reachCalls, 1);
      expect(PathFinder.reachNodes, 25, reason: 'the start tile is counted');
      expect(PathFinder.pathCalls, 0);
      expect(PathFinder.pathNodes, 0);
    });

    test('the formula 2r(r + 1) + 1 holds for other budgets', () {
      final s = field();
      PathFinder.measure = true;
      for (final r in [0, 1, 2, 5]) {
        resetCounters();
        PathFinder.reachable(s, s.units.single, r);
        expect(PathFinder.reachNodes, 2 * r * (r + 1) + 1, reason: 'budget $r');
        expect(PathFinder.reachCalls, 1);
      }
    });

    test('a path of four tiles along a row expands the four tiles before the target', () {
      final s = field();
      PathFinder.measure = true;
      resetCounters();
      final route = PathFinder.path(s, s.units.single, pos(14, 10));
      expect(route, isNotNull);
      expect(route!.length, 4);
      expect(PathFinder.pathCalls, 1);
      expect(PathFinder.pathNodes, 4, reason: 'the start and three more; the target is taken from the queue, not expanded');
    });

    test('nothing is counted while the flag is off', () {
      final s = field();
      PathFinder.measure = false;
      resetCounters();
      PathFinder.reachable(s, s.units.single, 3);
      PathFinder.path(s, s.units.single, pos(14, 10));
      expect(PathFinder.reachCalls + PathFinder.pathCalls + PathFinder.reachNodes + PathFinder.pathNodes, 0);
    });

    test('a hit of the memo counts nothing', () {
      final s = field();
      PathFinder.measure = true;
      PathFinder.memoize = true;
      resetCounters();
      PathFinder.reachable(s, s.units.single, 3);
      PathFinder.reachable(s, s.units.single, 3);
      expect(PathFinder.reachCalls, 1);
      expect(PathFinder.reachNodes, 25);
    });
  });

  group('GameState.gameOverRuns', () {
    test('counts the cache misses of isGameOver, not its hits, and only while measure is on', () {
      final s = field();
      GameState.measure = true;
      resetCounters();
      s.isGameOver;
      expect(GameState.gameOverRuns, 1);
      s.isGameOver;
      expect(GameState.gameOverRuns, 1, reason: 'the same state again: the last answer is still right');
      s.copyWith(turn: 6).isGameOver;
      expect(GameState.gameOverRuns, 2, reason: 'a new round is a miss');
      GameState.measure = false;
      s.copyWith(turn: 7).isGameOver;
      expect(GameState.gameOverRuns, 2, reason: 'not counted with the flag off');
    });
  });
}
