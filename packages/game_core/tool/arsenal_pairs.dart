/// Read the historical Arsenal comparison without running any games.
/// Run from packages/game_core. The table is descriptive, never a gate verdict.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'baseline_plan.dart' show score;
import 'package:game_core/game_core.dart' show CentralAi;

const pairs = {
  've-e': ['veryEasy', 'easy'],
  'e-m': ['easy', 'medium'],
  'm-h': ['medium', 'hardRules'],
  'h-vh': ['hardRules', 'mediumEnhanced'],
};

Map<int, double> read(String tag, List<String> levels) {
  final file =
      File('../../docs/concept/arsenal/analysis/tournament/$tag.jsonl');
  final scores = <int, double>{};
  for (final line in file.readAsLinesSync()) {
    final game = jsonDecode(line) as Map<String, dynamic>;
    final seed = game['seed'] as int;
    final seat = seed % 2;
    if (game['tag'] != tag ||
        scores.containsKey(seed) ||
        game['levels'][seat] != levels.last ||
        game['levels'][1 - seat] != levels.first ||
        game['errors'] != 0 ||
        game['fog'] != true ||
        game['deep'] != true ||
        game['distance'] != 'medium' ||
        game['events'] != 'off' ||
        (game['winners'] as List).isEmpty && game['rounds'] != 401) {
      throw FormatException('Check $tag seed $seed');
    }
    scores[seed] = score(game, seat);
  }
  return scores;
}

double mean(Iterable<double> values) =>
    values.reduce((a, b) => a + b) / values.length;

void main() {
  CentralAi.install();
  print('| Stage | Pair | n | Base % | Head % | Change (pp) | L | U |');
  print('| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |');
  for (final stage in [12, 14, 16]) {
    for (final pair in pairs.entries) {
      final base = read('$stage-base-${pair.key}', pair.value);
      final head = read('$stage-head-${pair.key}', pair.value);
      final n = base.length;
      if (n < 2 ||
          n.isOdd ||
          head.length != n ||
          base.keys.any((i) => i < 1 || i > n || !head.containsKey(i))) {
        throw StateError('Incomplete pairs for $stage ${pair.key}');
      }
      final differences = [for (final i in base.keys) head[i]! - base[i]!];
      final m = mean(differences);
      final squares =
          differences.fold<double>(0, (v, x) => v + (x - m) * (x - m));
      final margin = 1.2816 * sqrt(squares / (n * (n - 1)));
      final cols = [
        mean(base.values),
        mean(head.values),
        m,
        m - margin,
        m + margin
      ];
      print(
          '| $stage | ${pair.key} | $n | ${cols.map((x) => (100 * x).toStringAsFixed(1)).join(" | ")} |');
    }
  }
}
