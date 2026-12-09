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
/// A game is drawn at random: 2, 3 or 4 players (mostly 3; several players is
/// what it is for), opponents of the chosen levels, the network at any place,
/// near, medium or far start. All candidates of a generation play the same games.
///
///   dart run tool/train_es.dart [--generations 40] [--pairs 8] [--sigma 0.12] [--lr 0.08]
///       [--turns 500] [--opponents veryEasy,easy,medium,medium] [--mix 15,60,25] [--games-per 2]
///       [--seed 1] [--workers 8] [--resume] [--out tool/saves/hard_net.json] [--write-weights]
///   dart run tool/train_es.dart --eval [--games 20] [--turns 1000] [--weights file]
///       [--eval-opponents veryEasy,easy,medium,mediumRich] [--per-game]
Future<void> main(List<String> args) async {
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final workers = int.parse(opt('workers', '${Platform.numberOfProcessors}'));
  final turns = int.parse(opt('turns', '200'));
  final opponents = [
    for (final n in opt('opponents', 'veryEasy,easy,medium,medium').split(','))
      resolveOpponent(n),
  ];
  final out = opt('out', 'tool/saves/hard_net.json');
  const layers = hardLayers;
  final n = Mlp.paramCount(layers);

  if (args.contains('--eval')) {
    final file = opt('weights', out);
    final params = (jsonDecode(File(file).readAsStringSync()) as Map)['params'] as List;
    final mixEval = opt('mix', '15,60,25').split(',').map(int.parse).toList();
    // The test also holds the rich Medium (3000 of every resource at the start).
    final evalOpponents = [
      for (final n in opt('eval-opponents', 'veryEasy,easy,medium,mediumRich,erratic,erraticRich,turtle,rusher').split(','))
        resolveOpponent(n),
    ];
    await evaluate(
        Mlp(layers, params.cast<double>()), int.parse(opt('games', '20')), evalOpponents, mixEval, turns, workers,
        perGame: args.contains('--per-game'), hardAdvanced: args.contains('--hard-advanced'), seedOffset: int.parse(opt('eval-seed-offset', '0')));
    exit(0);
  }

  // The periodic evaluation inside the training plays against a FIXED set of
  // opponents, whatever the training opponents are: otherwise changing the training
  // opponents would change the yardstick and the comparison with the neutral network.
  final trainEvalOpponents = [
    for (final n in opt('train-eval-opponents', 'veryEasy,easy,medium,medium').split(','))
      resolveOpponent(n),
  ];
  final generations = int.parse(opt('generations', '40'));
  final pairs = int.parse(opt('pairs', '12'));
  final mix = opt('mix', '15,60,25').split(',').map(int.parse).toList(); // 2, 3, 4 players
  final gamesPer = int.parse(opt('games-per', '2'));
  final evalEvery = int.parse(opt('eval-every', '4'));
  // Mostly short games (fast generations), every few generations a long one, so
  // the network also meets the late game.
  // Games per candidate by round limit, e.g. --games-by-turns 200:4,300:3,500:2,1000:2:
  // short games are cheap, so more of them make the ranking of the candidates less
  // a matter of luck. Without it every generation plays --games-per games.
  final gamesByTurns = {
    for (final e in opt('games-by-turns', '').split(',').where((e) => e.isNotEmpty))
      int.parse(e.split(':')[0]): int.parse(e.split(':')[1]),
  };
  // Games per candidate for single generations, e.g. --games-overrides 20:10.
  final gamesOverrides = {
    for (final e in opt('games-overrides', '').split(',').where((e) => e.isNotEmpty))
      int.parse(e.split(':')[0]): int.parse(e.split(':')[1]),
  };
  int gamesFor(int roundLimit) {
    final keys = gamesByTurns.keys.toList()..sort();
    for (final k in keys) {
      if (roundLimit <= k) return gamesByTurns[k]!;
    }
    return gamesByTurns[keys.last]!;
  }

  final longEvery = int.parse(opt('long-every', '4'));
  final longTurns = int.parse(opt('long-turns', '500'));
  // Now and then a marathon: games run until somebody has won (up to this many
  // rounds), one game per candidate because they take long.
  final marathonEvery = int.parse(opt('marathon-every', '10'));
  final marathonTurns = int.parse(opt('marathon-turns', '1000'));
  // An explicit schedule: --cycle gives the rounds for the generations whose last
  // digit is 1,2,...,9,0 (1000 or more = a marathon: games run until decided,
  // one game per candidate); --overrides pins single generations, e.g. 15:1000,16:200.
  final cycle = opt('cycle', '').split(',').where((e) => e.isNotEmpty).map(int.parse).toList();
  final overrides = {
    for (final e in opt('overrides', '').split(',').where((e) => e.isNotEmpty))
      int.parse(e.split(':')[0]): int.parse(e.split(':')[1]),
  };
  int? scheduled(int generation) {
    if (overrides.containsKey(generation)) return overrides[generation];
    if (cycle.length == 10) return cycle[(generation + 9) % 10]; // last digit 1..9 -> 0..8, 0 -> 9
    return null;
  }

  // Marathons can have their own opponents: --marathon-opponents is the pool (empty: the
  // training opponents) and --marathon-required one that is in at least one game of every marathon.
  final marathonPool = [
    for (final n in opt('marathon-opponents', '').split(',').where((e) => e.isNotEmpty))
      resolveOpponent(n),
  ];
  // Own opponent pools for single generations, e.g. --marathon-pools "50=medium+mediumNext;60=erratic+turtle".
  final generationPools = {
    for (final e in opt('marathon-pools', '').split(';').where((e) => e.contains('=')))
      int.parse(e.split('=')[0]): [
        for (final n in e.split('=')[1].split('+')) resolveOpponent(n),
      ],
  };
  final marathonRequiredName = opt('marathon-required', '');
  final marathonRequired = marathonRequiredName.isEmpty ? null : resolveOpponent(marathonRequiredName);

  // Further generations that are marathons as well, e.g. --marathon-extra 15,25.
  final marathonExtra = opt('marathon-extra', '').split(',').where((e) => e.isNotEmpty).map(int.parse).toSet();
  final evalGames = int.parse(opt('eval-games', '16'));
  // Rounds per game of the fixed evaluation (games run to the win or this limit; default: the --turns value).
  final evalTurns = int.parse(opt('eval-turns', '$turns'));
  final sigma = double.parse(opt('sigma', '0.06'));
  final lr = double.parse(opt('lr', '0.05'));
  // Pull of every weight towards zero per step (lr * decay), against slow drift of the weight norm.
  final weightDecay = double.parse(opt('weight-decay', '0'));
  // With --anchor-file the decay pulls the weights towards that network (a known good one) instead of zero.
  final anchorFile = opt('anchor-file', '');
  final anchor = anchorFile.isEmpty
      ? null
      : ((jsonDecode(File(anchorFile).readAsStringSync()) as Map)['params'] as List).cast<double>();
  // Which logic the network's seat plays on: 'old' (plain Medium logic) or 'advanced' (the improved logic).
  final hardAdvancedTrain = opt('hard-base', 'old') == 'advanced';
  // Fresh games for the periodic evaluation (seed offset) and the margin a new best must beat the old best by.
  final evalSeedOffset = int.parse(opt('eval-seed-offset', '0'));
  final bestMargin = double.parse(opt('best-margin', '0'));
  // Weight of the standing for undecided games in the TRAINING fitness (evaluations keep 0.8).
  final undecidedWeight = double.parse(opt('undecided-weight', '0.8'));
  // A smaller learning rate while the dials settle on a new base: --lr-warmup 0.03 --lr-warmup-until 90.
  final lrWarmup = double.parse(opt('lr-warmup', '0'));
  final lrWarmupUntil = int.parse(opt('lr-warmup-until', '0'));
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

  // Progress is measured on a FIXED set of games (the evaluation): the network
  // that plays like the plain rule AI (all weights 0) is the line to beat. The
  // better of it and the saved network is where the training starts, and the best
  // network seen so far is kept apart.
  final bestFile = out.replaceFirst('.json', '_best.json');
  final zeros = List<double>.filled(n, 0);
  double baseline;
  final neutralRes = <EpisodeResult>[]; // per game of the neutral network on the validation games (for paired comparisons)
  var measured = false;
  var bestEval = 0.0;
  var bestTheta = zeros;
  if (args.contains('--keep-start') && File(bestFile).existsSync() && opt('baseline', '') != '') {
    // Resuming a run whose start is known: no need to measure it again.
    baseline = double.parse(opt('baseline', '0'));
    final saved = jsonDecode(File(bestFile).readAsStringSync()) as Map;
    bestEval = (saved['eval'] as num).toDouble();
    bestTheta = (saved['params'] as List).cast<double>();
    stdout.writeln('  neutral network (= plain rule AI): mean fitness ${baseline.toStringAsFixed(3)} (given), '
        'best so far ${bestEval.toStringAsFixed(3)}');
  } else {
    measured = true;
    stdout.writeln('measuring the start ($evalGames fixed games each, up to $evalTurns rounds) ...');
    baseline = await evaluate(Mlp(layers, zeros), evalGames, trainEvalOpponents, mix, evalTurns, workers,
        hardAdvanced: hardAdvancedTrain, seedOffset: evalSeedOffset, collect: neutralRes);
    stdout.writeln('  neutral network (= plain rule AI): mean fitness ${baseline.toStringAsFixed(3)}');
    bestEval = baseline;
    if (startGen > 0) {
      final current = await evaluate(Mlp(layers, theta), evalGames, trainEvalOpponents, mix, evalTurns, workers,
          hardAdvanced: hardAdvancedTrain, seedOffset: evalSeedOffset);
      stdout.writeln('  saved network: mean fitness ${current.toStringAsFixed(3)}');
      if (current > bestEval) {
        bestEval = current;
        bestTheta = List<double>.from(theta);
      } else if (!args.contains('--keep-start')) {
        stdout.writeln('  the saved network is no better than the neutral one: starting from neutral');
        File(out.replaceFirst('.json', '_before_reset.json'))
            .writeAsStringSync(jsonEncode({'layers': layers, 'generation': startGen, 'params': theta}));
        theta = List<double>.from(zeros);
      }
    }
  }
  if (measured || !File(bestFile).existsSync() || !args.contains('--keep-start')) {
    File(bestFile).writeAsStringSync(jsonEncode({'layers': layers, 'generation': startGen, 'eval': bestEval, 'params': bestTheta}));
  }

  stdout.writeln('training: $n weights, $pairs pairs, sigma $sigma, lr $lr, ${opponents.map((o) => o.name).join('+')}, '
      '$turns rounds, games of $mix % 2/3/4 players, $workers workers');
  final clock = Stopwatch()..start();
  for (var gen = startGen; gen < startGen + generations; gen++) {
    // The same games for every candidate of this generation.
    final gameRng = Random(seed * 100003 + gen);
    final planned = scheduled(gen + 1);
    final marathon = planned != null
        ? planned >= marathonTurns
        : (marathonEvery > 0 && (gen + 1) % marathonEvery == 0) || marathonExtra.contains(gen + 1);
    final genTurns = planned ?? (marathon ? marathonTurns : (longEvery > 0 && (gen + 1) % longEvery == 0 ? longTurns : turns));
    final gameCount = gamesOverrides[gen + 1] ??
        (gamesByTurns.isNotEmpty ? gamesFor(genTurns) : (marathon ? 1 : gamesPer));
    final games = [
      for (var i = 0; i < gameCount; i++)
        _sample(gameRng, generationPools[gen + 1] ?? (marathon && marathonPool.isNotEmpty ? marathonPool : opponents), mix,
            seed * 1000 + gen * 17 + i)
    ];
    // A marathon must meet the required opponent at least once: if none of its games has it,
    // it takes the place of a random opponent in a random game (all candidates play the same games).
    final needed = marathon ? marathonRequired : null;
    if (needed != null && !games.any((g) => g.opponents.any((o) => o.name == needed.name))) {
      final game = games[gameRng.nextInt(games.length)];
      game.opponents[gameRng.nextInt(game.opponents.length)] = needed;
    }
    // The noise of a generation depends on the generation number, so a restart does not replay old noise.
    final epsRng = Random(seed * 1000003 + gen + 1);
    final eps = [
      for (var i = 0; i < pairs; i++) [for (var j = 0; j < n; j++) _gauss(epsRng)],
    ];
    final candidates = <List<double>>[
      for (final e in eps) ...[
        [for (var j = 0; j < n; j++) theta[j] + sigma * e[j]],
        [for (var j = 0; j < n; j++) theta[j] - sigma * e[j]],
      ],
    ];
    final fitness = await _evaluateAll(candidates, games, genTurns, layers, workers, hardAdvanced: hardAdvancedTrain, undecidedWeight: undecidedWeight);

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
    // When all candidates did about the same (everybody won, or everybody lost) the
    // ranks are noise: no step then.
    final spread = fitness.reduce(max) - fitness.reduce(min);
    final noSignal = spread < 0.05;
    final lrNow = (lrWarmup > 0 && gen + 1 <= lrWarmupUntil) ? lrWarmup : lr;
    if (!noSignal) {
      for (var j = 0; j < n; j++) {
        theta[j] += lrNow / pairs * grad[j] - lrNow * weightDecay * (theta[j] - (anchor?[j] ?? 0));
      }
    } else {
      stdout.writeln('  (no signal: all candidates scored within ${spread.toStringAsFixed(3)}, no step)');
    }

    final mean = fitness.reduce((a, b) => a + b) / fitness.length;
    final best = fitness.reduce(max);
    stdout.writeln('generation ${gen + 1} (${marathon ? 'marathon, up to ' : ''}$genTurns rounds, $gameCount games each): fitness mean ${mean.toStringAsFixed(3)}, best ${best.toStringAsFixed(3)} '
        '(${(clock.elapsed.inSeconds / 60).toStringAsFixed(1)} min)');
    File(out)
      ..createSync(recursive: true)
      ..writeAsStringSync(jsonEncode({'layers': layers, 'generation': gen + 1, 'params': theta}));

    // Every few generations: how does the current network itself do, on the same games?
    if ((gen + 1) % evalEvery == 0) {
      final currentRes = <EpisodeResult>[];
      final score = await evaluate(Mlp(layers, theta), evalGames, trainEvalOpponents, mix, evalTurns, workers,
          hardAdvanced: hardAdvancedTrain, seedOffset: evalSeedOffset, collect: currentRes);
      if (neutralRes.length == currentRes.length && currentRes.isNotEmpty) {
        // Paired against the neutral network on the same games, and wins/losses apart from fitness.
        final d = [for (var i = 0; i < currentRes.length; i++) currentRes[i].fitness - neutralRes[i].fitness];
        final m = d.reduce((a, b) => a + b) / d.length;
        final v = d.fold(0.0, (a, x) => a + (x - m) * (x - m)) / (d.length - 1);
        final se = sqrt(v / d.length);
        int count(List<EpisodeResult> r, int o) => r.where((e) => e.outcome == o).length;
        final alarm = m < -0.06 || count(currentRes, -1) >= 2 * count(neutralRes, -1) + 2;
        stdout.writeln('  validation: wins ${count(currentRes, 1)} losses ${count(currentRes, -1)} '
            '(neutral wins ${count(neutralRes, 1)} losses ${count(neutralRes, -1)}), paired difference to neutral '
            '${m >= 0 ? '+' : ''}${m.toStringAsFixed(3)} (SE ${se.toStringAsFixed(3)})${alarm ? '  ALARM' : ''}');
      }
      stdout.writeln('  evaluation after generation ${gen + 1}: mean fitness ${score.toStringAsFixed(3)} '
          '(neutral ${baseline.toStringAsFixed(3)}, best ${bestEval.toStringAsFixed(3)})');
      if (score > bestEval + bestMargin) {
        bestEval = score;
        bestTheta = List<double>.from(theta);
        File(bestFile).writeAsStringSync(jsonEncode({'layers': layers, 'generation': gen + 1, 'eval': bestEval, 'params': bestTheta}));
        stdout.writeln('  new best network saved to $bestFile');
      }
    }
  }
  if (args.contains('--write-weights')) writeWeights(bestTheta, layers);
  stdout.writeln('done after ${(clock.elapsed.inSeconds / 60).toStringAsFixed(1)} minutes');
  exit(0);
}

class _Game {
  final List<Opponent> opponents;
  final int seed;
  final int slot;
  final StartDistance distance;
  _Game(this.opponents, this.seed, this.slot, this.distance);

  int get players => opponents.length + 1;
  String get label => '${players}p ${opponents.map((o) => o.name).join('+')} ${distance.name} slot $slot';
}

/// A random game: how many players (by [mix] for 2, 3, 4), who the opponents are,
/// where the network sits, how far apart everybody starts.
_Game _sample(Random r, List<Opponent> levels, List<int> mix, int seed) {
  var pick = r.nextInt(mix.fold(0, (a, b) => a + b));
  var players = 2;
  for (var i = 0; i < mix.length; i++) {
    if (pick < mix[i]) {
      players = 2 + i;
      break;
    }
    pick -= mix[i];
  }
  final opponents = [for (var i = 1; i < players; i++) levels[r.nextInt(levels.length)]];
  const distances = [StartDistance.near, StartDistance.medium, StartDistance.medium, StartDistance.far];
  return _Game(opponents, seed, r.nextInt(players), distances[r.nextInt(distances.length)]);
}

double _gauss(Random r) {
  // Box-Muller.
  final u1 = 1 - r.nextDouble(), u2 = r.nextDouble();
  return sqrt(-2 * log(u1)) * cos(2 * pi * u2);
}

/// The mean fitness of each candidate over [games], many games at once.
Future<List<double>> _evaluateAll(
    List<List<double>> candidates, List<_Game> games, int turns, List<int> layers, int workers,
    {bool hardAdvanced = false, double undecidedWeight = 0.8}) async {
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
            opponents: game.opponents,
            seed: game.seed,
            slot: game.slot,
            maxTurns: turns,
            distance: game.distance,
            hardAdvanced: hardAdvanced,
            undecidedWeight: undecidedWeight,
          ));
      results[candidate] += r.fitness / games.length;
    }
  }

  await Future.wait([for (var w = 0; w < workers; w++) worker()]);
  return results;
}

/// Plays the network in [games] random games (see [_sample]) and says how it
/// did: overall and by number of players. Won means it was the last one standing.
Future<double> evaluate(
    Mlp net, int games, List<Opponent> levels, List<int> mix, int turns, int workers,
    {bool perGame = false, bool hardAdvanced = false, int seedOffset = 0, List<EpisodeResult>? collect}) async {
  // seedOffset 0 is the fixed evaluation set; another offset gives fresh games (to check that a result was no chance).
  final rng = Random(77001 + seedOffset);
  final list = [for (var g = 0; g < games; g++) _sample(rng, levels, mix, 77000 + seedOffset + g)];
  final results = List<EpisodeResult?>.filled(games, null);
  var next = 0;
  Future<void> worker() async {
    while (true) {
      final g = next++;
      if (g >= games) return;
      final game = list[g];
      results[g] = await Isolate.run(() => playEpisode(
            network: net,
            opponents: game.opponents,
            seed: game.seed,
            slot: game.slot,
            maxTurns: turns,
            distance: game.distance,
            hardAdvanced: hardAdvanced,
          ));
    }
  }

  await Future.wait([for (var w = 0; w < workers; w++) worker()]);
  if (collect != null) collect..clear()..addAll(results.cast<EpisodeResult>());
  // One line per game (for paired comparisons between networks run on the same games).
  if (perGame) {
    for (var i = 0; i < games; i++) {
      final r = results[i]!;
      final outcome = r.outcome == 1 ? 'won' : (r.outcome == -1 ? 'lost' : 'open');
      stdout.writeln('  game ${i.toString().padLeft(2)}: ${list[i].label} -> $outcome, '
          'round ${r.turns}, fitness ${r.fitness.toStringAsFixed(3)}');
    }
  }
  String line(String name, Iterable<int> idx) {
    final i = idx.toList();
    if (i.isEmpty) return '';
    final won = i.where((k) => results[k]!.outcome == 1).length;
    final lost = i.where((k) => results[k]!.outcome == -1).length;
    final open = i.length - won - lost;
    final fit = i.fold(0.0, (a, k) => a + results[k]!.fitness) / i.length;
    return '  $name: $won won, $lost lost, $open undecided of ${i.length} (mean fitness ${fit.toStringAsFixed(3)})\n';
  }

  final buffer = StringBuffer(line('all games', List.generate(games, (i) => i)));
  for (var p = 2; p <= 4; p++) {
    buffer.write(line('$p players', [for (var i = 0; i < games; i++) if (list[i].players == p) i]));
  }
  // By opponent: the games in which that opponent took part (a game counts for each
  // kind of opponent in it).
  for (final o in levels.map((l) => l.name).toSet()) {
    buffer.write(line('vs $o', [for (var i = 0; i < games; i++) if (list[i].opponents.any((x) => x.name == o)) i]));
  }
  stdout.write(buffer);
  return results.fold(0.0, (a, r) => a + r!.fitness) / games;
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

/// An opponent by name: a rule level, or a league opponent `net:<file>` (the frozen
/// network in tool/saves/league/<file>.json plays that seat as Hard).
Opponent resolveOpponent(String n) {
  final known = Opponent.byName(n);
  if (known != null) return known;
  if (n.startsWith('net:')) {
    final file = File('tool/saves/league/${n.substring(4)}.json');
    if (file.existsSync()) {
      final params = ((jsonDecode(file.readAsStringSync()) as Map)['params'] as List).cast<double>();
      return Opponent.net(n, Mlp(hardLayers, params));
    }
    stdout.writeln('league network ${file.path} not found, plays as easy instead');
  }
  return Opponent.easy;
}
