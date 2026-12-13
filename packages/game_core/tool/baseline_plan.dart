/// The games of the baseline measurement of the Adaptive AI, and how a game is
/// scored. See MEASURING.md.
library;

/// Play styles used as opponents (`Doctrine.name`).
const styles = ['rusher', 'turtle', 'boomer', 'skyAndSea', 'raider', 'balanced'];

/// The network player and the same brain without the network.
const adaptive = 'hard';
const plain = 'hardRules';

/// One game of the plan.
class Job {
  /// Block of the plan (A..F).
  final String block;

  /// Which opponent (or table size) within the block.
  final String cell;

  /// The player that is measured: [adaptive] or [plain].
  final String subject;

  /// Number of the game within its cell; the same number means the same map,
  /// seats and opponents for both subjects.
  final int index;

  final int seed;
  final String distance;

  /// The players in seat order (see `parsePlayerSpec`).
  final List<String> seats;

  /// The seat of the subject (0-based).
  final int seat;

  const Job(this.block, this.cell, this.subject, this.index, this.seed, this.distance, this.seats, this.seat);

  String get id => '$block-$cell-$subject-$index';
}

const _distances = ['near', 'medium', 'far'];

Job _job(String block, String cell, String subject, int index, int seedBase, List<String> opponents) {
  // The subject moves through the seats, so it plays every start position.
  final seat = index % (opponents.length + 1);
  final seats = [...opponents]..insert(seat, subject);
  return Job(block, cell, subject, index, seedBase + index, _distances[index % _distances.length], seats, seat);
}

/// All games with index [from] (inclusive) to [to] (exclusive) per cell; the
/// cell of block C has twice as many. Ordered by index, so that a run that is
/// stopped early has every cell filled about equally.
List<Job> plan({int from = 0, int to = 100}) {
  final jobs = <Job>[];
  for (var i = from; i < to; i++) {
    for (final subject in [adaptive, plain]) {
      for (final style in styles) {
        jobs.add(_job('A', style, subject, i, 100000, ['$plain@$style']));
      }
      final randomStyle = styles[i % styles.length];
      final noise = const ['0.5', '1.0', '1.5'][(i ~/ styles.length) % 3];
      jobs.add(_job('B', 'random', subject, i, 200000, ['$plain@$randomStyle~$noise']));
      jobs.add(_job('D', 'veryHard', subject, i, 400000, ['mediumEnhanced']));
      jobs.add(_job('E', 'medium', subject, i, 500000, ['medium']));
      for (final players in [3, 4]) {
        jobs.add(_job('F', '${players}p', subject, i, 600000 + players * 10000,
            [for (var k = 0; k < players - 1; k++) '$plain@${styles[(i + k * 2) % styles.length]}']));
      }
    }
    // Against Hard only the network is measured: Hard against itself says nothing.
    for (final j in [2 * i, 2 * i + 1]) {
      jobs.add(_job('C', 'hard', adaptive, j, 300000, [plain]));
    }
  }
  return jobs;
}

/// What a game is worth to the player in [seat]: 1 won, 0 lost, ½ open. A game
/// without a winner counts by the standing at the end (0.2 either way).
double score(Map<String, dynamic> game, int seat) {
  final winners = (game['winners'] as List).cast<int>();
  if (winners.isNotEmpty) return winners.contains(seat) ? 1 : 0;
  final standing = ((game['standing'] as List)[seat] as num).toDouble();
  if (standing >= 0.2) return 1;
  if (standing <= -0.2) return 0;
  return 0.5;
}
