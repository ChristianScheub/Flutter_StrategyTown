import 'package:equatable/equatable.dart';

/// A few numbers of every player at the end of one round, kept for the
/// statistics' timeline. Small on purpose: one entry per round for the whole
/// game is saved with it.
class RoundStats extends Equatable {
  /// The round that ended.
  final int round;

  /// Player id -> its [PlayerRoundStats].
  final Map<String, PlayerRoundStats> players;

  const RoundStats({required this.round, required this.players});

  Map<String, dynamic> toJson() => {
        'r': round,
        'p': {for (final e in players.entries) e.key: e.value.toJson()},
      };

  factory RoundStats.fromJson(Map<String, dynamic> json) => RoundStats(
        round: json['r'] as int,
        players: {
          for (final e in (json['p'] as Map<String, dynamic>).entries)
            e.key: PlayerRoundStats.fromJson((e.value as List<dynamic>).cast<int>()),
        },
      );

  @override
  List<Object?> get props => [round, players];
}

/// One player's numbers in a [RoundStats].
class PlayerRoundStats extends Equatable {
  final int score;
  final int production;
  final int army;
  final int cities;

  const PlayerRoundStats({
    required this.score,
    required this.production,
    required this.army,
    required this.cities,
  });

  List<int> toJson() => [score, production, army, cities];

  factory PlayerRoundStats.fromJson(List<int> v) => PlayerRoundStats(
        score: v.isNotEmpty ? v[0] : 0,
        production: v.length > 1 ? v[1] : 0,
        army: v.length > 2 ? v[2] : 0,
        cities: v.length > 3 ? v[3] : 0,
      );

  @override
  List<Object?> get props => [score, production, army, cities];
}
