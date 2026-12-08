import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/neural/episode.dart';
import 'package:game_core/src/agents/neural/hard_weights.dart';
import 'package:game_core/src/agents/neural/mlp.dart';

/// Trains the network that plays "Hard" with an evolution strategy: every
/// generation it tries many slightly changed copies of the weights against rule
/// AIs, many games at once (one isolate per game), and moves the weights toward
/// the copies that did better.
///
///   dart run tool/train_es.dart [--generations 60] [--pairs 12] [--sigma 0.12] [--lr 0.08]
///       [--turns 200] [--opponents easy,medium] [--seed 1] [--workers 8]
///       [--resume] [--out tool/saves/hard_net.json] [--write-weights]
///   dart run tool/train_es.dart --eval [--games 16] [--opponents easy,medium] [--weights file]
Future<void> main(List<String> args) async {
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final workers = int.parse(opt('workers', '${Platform.numberOfProcessors}'));
  final turns = int.parse(opt('turns', '200'));
  final opponents = [
    for (final n in opt('opponents', 'easy,medium').split(','))
      AiDifficulty.byName(n) ?? AiDifficulty.easy,
  ];
  final out = opt('out', 'tool/saves/hard_net.json');
  const layers = hardLayers;
  final n = Mlp.paramCount(layers);

  if (args.contains('--eval')) {
    final file = opt('weights', out);
    final params = (jsonDecode(File(file).readAsStringSync()) as Map)['params'] as List;
    await evaluate(Mlp(layers, params.cast<double>()), int.parse(opt('games', '16')), opponents, turns, workers);
    exit(0);
  }

  final generations = int.parse(opt('generations', '60'));
  final pairs = int.parse(opt('pairs', '12'));
  final sigma = double.parse(opt('sigma', '0.12'));
  final lr = double.parse(opt('lr', '0.08'));
  final seed = int.parse(opt('seed', '1'));
  final rng = Random(seed);

  var theta = List<double>.filled(n, 0);
  var startGen = 0;
  if (args.contains('--resume') && File(out).existsSync()) {
    final saved = jsonDecode(File(out).readAsStringSync()) as Map;
    theta = (saved['params'] as List).cast<double>();
    startGen = saved['generation'] as int;
    stdout.writeln('resumed at generation $startGen');
  } else {
    final init = Mlp.random(layers, rng, scale: 0.08);
    theta = init.params;
  }

  stdout.writeln('training: $n weights, $pairs pairs, sigma $sigma, lr $lr, ${opponents.map((o) => o.name).join('+')}, '
      '$turns rounds, $workers workers');
  final clock = Stopwatch()..start();
  for (var gen = startGen; gen < startGen + generations; gen++) {
    // The same games for every candidate of this generation.
    final games = <_Game>[
      for (var i = 0; i < 2; i++)
        _Game(opponents[(gen + i) % opponents.length], 1000 * seed + gen * 7 + i, i % 2),
    ];
    final eps = [
      for (var i = 0; i < pairs; i++) [for (var j = 0; j < n; j++) _gauss(rng)],
    ];
    final candidates = <List<double>>[
      for (final e in eps) ...[
        [for (var j = 0; j < n; j++) theta[j] + sigma * e[j]],
        [for (var j = 0; j < n; j++) theta[j] - sigma * e[j]],
      ],
    ];
    final fitness = await _evaluateAll(candidates, games, turns, layers, workers);

    // Centered ranks: the best candidate +0.5, the worst -0.5.
    final order = List.generate(fitness.length, (i) => i)..sort((a, b) => fitness[a].compareTo(fitness[b]));
    final rank = List<double>.filled(fitness.length, 0);
    for (var r = 0; r < order.length; r++) {
      rank[order[r]] = r / (order.length - 1) - 0.5;
    }
    final grad = List<double>.filled(n, 0);
    for (var i = 0; i < pairs; i++) {
      final diff = rank[2 * i] - rank[2 * i + 1];
      for (var j = 0; j < n; j++) {
        grad[j] += diff * eps[i][j];
      }
    }
    for (var j = 0; j < n; j++) {
      theta[j] += lr / pairs * grad[j];
    }

    final mean = fitness.reduce((a, b) => a + b) / fitness.length;
    final best = fitness.reduce(max);
    stdout.writeln('generation ${gen + 1}: fitness mean ${mean.toStringAsFixed(3)}, best ${best.toStringAsFixed(3)} '
        '(${(clock.elapsed.inSeconds / 60).toStringAsFixed(1)} min)');
    File(out)
      ..createSync(recursive: true)
      ..writeAsStringSync(jsonEncode({'layers': layers, 'generation': gen + 1, 'params': theta}));

    // Every few generations: how does the current network itself do?
    if ((gen + 1) % 5 == 0) {
      await evaluate(Mlp(layers, theta), 8, opponents, turns, workers);
    }
  }
  if (args.contains('--write-weights')) writeWeights(theta, layers);
  stdout.writeln('done after ${(clock.elapsed.inSeconds / 60).toStringAsFixed(1)} minutes');
  exit(0);
}

class _Game {
  final AiDifficulty opponent;
  final int seed;
  final int slot;
  _Game(this.opponent, this.seed, this.slot);
}

double _gauss(Random r) {
  // Box-Muller.
  final u1 = 1 - r.nextDouble(), u2 = r.nextDouble();
  return sqrt(-2 * log(u1)) * cos(2 * pi * u2);
}

/// The mean fitness of each candidate over [games], many games at once.
Future<List<double>> _evaluateAll(
    List<List<double>> candidates, List<_Game> games, int turns, List<int> layers, int workers) async {
  final results = List<double>.filled(candidates.length, 0);
  final jobs = <(int, _Game)>[
    for (var i = 0; i < candidates.length; i++)
      for (final g in games) (i, g),
  ];
  var next = 0;
  Future<void> worker() async {
    while (true) {
      final index = next++;
      if (index >= jobs.length) return;
      final (candidate, game) = jobs[index];
      final params = candidates[candidate];
      final r = await Isolate.run(() => playEpisode(
            network: Mlp(layers, params),
            opponent: game.opponent,
            seed: game.seed,
            slot: game.slot,
            maxTurns: turns,
          ));
      results[candidate] += r.fitness / games.length;
    }
  }

  await Future.wait([for (var w = 0; w < workers; w++) worker()]);
  return results;
}

/// Plays the network against each opponent level and says how it did.
Future<void> evaluate(Mlp net, int games, List<AiDifficulty> opponents, int turns, int workers) async {
  for (final opp in opponents) {
    var wins = 0, losses = 0, draws = 0;
    var fitness = 0.0, length = 0;
    var next = 0;
    Future<void> worker() async {
      while (true) {
        final g = next++;
        if (g >= games) return;
        final r = await Isolate.run(() => playEpisode(
              network: net,
              opponent: opp,
              seed: 77000 + g,
              slot: g % 2,
              maxTurns: turns,
            ));
        if (r.outcome == 1) wins++;
        if (r.outcome == -1) losses++;
        if (r.outcome == 0) draws++;
        fitness += r.fitness;
        length += r.turns;
      }
    }

    await Future.wait([for (var w = 0; w < workers; w++) worker()]);
    stdout.writeln('  vs ${opp.name}: $wins won, $losses lost, $draws undecided of $games '
        '(mean fitness ${(fitness / games).toStringAsFixed(3)}, ${(length / games).round()} rounds)');
  }
}

/// Writes the weights into the file the game reads them from.
void writeWeights(List<double> theta, List<int> layers) {
  final body = theta.map((v) => v.toStringAsFixed(6)).join(', ');
  File('lib/src/agents/neural/hard_weights.dart').writeAsStringSync('''/// The trained weights of the "Hard" player (see tool/train_es.dart, which
/// writes this file). Empty: not trained yet, and Hard is not offered.
const List<int> hardLayers = $layers;
const List<double> hardWeights = <double>[$body];
''');
  stdout.writeln('wrote ${theta.length} weights to lib/src/agents/neural/hard_weights.dart');
}
