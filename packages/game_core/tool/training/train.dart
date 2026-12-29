import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:game_core/src/agents/neural/hard_weights.dart';
import 'package:game_core/src/agents/neural/mlp.dart';

import 'environment.dart';
import 'es.dart';
import 'game_mix.dart';
import 'package:game_core/game_core.dart' show CentralAi;

/// Trains the network of the Adaptive AI with an evolution strategy. See
/// README.md in this folder.
///
/// ```
///   dart run tool/training/train.dart --out <dir> [--generations 40]
///       [--pairs 28] [--games 5] [--sigma 0.05] [--lr 0.01] [--decay 0.02]
///       [--rounds 600] [--long-every 8] [--long-rounds 1000] [--workers 7]
///       [--validate-every 5] [--validation-games 100] [--mix full|fixed|stepped]
///       [--from <state.json of another run>]
/// ```
///
/// Starts from the built-in weights; a run in an existing `<dir>` goes on where
/// it stopped.
Future<void> main(List<String> args) async {
  CentralAi.install();
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final out = opt('out', '');
  if (out.isEmpty) {
    stderr.writeln('usage: train.dart --out <dir> [--generations 40] [--workers 7]');
    exit(64);
  }
  final mix = opt('mix', 'full');
  if (!GameMix.named.containsKey(mix)) {
    stderr.writeln('unknown mix "$mix", there are: ${GameMix.named.keys.join(', ')}');
    exit(64);
  }
  final options = TrainOptions(
    mixName: mix,
    mix: GameMix.named[mix]!,
    pairs: int.parse(opt('pairs', '28')),
    games: int.parse(opt('games', '5')),
    sigma: double.parse(opt('sigma', '0.05')),
    learningRate: double.parse(opt('lr', '0.01')),
    decay: double.parse(opt('decay', '0.02')),
    rounds: int.parse(opt('rounds', '600')),
    longEvery: int.parse(opt('long-every', '8')),
    longRounds: int.parse(opt('long-rounds', '1000')),
    workers: int.parse(opt('workers', '${max(1, Platform.numberOfProcessors - 1)}')),
    validateEvery: int.parse(opt('validate-every', '5')),
    validationGames: int.parse(opt('validation-games', '100')),
    from: opt('from', ''),
  );
  await train(Directory(out), int.parse(opt('generations', '40')), options, log: stdout.writeln);
  exit(0);
}

class TrainOptions {
  final int pairs, games, workers, validateEvery, validationGames;

  /// The round limit of a training game and of every validation game.
  final int rounds;

  /// Every [longEvery]th generation plays up to [longRounds] instead, so the
  /// network meets the late game too (0: never). Long games cost many times
  /// as much as short ones.
  final int longEvery, longRounds;
  final double sigma, learningRate, decay;
  final GameMix mix;

  /// Kept in the state, so a run is never continued on other games.
  final String mixName;

  /// A `state.json` of another run: a new run starts from its weights instead
  /// of the built-in ones (empty: built-in). Ignored once the run has a state.
  final String from;

  const TrainOptions({
    this.pairs = 28,
    this.games = 5,
    this.sigma = 0.05,
    this.learningRate = 0.01,
    this.decay = 0.02,
    this.rounds = 600,
    this.longEvery = 8,
    this.longRounds = 1000,
    this.workers = 7,
    this.validateEvery = 5,
    this.validationGames = 100,
    this.mix = const GameMix(),
    this.mixName = 'full',
    this.from = '',
  });
}

/// Runs [generations] more generations in [dir]. The directory holds
/// `state.json` (weights, optimiser, generation), `best.json` (the best weights
/// on the validation games), `history.jsonl` (one line per generation) and
/// `games.jsonl` (one line per training game, with the time it took).
/// While a generation is being played, its finished games are kept in
/// `part-*.jsonl`, so a stopped run goes on with the games still missing.
Future<void> train(Directory dir, int generations, TrainOptions o, {void Function(String)? log}) async {
  dir.createSync(recursive: true);
  final stateFile = File('${dir.path}/state.json');
  final history = File('${dir.path}/history.jsonl');
  const layers = hardLayers;

  late final EsState state;
  late final List<double> start;
  var generation = 0;
  List<double>? startValidation;
  var best = 0.0;
  if (stateFile.existsSync()) {
    final json = jsonDecode(stateFile.readAsStringSync()) as Map<String, dynamic>;
    if ((json['mix'] ?? 'full') != o.mixName) {
      throw StateError('this run was started with --mix ${json['mix'] ?? 'full'}');
    }
    if (json['rounds'] != o.rounds || json['validationGames'] != o.validationGames) {
      throw StateError('this run was started with --rounds ${json['rounds']} --validation-games '
          '${json['validationGames']}; its validation would not compare otherwise');
    }
    state = EsState.fromJson(json);
    start = (json['start'] as List).map((e) => (e as num).toDouble()).toList();
    generation = json['generation'] as int;
    startValidation = (json['startValidation'] as List?)?.map((e) => (e as num).toDouble()).toList();
    best = (json['best'] as num?)?.toDouble() ?? 0;
    log?.call('Weiter ab Generation $generation.');
  } else if (o.from.isNotEmpty) {
    final json = jsonDecode(File(o.from).readAsStringSync()) as Map<String, dynamic>;
    final weights = (json['params'] as List).map((e) => (e as num).toDouble()).toList();
    if (weights.length != hardWeights.length) {
      throw StateError('${o.from} has ${weights.length} weights, the network needs ${hardWeights.length}');
    }
    // The weights are the new starting point; the optimiser begins afresh.
    start = List<double>.from(weights);
    state = EsState(List<double>.from(weights));
    log?.call('Start mit den Gewichten aus ${o.from}.');
  } else {
    start = List<double>.from(hardWeights);
    state = EsState(List<double>.from(hardWeights));
  }

  /// Written to a second file and renamed, so a kill never leaves half a state.
  void save() {
    final part = File('${stateFile.path}.part')
      ..writeAsStringSync(jsonEncode({
        ...state.toJson(),
        'layers': layers,
        'mix': o.mixName,
        'generation': generation,
        'rounds': o.rounds,
        'validationGames': o.validationGames,
        'start': start,
        if (startValidation != null) 'startValidation': startValidation,
        'best': best,
      }));
    part.renameSync(stateFile.path);
  }

  final validation = o.mix.games(o.validationGames, firstSeed: validationSeed);
  if (startValidation == null && o.validationGames > 0) {
    log?.call('Zuerst die Ausgangswerte: ${validation.length} Partien mit dem Start-Netz ...');
    final part = PartCache(File('${dir.path}/part-start.jsonl'), 'start ${o.rounds}', validation.length);
    startValidation = [for (final r in await playAll([start], validation, layers, o, log: log, part: part)) r.fitness];
    save();
    part.delete();
  }

  final end = generation + generations;
  while (generation < end) {
    final clock = Stopwatch()..start();
    final games = o.mix.games(o.games, firstSeed: trainingSeed(generation));
    final dirs = directions(1000003 + generation, o.pairs, state.theta.length);
    // The unchanged weights play the same games too, as a control.
    final tried = [...candidates(state.theta, dirs, o.sigma), state.theta];
    final long = o.longEvery > 0 && (generation + 1) % o.longEvery == 0;
    log?.call('Generation ${generation + 1}: ${tried.length * games.length} Partien'
        '${long ? ' (eine lange, bis Runde ${o.longRounds})' : ''} ...');
    final rounds = long ? o.longRounds : o.rounds;
    final part = PartCache(File('${dir.path}/part-generation.jsonl'),
        '${generation + 1} ${o.pairs} ${o.games} ${o.sigma} $rounds', tried.length * games.length);
    final results = await playAll(tried, games, layers, o, rounds: rounds, log: log, part: part);
    final fitness = [
      for (var i = 0; i < tried.length; i++)
        results.sublist(i * games.length, (i + 1) * games.length).fold(0.0, (a, r) => a + r.fitness) / games.length
    ];
    final control = fitness.removeLast();
    step(state, dirs, fitness,
        sigma: o.sigma, learningRate: o.learningRate, decay: o.decay, anchor: start);
    generation++;

    final line = <String, dynamic>{
      'generation': generation,
      'fitness': fitness.reduce((a, b) => a + b) / fitness.length,
      'control': control,
      'rounds': long ? o.longRounds : o.rounds,
      'seconds': clock.elapsed.inSeconds,
    };
    if (o.validationGames > 0 && generation % o.validateEvery == 0) {
      log?.call('Kontrollmessung: ${validation.length} Partien ...');
      final checkPart =
          PartCache(File('${dir.path}/part-check.jsonl'), '$generation ${o.rounds}', validation.length);
      final now = await playAll([state.theta], validation, layers, o, log: log, part: checkPart);
      final d = [for (var i = 0; i < now.length; i++) now[i].fitness - startValidation![i]];
      final mean = d.reduce((a, b) => a + b) / d.length;
      final variance = d.fold(0.0, (a, x) => a + (x - mean) * (x - mean)) / max(1, d.length - 1);
      line['validation'] = {
        'won': now.where((r) => r.result == 1).length,
        'lost': now.where((r) => r.result == -1).length,
        'games': now.length,
        'gain': mean,
        'error': sqrt(variance / d.length),
      };
      if (mean > best) {
        best = mean;
        File('${dir.path}/best.json')
            .writeAsStringSync(jsonEncode({'layers': layers, 'generation': generation, 'gain': mean, 'params': state.theta}));
      }
    }
    // What every game was and cost, to see where the time goes.
    File('${dir.path}/games.jsonl').writeAsStringSync([
      for (var i = 0; i < results.length; i++)
        '${jsonEncode({
          'generation': generation,
          'candidate': i ~/ games.length,
          'players': games[i % games.length].seats.length,
          'distance': games[i % games.length].distance.name,
          'seats': games[i % games.length].seats,
          'result': results[i].result,
          'rounds': results[i].rounds,
          'ms': results[i].millis,
        })}\n'
    ].join(), mode: FileMode.append);
    history.writeAsStringSync('${jsonEncode(line)}\n', mode: FileMode.append);
    save();
    part.delete();
    final checkFile = File('${dir.path}/part-check.jsonl');
    if (checkFile.existsSync()) checkFile.deleteSync();
    log?.call('Generation $generation fertig nach ${(clock.elapsed.inSeconds / 60).round()} Minuten. Gespeichert.');
  }
}

/// The finished games of the step being played, one line each, under a first
/// line that names the step. A file of another step is thrown away.
class PartCache {
  final File file;
  final String step;
  final int total;
  final Map<int, Outcome> done = {};

  PartCache(this.file, this.step, this.total) {
    if (file.existsSync()) {
      final lines = file.readAsLinesSync();
      if (lines.isNotEmpty && _read(lines.first)?['step'] == step && _read(lines.first)?['total'] == total) {
        for (final line in lines.skip(1)) {
          // A line cut off by a kill is played again.
          final j = _read(line);
          if (j == null) continue;
          done[j['i'] as int] = Outcome(j['result'] as int, j['rounds'] as int, (j['fitness'] as num).toDouble(),
              millis: j['ms'] as int? ?? 0);
        }
      }
    }
    file.writeAsStringSync('${jsonEncode({'step': step, 'total': total})}\n'
        '${done.entries.map((e) => _line(e.key, e.value)).join()}');
  }

  static Map<String, dynamic>? _read(String line) {
    try {
      return jsonDecode(line) as Map<String, dynamic>;
    } on FormatException {
      return null;
    }
  }

  static String _line(int i, Outcome o) =>
      '${jsonEncode({
        'i': i,
        'result': o.result,
        'rounds': o.rounds,
        'fitness': o.fitness,
        'ms': o.millis,
      })}\n';

  void add(int i, Outcome outcome) {
    done[i] = outcome;
    file.writeAsStringSync(_line(i, outcome), mode: FileMode.append, flush: true);
  }

  void delete() {
    if (file.existsSync()) file.deleteSync();
  }
}

/// Plays every game with every set of weights, [TrainOptions.workers] at a
/// time, each in an isolate of its own. The results are ordered by weights,
/// then by game. A game that crashes counts as open and even; if more than a
/// tenth of the games crash something is broken and the run stops.
Future<List<Outcome>> playAll(List<List<double>> weights, List<GameSpec> games, List<int> layers, TrainOptions o,
    {int? rounds,
    void Function(String)? log,
    PartCache? part,
    Future<Outcome> Function(GameSpec, List<int>, List<double>, int) play = _playInIsolate}) async {
  final results = List<Outcome?>.filled(weights.length * games.length, null);
  part?.done.forEach((i, outcome) => results[i] = outcome);
  var next = 0, done = results.where((r) => r != null).length, crashed = 0;
  if (done > 0) log?.call('  $done Partien sind schon gespielt, es geht dort weiter.');
  Future<void> worker() async {
    while (next < results.length) {
      final i = next++;
      if (results[i] != null) continue;
      try {
        final outcome = await play(games[i % games.length], layers, weights[i ~/ games.length], rounds ?? o.rounds);
        results[i] = outcome;
        part?.add(i, outcome);
      } catch (e) {
        log?.call('  Fehler in einer Partie (${games[i % games.length]}): $e');
        results[i] = const Outcome(0, 0, 0);
        if (++crashed > max(3, results.length ~/ 10)) {
          throw StateError('too many games crash ($crashed)');
        }
      }
      if (++done % 20 == 0) log?.call('  $done von ${results.length} Partien');
    }
  }

  await Future.wait([for (var w = 0; w < o.workers; w++) worker()]);
  return results.cast<Outcome>();
}

// A function of its own, so the isolate takes only these four values along.
Future<Outcome> _playInIsolate(GameSpec game, List<int> layers, List<double> weights, int rounds) =>
    Isolate.run(() => playGame(game, Mlp(layers, weights), maxRounds: rounds));
