import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/neural/hard_weights.dart';
import 'package:game_core/src/agents/neural/mlp.dart';

import '../baseline_plan.dart' show styles;
import 'environment.dart';
import 'game_mix.dart';

/// Judges a trained network: it plays every kind of opponent, and the network
/// built into the game plays the very same games. Prints a table in German.
///
///   `dart run tool/training/check.dart --net <dir or weights file>`
///       [--games 20] [--rounds 600] [--workers 7]
Future<void> main(List<String> args) async {
  CentralAi.install();
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final net = opt('net', '');
  if (net.isEmpty) {
    stderr.writeln('usage: check.dart --net <training dir or weights file> [--games 20]');
    exit(64);
  }
  final file = weightsFile(net);
  if (file == null) {
    stderr.writeln('Kein trainiertes Netz gefunden in "$net". Erst trainieren (mindestens eine Generation).');
    exit(1);
  }
  final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  final candidate = [for (final v in json['params'] as List) (v as num).toDouble()];
  stdout.writeln('Geprüft wird: ${file.path} (Generation ${json['generation']})');
  stdout.writeln('Verglichen mit dem Netz, das jetzt im Spiel steckt. Beide spielen dieselben Partien.');
  final table = await check(candidate, List<double>.from(hardWeights),
      games: int.parse(opt('games', '20')),
      rounds: int.parse(opt('rounds', '600')),
      workers: int.parse(opt('workers', '${max(1, Platform.numberOfProcessors - 1)}')),
      progress: (done, all) {
        if (done % 20 == 0 || done == all) stdout.writeln('  $done von $all Partien gespielt ...');
      });
  stdout.writeln('');
  stdout.write(format(table));
  exit(0);
}

/// The weights to judge in [path]: the file itself, or in a training directory
/// `best.json`, else `state.json`.
File? weightsFile(String path) {
  if (File(path).existsSync()) return File(path);
  for (final name in ['best.json', 'state.json']) {
    final f = File('$path/$name');
    if (f.existsSync()) return f;
  }
  return null;
}

/// The opponents of the check, by the name shown.
final Map<String, String> opponents = {
  for (final s in styles) _germanStyle[s]!: 'hardRules@$s',
  'Zufallsspieler': 'hardRules@balanced~1.0',
  'Hard': 'hardRules',
  'Very hard': 'mediumEnhanced',
  'Medium': 'medium',
  'Altes Netz': oldNetwork,
  'Draufgänger': 'berserker',
  'Bunker': 'bunker',
  'Wirtschaftsprotz': 'tycoon',
};

const _germanStyle = {
  'rusher': 'Rusher',
  'turtle': 'Turtle',
  'boomer': 'Boomer',
  'skyAndSea': 'See und Luft',
  'raider': 'Raider',
  'balanced': 'Ausgewogen',
};

/// What both networks scored against one opponent, game by game (1 won, 0
/// lost, ½ open).
class Row {
  final String opponent;
  final List<double> trained, builtIn;
  const Row(this.opponent, this.trained, this.builtIn);
}

/// The games against [opponent]: two players, fog, the
/// start distances and both seats in turn.
List<GameSpec> checkGames(String opponent, int games) => [
      for (var i = 0; i < games; i++)
        GameSpec(
          seed: validationSeed + 1000 + i,
          seats: i.isEven ? [learner, opponent] : [opponent, learner],
          learnerSeat: i.isEven ? 0 : 1,
          distance: const [StartDistance.near, StartDistance.medium, StartDistance.far][i % 3],
        )
    ];

Future<List<Row>> check(List<double> trained, List<double> builtIn,
    {required int games,
    required int rounds,
    required int workers,
    Iterable<String>? only,
    void Function(int done, int all)? progress}) async {
  final names = only?.toList() ?? opponents.keys.toList();
  final jobs = [
    for (final name in names)
      for (final weights in [trained, builtIn])
        for (final spec in checkGames(opponents[name]!, games)) (spec, weights)
  ];
  final results = List<double>.filled(jobs.length, 0);
  var next = 0, done = 0;
  Future<void> worker() async {
    while (next < jobs.length) {
      final i = next++;
      final result = await _play(jobs[i].$1, jobs[i].$2, rounds);
      // A game that is still open counts half.
      results[i] = (result + 1) / 2;
      progress?.call(++done, jobs.length);
    }
  }

  await Future.wait([for (var w = 0; w < workers; w++) worker()]);
  return [
    for (var n = 0; n < names.length; n++)
      Row(names[n], results.sublist(2 * n * games, (2 * n + 1) * games),
          results.sublist((2 * n + 1) * games, (2 * n + 2) * games))
  ];
}

Future<int> _play(GameSpec spec, List<double> weights, int rounds) =>
    Isolate.run(() => playGame(spec, Mlp(hardLayers, weights), maxRounds: rounds).result);

/// The table and the verdict, in German.
String format(List<Row> rows) {
  double mean(List<double> v) => v.isEmpty ? 0 : v.reduce((a, b) => a + b) / v.length;
  String percent(List<double> v) => '${(100 * mean(v)).round()} %';
  final out = StringBuffer()
    ..writeln('Siegquote (offene Partie zählt halb)')
    ..writeln('${'Gegner'.padRight(18)}${'neu'.padLeft(7)}${'alt'.padLeft(9)}');
  final differences = <double>[];
  for (final r in rows) {
    out.writeln('${r.opponent.padRight(18)}${percent(r.trained).padLeft(7)}${percent(r.builtIn).padLeft(9)}');
    differences.addAll([for (var i = 0; i < r.trained.length; i++) r.trained[i] - r.builtIn[i]]);
  }
  final gain = mean(differences);
  final variance = differences.length < 2
      ? 0.0
      : differences.fold(0.0, (a, x) => a + (x - gain) * (x - gain)) / (differences.length - 1);
  final error = differences.isEmpty ? 0.0 : sqrt(variance / differences.length);
  out
    ..writeln('')
    ..writeln('Zusammen: neu ist ${(100 * gain).toStringAsFixed(1)} Punkte '
        '(Unsicherheit ±${(100 * error).toStringAsFixed(1)}) ${gain >= 0 ? 'besser' : 'schlechter'} als alt.')
    ..writeln(gain > 2 * error && gain > 0
        ? 'URTEIL: Das neue Netz ist klar besser.'
        : gain < -2 * error
            ? 'URTEIL: Das neue Netz ist klar schlechter. Nicht einbauen.'
            : 'URTEIL: Noch kein klarer Unterschied. Weiter trainieren oder mit mehr Partien prüfen.');
  return out.toString();
}
