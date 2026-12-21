import 'package:test/test.dart';

import '../tool/bench/report.dart';

/// The ratios of the performance gate that `bench.dart compare` prints (arsenal concept N-02 (3), PR 0.3b), with
/// hand-computed cases.

Map<String, dynamic> run(Map<String, Map<String, dynamic>> scenarios) => {'scenarios': scenarios};

Map<String, dynamic> calls(Map<String, num> counters) => {'kind': 'calls', 'counters': counters};

Map<String, dynamic> game(Map<String, num> counters) => {'kind': 'game', 'counters': counters};

GateRow row(List<GateRow> rows, String ratio, [String scenario = 'calls-mid']) =>
    rows.singleWhere((r) => r.scenario == scenario && r.ratio == ratio);

void main() {
  // Base: 200 tiles in 10 reach searches (20 per search), 90 in 10 path searches (9 per search), 100 calls of which
  // 15 missed the memos, 1 game-over run in 100 commands.
  const base = {
    'reachCalls': 10, 'reachNodes': 200, 'pathCalls': 5, 'pathNodes': 45, 'calls': 100, 'commands': 100,
    'gameOverRuns': 1, 'idCalls': 0,
  };

  group('the gate ratios of the fixed calls', () {
    test('a fixed save without AGI II never evaluates winners', () {
      for (final n in [0, 1]) {
        final head = run({'calls-mid': calls({...base, 'victorsRuns': n})});
        expect(row(gateRows(head, base: run({'calls-mid': calls(base)})), 'victorsRuns').verdict, n == 0 ? 'ok' : 'OVER');
      }
    });

    test('a head equal to the base passes every ratio', () {
      final rows = gateRows(run({'calls-mid': calls(base)}), base: run({'calls-mid': calls(base)}));
      expect(rows.where((r) => r.blocks), isEmpty);
      expect(row(rows, 'reachNodes / reachCalls').verdict, 'ok');
      expect(row(rows, 'reachNodes / reachCalls').head, 20);
      expect(row(rows, 'pathNodes / pathCalls').head, 9);
      expect(row(rows, '(reachCalls + pathCalls) / calls').head, closeTo(0.15, 1e-12));
      expect(row(rows, 'gameOverRuns / commands').head, closeTo(0.01, 1e-12));
      expect(row(rows, 'idCalls').verdict, 'equal');
    });

    test('tiles per search: at most 1.05 x the base + 1 (22 for a base of 20)', () {
      Map<String, dynamic> withReach(num nodes) => run({'calls-mid': calls({...base, 'reachNodes': nodes})});
      expect(row(gateRows(withReach(220), base: run({'calls-mid': calls(base)})), 'reachNodes / reachCalls').verdict, 'ok',
          reason: '22 per search is the bound itself');
      expect(row(gateRows(withReach(221), base: run({'calls-mid': calls(base)})), 'reachNodes / reachCalls').verdict, 'OVER');
    });

    test('the share of queries that miss the memos: at most the base + 0.05', () {
      Map<String, dynamic> withMisses(num reach) => run({'calls-mid': calls({...base, 'reachCalls': reach})});
      // (15 + 5) / 100 = 0.20 is the bound; (16 + 5) / 100 = 0.21 is over. The tiles per search follow the number of
      // searches, so the nodes are scaled to leave that ratio at 20.
      Map<String, dynamic> head(num reach) => run({'calls-mid': calls({...base, 'reachCalls': reach, 'reachNodes': reach * 20})});
      final b = run({'calls-mid': calls(base)});
      expect(row(gateRows(head(15), base: b), '(reachCalls + pathCalls) / calls').verdict, 'ok');
      expect(row(gateRows(head(16), base: b), '(reachCalls + pathCalls) / calls').verdict, 'OVER');
      expect(withMisses(10), isNotNull);
    });

    test('game-over runs per command: at most the base + 0.01', () {
      Map<String, dynamic> head(num runs) => run({'calls-mid': calls({...base, 'gameOverRuns': runs})});
      final b = run({'calls-mid': calls(base)});
      expect(row(gateRows(head(2), base: b), 'gameOverRuns / commands').verdict, 'ok', reason: '0.02 is the bound');
      expect(row(gateRows(head(3), base: b), 'gameOverRuns / commands').verdict, 'OVER');
    });

    test('a drawn id differs from the base and fails the gate', () {
      final rows = gateRows(run({'calls-mid': calls({...base, 'idCalls': 1})}), base: run({'calls-mid': calls(base)}));
      expect(row(rows, 'idCalls').verdict, 'DIFFERENT');
      expect(gateFails(run({'calls-mid': calls({...base, 'idCalls': 1})}), run({'calls-mid': calls(base)})), isTrue);
    });

    test('a scenario the base lacks is printed with "no base" and blocks nothing', () {
      final rows = gateRows(run({'calls-mid': calls(base)}), base: run({}));
      expect(rows.map((r) => r.verdict).toSet(), {'no base'});
      expect(gateFails(run({'calls-mid': calls(base)}), run({})), isFalse);
    });
  });

  group('the game scenarios', () {
    test('their ratios are advisory and the three old counters are compared for equality', () {
      const counters = {'pathCalls': 2904, 'reachCalls': 3122, 'idCalls': 72227};
      final same = gateRows(run({'save-mid': game(counters)}), base: run({'save-mid': game(counters)}));
      expect(same.map((r) => '${r.ratio}:${r.verdict}'), ['pathCalls:equal', 'reachCalls:equal', 'idCalls:equal']);
      final moved = gateRows(run({'save-mid': game({...counters, 'pathCalls': 2905, 'pathNodes': 10, 'reachNodes': 99})}),
          base: run({'save-mid': game({...counters, 'pathNodes': 10, 'reachNodes': 100})}));
      expect(row(moved, 'pathCalls', 'save-mid').verdict, 'differs');
      expect(row(moved, 'reachNodes / reachCalls', 'save-mid').verdict, 'advisory');
      expect(moved.where((r) => r.blocks), isEmpty, reason: 'a game that moves is advisory, never blocking');
    });

    test('the table says whether every counter equals the base', () {
      const counters = {'pathCalls': 5, 'reachCalls': 6, 'idCalls': 7, 'pathNodes': 8, 'reachNodes': 9, 'gameOverRuns': 1};
      expect(allCountersEqual(run({'save-mid': game(counters)}), run({'save-mid': game(counters)})), isTrue);
      expect(allCountersEqual(run({'save-mid': game({...counters, 'reachNodes': 10})}), run({'save-mid': game(counters)})), isFalse);
      expect(allCountersEqual(run({'save-mid': game(counters)}), null), isNull);
      // A counter that only the head has (the base is older) is not compared.
      expect(allCountersEqual(run({'save-mid': game(counters)}), run({'save-mid': game({'pathCalls': 5})})), isTrue);
      final text = renderGate(run({'save-mid': game(counters)}), base: run({'save-mid': game(counters)}));
      expect(text, contains('Every counter that the base also has is equal to the base'));
      expect(renderGate(run({'calls-mid': calls({...base, 'idCalls': 1})}), base: run({'calls-mid': calls(base)})), contains('GATE FAILED'));
    });
  });

  group('the concealment rows of the stealth scenarios (N-02b, D-51)', () {
    Map<String, dynamic> withStealth(num scans, num tiles, {num units = 8, num diamond = 85, num commands = 100}) =>
        run({'calls-stealth': calls({...base, 'commands': commands, 'perceptionScans': scans, 'concealTiles': tiles, 'stealthUnits': units, 'stealthDiamond': diamond})});

    test('a stealth save: at most one scan for every distinct unit list (the save and each command), and at most S x the diamond of tiles for a scan', () {
      final ok = gateRows(withStealth(101, 101 * 680));
      expect(row(ok, 'perceptionScans / (commands + 1)', 'calls-stealth').verdict, 'ok');
      expect(row(ok, 'perceptionScans / (commands + 1)', 'calls-stealth').head, 1);
      expect(row(ok, 'concealTiles / perceptionScans', 'calls-stealth').verdict, 'ok');
      expect(row(ok, 'concealTiles / perceptionScans', 'calls-stealth').head, 680);
      final over = gateRows(withStealth(102, 102 * 681));
      expect(row(over, 'perceptionScans / (commands + 1)', 'calls-stealth').verdict, 'OVER');
      expect(row(over, 'concealTiles / perceptionScans', 'calls-stealth').verdict, 'OVER');
      expect(over.where((r) => r.blocks), isNotEmpty);
    });

    test('a save without a stealth unit must show no scan at all', () {
      final none = gateRows(run({'calls-mid': calls({...base, 'perceptionScans': 0, 'concealTiles': 0, 'stealthUnits': 0, 'stealthDiamond': 1})}));
      expect(row(none, 'perceptionScans / (commands + 1)').verdict, 'ok');
      expect(none.any((r) => r.ratio == 'concealTiles / perceptionScans'), isFalse, reason: 'nothing to bound: no scan');
      final scanned = gateRows(run({'calls-mid': calls({...base, 'perceptionScans': 1, 'concealTiles': 0, 'stealthUnits': 0, 'stealthDiamond': 1})}));
      expect(row(scanned, 'perceptionScans / (commands + 1)').verdict, 'OVER', reason: 'the fast path must answer: exactly 0 on a stealth-free save');
    });

    test('a base without the counters (every earlier pull request) does not change the other rows', () {
      final rows = gateRows(withStealth(0, 0, units: 0), base: run({'calls-stealth': calls(base)}));
      expect(row(rows, 'idCalls', 'calls-stealth').verdict, 'equal');
    });
  });
}
