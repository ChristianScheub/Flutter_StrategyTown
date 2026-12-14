/// The evolution strategy: try mirrored random changes of the weights, rank
/// them by how their games went, and step towards the better ones with Adam.
library;

import 'dart:math';

/// The weights being trained and what the optimiser remembers of them.
class EsState {
  List<double> theta;
  final List<double> m, v;
  int steps;

  EsState(this.theta, {List<double>? m, List<double>? v, this.steps = 0})
      : m = m ?? List.filled(theta.length, 0),
        v = v ?? List.filled(theta.length, 0);

  Map<String, dynamic> toJson() => {'params': theta, 'm': m, 'v': v, 'steps': steps};

  factory EsState.fromJson(Map<String, dynamic> json) {
    List<double>? list(String key) => (json[key] as List?)?.map((e) => (e as num).toDouble()).toList();
    return EsState(list('params')!, m: list('m'), v: list('v'), steps: (json['steps'] as int?) ?? 0);
  }
}

double _gauss(Random r) => sqrt(-2 * log(1 - r.nextDouble())) * cos(2 * pi * r.nextDouble());

/// [pairs] random directions of [length] numbers; the same for the same [seed].
List<List<double>> directions(int seed, int pairs, int length) {
  final r = Random(seed);
  return [
    for (var i = 0; i < pairs; i++) [for (var j = 0; j < length; j++) _gauss(r)]
  ];
}

/// The candidates of a generation: for every direction one step of [sigma]
/// forward and one back (in that order).
List<List<double>> candidates(List<double> theta, List<List<double>> directions, double sigma) => [
      for (final e in directions) ...[
        [for (var j = 0; j < theta.length; j++) theta[j] + sigma * e[j]],
        [for (var j = 0; j < theta.length; j++) theta[j] - sigma * e[j]],
      ],
    ];

/// The ranks of [fitness], from -0.5 (worst) to +0.5 (best); equal values get
/// the same rank, so games that do not tell candidates apart give no push.
List<double> centredRanks(List<double> fitness) {
  final order = List.generate(fitness.length, (i) => i)..sort((a, b) => fitness[a].compareTo(fitness[b]));
  final rank = List<double>.filled(fitness.length, 0);
  var start = 0;
  while (start < order.length) {
    var end = start;
    while (end + 1 < order.length && fitness[order[end + 1]] == fitness[order[start]]) {
      end++;
    }
    final shared = (start + end) / 2 / (order.length - 1) - 0.5;
    for (var k = start; k <= end; k++) {
      rank[order[k]] = shared;
    }
    start = end + 1;
  }
  return rank;
}

/// One step of [state] after the [candidates] of [directions] scored [fitness].
/// [decay] pulls the weights back towards [anchor] (the start of the training).
void step(
  EsState state,
  List<List<double>> directions,
  List<double> fitness, {
  required double sigma,
  required double learningRate,
  double decay = 0,
  List<double>? anchor,
}) {
  final rank = centredRanks(fitness);
  final pairs = directions.length;
  if (rank.every((x) => x == 0)) return;
  const beta1 = 0.9, beta2 = 0.999, epsilon = 1e-8;
  state.steps++;
  final next = List<double>.from(state.theta);
  for (var j = 0; j < next.length; j++) {
    var g = 0.0;
    for (var i = 0; i < pairs; i++) {
      g += (rank[2 * i] - rank[2 * i + 1]) * directions[i][j];
    }
    g /= pairs * sigma;
    state.m[j] = beta1 * state.m[j] + (1 - beta1) * g;
    state.v[j] = beta2 * state.v[j] + (1 - beta2) * g * g;
    final mHat = state.m[j] / (1 - pow(beta1, state.steps));
    final vHat = state.v[j] / (1 - pow(beta2, state.steps));
    next[j] += learningRate * mHat / (sqrt(vHat) + epsilon) -
        learningRate * decay * (state.theta[j] - (anchor?[j] ?? 0));
  }
  state.theta = next;
}
