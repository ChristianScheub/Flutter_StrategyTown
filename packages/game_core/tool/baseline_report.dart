import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'baseline_plan.dart';

/// Sums up the games of a baseline run.
///
///   `dart run tool/baseline_report.dart <dir given to baseline.dart as --out>`
void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: baseline_report.dart <dir>');
    exit(64);
  }
  // Enough of the plan to know every id that may have been played.
  final byId = {for (final j in plan(to: 500)) j.id: j};
  final results = <Job, Map<String, dynamic>>{};
  for (final f in Directory('${args.first}/games').listSync().whereType<File>()) {
    if (!f.path.endsWith('.json')) continue;
    final game = jsonDecode(f.readAsStringSync().trim()) as Map<String, dynamic>;
    final job = byId[game['tag']];
    if (job != null) results[job] = game;
  }

  final cells = <String, List<Job>>{};
  for (final j in results.keys) {
    cells.putIfAbsent('${j.block} ${j.cell}', () => []).add(j);
  }

  double mean(Iterable<double> v) => v.isEmpty ? 0 : v.reduce((a, b) => a + b) / v.length;
  double standardError(List<double> v) {
    if (v.length < 2) return 0;
    final m = mean(v);
    return sqrt(v.fold(0.0, (a, x) => a + (x - m) * (x - m)) / (v.length - 1) / v.length);
  }

  String percent(List<double> v) =>
      v.isEmpty ? '-' : '${(100 * mean(v)).toStringAsFixed(1)} ± ${(100 * standardError(v)).toStringAsFixed(1)} (${v.length})';

  stdout.writeln('${results.length} games. Win share of the measured player in %, ± one standard error (games).');
  stdout.writeln('Difference: network minus plain Hard on the same maps, in points.');
  stdout.writeln('');
  stdout.writeln('${'block / cell'.padRight(16)}${'Adaptive AI'.padRight(22)}${'Hard'.padRight(22)}difference');
  final allDifferences = <double>[];
  for (final name in cells.keys.toList()..sort()) {
    final jobs = cells[name]!;
    final with_ = <int, double>{}, without = <int, double>{};
    for (final j in jobs) {
      (j.subject == adaptive ? with_ : without)[j.index] = score(results[j]!, j.seat);
    }
    final differences = [
      for (final i in with_.keys)
        if (without.containsKey(i)) with_[i]! - without[i]!,
    ];
    allDifferences.addAll(differences);
    final diff = differences.isEmpty
        ? '-'
        : '${(100 * mean(differences)).toStringAsFixed(1)} ± ${(100 * standardError(differences)).toStringAsFixed(1)}';
    stdout.writeln('${name.padRight(16)}${percent(with_.values.toList()).padRight(22)}'
        '${percent(without.values.toList()).padRight(22)}$diff');
  }
  if (allDifferences.isNotEmpty) {
    stdout.writeln('all paired games: ${(100 * mean(allDifferences)).toStringAsFixed(1)} ± '
        '${(100 * standardError(allDifferences)).toStringAsFixed(1)} points (${allDifferences.length} pairs)');
  }

  stdout.writeln('');
  stdout.writeln('By water around the starts:');
  for (final (label, low, high) in [('little (< 10 %)', 0.0, 0.10), ('some (10-25 %)', 0.10, 0.25), ('much (> 25 %)', 0.25, 1.01)]) {
    final groups = <String, List<double>>{adaptive: [], plain: []};
    for (final e in results.entries) {
      final water = (e.value['water'] as num).toDouble();
      if (water >= low && water < high) groups[e.key.subject]!.add(score(e.value, e.key.seat));
    }
    stdout.writeln('${label.padRight(16)}${percent(groups[adaptive]!).padRight(22)}${percent(groups[plain]!)}');
  }

  final games = results.values.toList();
  var checked = 0, right = 0, open = 0, stopped = 0;
  for (final game in games) {
    final called = game['called'] as Map<String, dynamic>?;
    if (called == null) continue;
    if (called['stopped'] == true) {
      stopped++;
    } else {
      // Played to the end: did the side that was called win?
      final winners = (game['winners'] as List).cast<int>();
      final seats = (called['seats'] as List).cast<int>();
      if (winners.isEmpty) {
        open++;
      } else {
        checked++;
        if (winners.any(seats.contains)) right++;
      }
    }
  }
  stdout.writeln('');
  stdout.writeln('early call: $stopped games ended by it; of the games played on after a call '
      '$right of $checked decided ones were won by the called side, $open stayed open');
  int total(String key) => games.fold(0, (a, g) => a + (g[key] as num).toInt());
  if (games.isNotEmpty) {
    final decided = games.where((g) => (g['winners'] as List).isNotEmpty).length;
    stdout.writeln('');
    stdout.writeln('decided: $decided of ${games.length}, mean rounds ${(total('rounds') / games.length).round()}, '
        'mean seconds per game ${(total('seconds') / games.length).round()}, agent errors ${total('errors')}');
  }
  final failed = Directory('${args.first}/failed');
  if (failed.existsSync()) stdout.writeln('failed games: ${failed.listSync().length}');
}
