import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:game_core/src/agents/neural/episode.dart';
import 'package:game_core/src/agents/neural/hard_weights.dart';
import 'package:game_core/src/agents/neural/mlp.dart';
import 'package:game_core/src/agents/neural/neural_agent.dart';

/// Plays one game with a network and prints the dials it sets over time: what the
/// network really does. Dials stuck at -1 or +1, all equal, or never changing mean a
/// degenerate or a dead network. One game, one core.
///
///   dart run tool/knob_probe.dart [--weights tool/saves/hard_net.json] [--seed 5]
///       [--turns 200] [--opponents medium,easy]
void main(List<String> args) {
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final file = opt('weights', 'tool/saves/hard_net.json');
  final params = (jsonDecode(File(file).readAsStringSync()) as Map)['params'] as List;
  final net = Mlp(hardLayers, params.cast<double>());
  final opponents = [
    for (final n in opt('opponents', 'medium,easy').split(',')) Opponent.byName(n) ?? Opponent.easy,
  ];
  traceKnobs = true;
  final result = playEpisode(
    network: net,
    opponents: opponents,
    seed: int.parse(opt('seed', '5')),
    maxTurns: int.parse(opt('turns', '200')),
  );
  final rows = [for (final r in knobTrace) if (r.$2 == 'ai_player_1') r];
  const names = [
    'aggression', 'caution', 'expansion', 'armySize', 'martialRes', 'navalAirRes', 'ranged',
    'siege', 'air', 'sea', 'pacts', 'alliances', 'targetWeak', 'eagerness',
  ];
  stdout.writeln('weights: $file, norm ${sqrt(params.fold<double>(0, (a, b) => a + (b as double) * b)).toStringAsFixed(3)}');
  stdout.writeln('game: outcome ${result.outcome}, ${result.turns} rounds, fitness ${result.fitness.toStringAsFixed(3)}, ${rows.length} decisions');
  stdout.writeln('turn  ${names.map((n) => n.substring(0, min(5, n.length)).padLeft(6)).join()}');
  for (var i = 0; i < rows.length; i += max(1, rows.length ~/ 12)) {
    final r = rows[i];
    stdout.writeln('${r.$1.toString().padLeft(4)}  ${r.$3.map((v) => v.toStringAsFixed(2).padLeft(6)).join()}');
  }
  stdout.writeln('');
  stdout.writeln('dial          min     max    mean     std');
  for (var d = 0; d < names.length && rows.isNotEmpty; d++) {
    final v = [for (final r in rows) r.$3[d]];
    final mean = v.reduce((a, b) => a + b) / v.length;
    final std = sqrt(v.fold<double>(0, (a, b) => a + (b - mean) * (b - mean)) / v.length);
    stdout.writeln('${names[d].padRight(12)} ${v.reduce(min).toStringAsFixed(3).padLeft(7)} ${v.reduce(max).toStringAsFixed(3).padLeft(7)} '
        '${mean.toStringAsFixed(3).padLeft(7)} ${std.toStringAsFixed(3).padLeft(7)}');
  }
}
