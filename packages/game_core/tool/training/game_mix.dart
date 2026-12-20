/// Which games the network is trained on: opponents, number of players and
/// game options, drawn at random. The shares are those of the training plan.
library;

import 'dart:math';

import 'package:game_core/game_core.dart';

import '../baseline_plan.dart' show styles;

/// The seat of the learning player, written like the other seats.
const learner = 'hard';

/// An opponent that plays the built-in network (the one in the game).
const oldNetwork = 'hard';

/// One game: who plays and under which options. Everything a game needs, so
/// that it can be played in any isolate and comes out the same every time.
class GameSpec {
  final int seed;

  /// The players in seat order, see `parsePlayerSpec`.
  final List<String> seats;

  /// The seat of the learning player (0-based).
  final int learnerSeat;

  final StartDistance distance;
  final bool fog;
  final bool deep;
  final EventFrequency events;

  const GameSpec({
    required this.seed,
    required this.seats,
    required this.learnerSeat,
    this.distance = StartDistance.medium,
    this.fog = true,
    this.deep = true,
    this.events = EventFrequency.off,
  });

  @override
  String toString() => '${seats.length}p seed $seed seat $learnerSeat ${distance.name}'
      '${fog ? ' fog' : ''}${deep ? ' deep' : ''}${events == EventFrequency.off ? '' : ' events'} ${seats.join(' ')}';
}

/// The shares of everything a game is drawn from, in percent.
class GameMix {
  final Map<String, int> opponents;
  final Map<int, int> players;
  final Map<StartDistance, int> distances;
  final int fog, deep, events;

  /// How many of the play-style and erratic opponents start with the head
  /// start of Very hard.
  final int headStart;

  const GameMix({
    this.opponents = const {
      'style': 36,
      'erratic': 12,
      'veryHard': 12,
      'hard': 10,
      'oldNetwork': 10,
      'medium': 5,
      'berserker': 6,
      'bunker': 3,
      'tycoon': 6,
    },
    this.players = const {2: 28, 3: 45, 4: 18, 5: 4, 6: 2, 7: 2, 8: 1},
    this.distances = const {StartDistance.near: 60, StartDistance.medium: 30, StartDistance.far: 10},
    this.fog = 75,
    this.deep = 75,
    this.events = 30,
    this.headStart = 50,
  });

  /// The first phase: always the same two opponents, two players on the small
  /// map, so that a change of the network shows clearly and games get decided.
  static const fixedFrame = GameMix(
    opponents: {'hardBalanced': 50, 'veryHardBalanced': 50},
    players: {2: 100},
    distances: {StartDistance.near: 100},
    events: 0,
  );

  /// The same frame with a step between Hard and Very hard (only the double
  /// start resources of Very hard) instead of Hard: 60 % that step, 40 % Very hard.
  static const steppedFrame = GameMix(
    opponents: {'hardRes': 60, 'veryHardBalanced': 40},
    players: {2: 100},
    distances: {StartDistance.near: 100},
    events: 0,
  );

  /// The mixes the trainer can be started with.
  static const named = {'full': GameMix(), 'fixed': fixedFrame, 'stepped': steppedFrame};

  static T _pick<T>(Random r, Map<T, int> shares) {
    var left = r.nextInt(shares.values.fold(0, (a, b) => a + b));
    for (final e in shares.entries) {
      left -= e.value;
      if (left < 0) return e.key;
    }
    return shares.keys.last;
  }

  /// One opponent, as a seat.
  String opponent(Random r) {
    final kind = _pick(r, opponents);
    final style = styles[r.nextInt(styles.length)];
    final head = r.nextInt(100) < headStart ? '+head' : '';
    return switch (kind) {
      'style' => 'hardRules@$style$head',
      'erratic' => 'hardRules@$style~${const ['0.5', '1.0', '1.5'][r.nextInt(3)]}$head',
      'veryHard' => 'mediumEnhanced',
      'hard' => 'hardRules',
      'hardBalanced' => 'hardRules@balanced',
      'veryHardBalanced' => 'mediumEnhanced@balanced',
      'hardRes' => 'hardRules@balanced+res',
      'oldNetwork' => oldNetwork,
      'medium' => 'medium',
      'berserker' || 'bunker' || 'tycoon' => kind,
      _ => throw StateError('unknown kind of opponent: $kind'),
    };
  }

  /// A random game on the map of [seed].
  GameSpec sample(Random r, int seed) {
    final count = _pick(r, players);
    final seat = r.nextInt(count);
    final seats = [for (var i = 0; i < count - 1; i++) opponent(r)]..insert(seat, learner);
    bool chance(int percent) => r.nextInt(100) < percent;
    return GameSpec(
      seed: seed,
      seats: seats,
      learnerSeat: seat,
      distance: _pick(r, distances),
      fog: chance(fog),
      deep: chance(deep),
      events: chance(events) ? EventFrequency.normal : EventFrequency.off,
    );
  }

  /// [count] games on the maps from [firstSeed] on.
  List<GameSpec> games(int count, {required int firstSeed}) {
    final r = Random(firstSeed);
    return [for (var i = 0; i < count; i++) sample(r, firstSeed + i)];
  }
}

/// Seeds of the validation games. Training never draws from this range.
const validationSeed = 500000;

/// The first seed of the training games of [generation] (room for 10000 games
/// each, far from the validation games).
int trainingSeed(int generation) => 10000000 + generation * 10000;
