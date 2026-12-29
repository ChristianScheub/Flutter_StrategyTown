import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import '../tool/bench/fixed_calls.dart';

/// The program of the fixed calls (arsenal concept, N-02 (2), PR 0.3c) counted by hand on an open field.

Position pos(int x, int y) => Position(x: x, y: y);

/// An open field of grass of 20 x 20 tiles (0 to 19) with one dragoon (3 actions) of 'player' on (10, 10) and, with
/// [foreign], a farm of the other player at (14, 10), four tiles away along the row. With [alive] both players own a
/// city centre (at (1, 1) and (18, 18)), so that the game is not over and commands are accepted.
GameState field({bool foreign = false, bool alive = false, int turn = 5}) {
  final tiles = [
    for (var x = 0; x < 20; x++)
      for (var y = 0; y < 20; y++) Tile(position: pos(x, y), type: TileType.grass),
  ];
  return GameState.empty().withEveryoneAtWar().copyWith(
        map: TileMap.generated(seed: 1).withTiles(tiles),
        units: [UnitFactory.createUnit(UnitType.dragoon, pos(10, 10), ownerID: 'player')],
        buildings: [
          if (foreign) Building.create(BuildingType.farm, pos(14, 10), ownerID: 'ai_player'),
          if (alive) ...[
            Building.create(BuildingType.cityCenter, pos(18, 18), ownerID: 'player'),
            Building.create(BuildingType.cityCenter, pos(1, 1), ownerID: 'ai_player'),
          ],
        ],
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: 'player',
        turn: turn,
      );
}

Map<String, dynamic> counters(Map<String, dynamic> run) => run['counters'] as Map<String, dynamic>;

void main() {
  setUp(() {
    CentralPlayers.verbose = false;
    GameRng.seed(1);
  });

  group('the fixed calls counted by hand', () {
    test('one reach query of budget 3 gives reachCalls 1 and reachNodes 25 (and no path, no command)', () {
      final c = counters(runFixedCallsOn(field(), moves: 0));
      expect(c['calls'], 1, reason: 'one unit, one reach query; there is no foreign building to walk to');
      expect(c['reachCalls'], 1);
      expect(c['reachNodes'], 25, reason: '2r(r + 1) + 1 for r = 3, the start tile included');
      expect(c['pathCalls'], 0);
      expect(c['pathNodes'], 0);
      expect(c['commands'], 0);
      expect(c['gameOverRuns'], 0);
      expect(c['idCalls'], 0);
    });

    test('a foreign building four tiles along the row adds one path query that expands four tiles', () {
      final c = counters(runFixedCallsOn(field(foreign: true), moves: 0));
      expect(c['calls'], 2);
      expect(c['reachCalls'], 1);
      expect(c['reachNodes'], 25);
      expect(c['pathCalls'], 1);
      expect(c['pathNodes'], 4, reason: 'the start and three tiles: the target is taken from the queue, not expanded');
    });

    test('one move: one command, accepted, no id drawn, the game-over question worked out once, the reach reused', () {
      // A live game (both players own a city), so that the command is accepted.
      final run = runFixedCallsOn(field(alive: true, turn: 6), moves: 1);
      final c = counters(run);
      expect(c['commands'], 1);
      expect((run['result'] as Map)['accepted'], 1);
      expect(c['idCalls'], 0);
      expect(c['gameOverRuns'], 1, reason: 'the command asks first (a miss); the read after it finds the last answer still right');
      expect(c['reachCalls'], 1, reason: 'the valid moves and the command take the reach of (a) from the memo');
      expect(c['reachNodes'], 25);
      expect(c['calls'], 2, reason: 'one reach and one path to the foreign city');
      expect(c['pathCalls'], 1);
    });

    test('no more units and moves than the limits of the program (200 and 100, the proposals of the concept)', () {
      expect(unitLimit, 200);
      expect(moveLimit, 100);
      final run = runFixedCallsOn(field(), units: 0);
      expect(counters(run)['calls'], 0);
      expect(counters(run)['commands'], 0);
    });

    test('the flags are off and the memos are as they were when the program has run', () {
      runFixedCallsOn(field());
      expect(PathFinder.measure, isFalse);
      expect(GameState.measure, isFalse);
      expect(PathFinder.memoize, isFalse);
    });
  });

  group('the scenarios on the saves', () {
    for (final save in ['mid_r125', 'late_r300']) {
      test('$save: the program gives the same counters twice and draws no id', () {
        final a = runFixedCalls(save), b = runFixedCalls(save);
        expect(counters(a), counters(b));
        expect(counters(a)['idCalls'], 0);
        expect(counters(a)['calls'], 400, reason: '200 reach queries and 200 path queries');
        expect(counters(a)['commands'], 100);
        expect((a['result'] as Map)['final'], (b['result'] as Map)['final']);
      });
    }
  });

  group('the concealment counters of the stealth scenarios (N-02b, stage 2)', () {
    GameState withSubmarines() {
      final base = field(alive: true);
      return base.copyWith(units: [
        ...base.units,
        UnitFactory.createUnit(UnitType.submarine, pos(3, 17), ownerID: 'player'),
        UnitFactory.createUnit(UnitType.submarine, pos(16, 3), ownerID: 'ai_player'),
      ]);
    }

    test('stealth wings on both sides stay within the N-02b work bounds', () {
      final c = counters(runFixedCalls('stealth_air_r125'));
      expect(c['stealthUnits'], 4);
      expect(c['commands'], greaterThan(0));
      expect(c['perceptionScans'], inInclusiveRange(1, (c['commands'] as int) + 1));
      expect(c['concealTiles'], inInclusiveRange(1, c['perceptionScans'] * c['stealthUnits'] * c['stealthDiamond']));
    });

    test('a save without a stealth unit counts no scan at all', () {
      final c = counters(runFixedCallsOn(field(alive: true), moves: 1));
      expect(c['perceptionScans'], 0);
      expect(c['concealTiles'], 0);
      expect(c['stealthUnits'], 0);
    });

    test('with two stealth units each scan looks at the two diamonds of r = 4 (6 - 2 tiles, 41 each), and a command far from them scans nothing anew', () {
      final c = counters(runFixedCallsOn(withSubmarines(), moves: 1));
      expect(c['stealthUnits'], 2);
      expect(c['stealthDiamond'], 41);
      expect(c['commands'], 1);
      // The reach query of (a) scans the save once. The command moves a unit that is out of reach of both submarines: its new
      // list has the same detections, so the scan of the save holds (`StealthRules` follows it).
      expect(c['perceptionScans'], 1);
      expect(c['concealTiles'], 2 * 41);
      expect(c['perceptionScans'], lessThanOrEqualTo((c['commands'] as int) + 1), reason: 'at most one scan per distinct unit list (D-51)');
    });
  });
}
