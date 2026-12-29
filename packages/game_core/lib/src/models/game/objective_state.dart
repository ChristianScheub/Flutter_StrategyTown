import 'package:equatable/equatable.dart';

/// What a mission says about a computer side: `directed` is played by the computer player under the orders of the
/// mission and the side's `SideBrief`. `assault` and `guard` are only read: no mission gives them any more, and they stay
/// so that an old save reaches the message "This mission was rebuilt" instead of failing to parse (concept 11.2).
enum SeatRole { assault, guard, directed }

/// Things that happened once and that a goal or a star may ask about later.
enum Counter { harvested, ruinFound, warDeclared, unitStarved, twoUniversitiesBusy }

/// How a mission ended.
final class Verdict extends Equatable {
  const Verdict({required this.won, required this.round, this.stars = 0});

  final bool won;
  final int round;
  final int stars;

  Map<String, dynamic> toJson() => {'won': won, 'round': round, if (stars != 0) 'stars': stars};

  factory Verdict.fromJson(Map<String, dynamic> json) =>
      Verdict(won: json['won'] as bool, round: json['round'] as int, stars: json['stars'] as int? ?? 0);

  @override
  List<Object?> get props => [won, round, stars];
}

/// The progress of a mission. Its definition (goals, triggers, locks) is not saved: it is looked up by the
/// scenario id. Maps and sets are written sorted, because the checksum of a game hashes its JSON in order.
final class ObjectiveState extends Equatable {
  const ObjectiveState({
    required this.side,
    required this.stage,
    this.since = 1,
    this.lost = const {},
    this.done = const {},
    this.fired = const {},
    this.tags = const {},
    this.streaks = const {},
    this.due = const {},
    this.verdict,
  });

  /// The player who plays for the goals.
  final String side;

  /// The id of the current stage and the round it began.
  final String stage;
  final int since;

  /// What was destroyed, captured, killed or starved: player id -> unit or building type name -> count.
  final Map<String, Map<String, int>> lost;
  final Set<Counter> done;

  /// The ids of the triggers that have fired.
  final Set<String> fired;

  /// Named groups of units: name -> unit ids.
  final Map<String, List<String>> tags;

  /// Rounds in a row a lasting condition has held: its id -> count.
  final Map<String, int> streaks;
  final Verdict? verdict;

  /// Triggers that gave notice and have yet to act: trigger id -> the round they act in.
  final Map<String, int> due;

  ObjectiveState copyWith({
    String? stage,
    int? since,
    Map<String, Map<String, int>>? lost,
    Set<Counter>? done,
    Set<String>? fired,
    Map<String, List<String>>? tags,
    Map<String, int>? streaks,
    Map<String, int>? due,
    Verdict? verdict,
  }) =>
      ObjectiveState(
        side: side,
        stage: stage ?? this.stage,
        since: since ?? this.since,
        lost: lost ?? this.lost,
        done: done ?? this.done,
        fired: fired ?? this.fired,
        tags: tags ?? this.tags,
        streaks: streaks ?? this.streaks,
        due: due ?? this.due,
        verdict: verdict ?? this.verdict,
      );

  static Map<String, T> _sorted<T>(Map<String, T> map) => {for (final k in map.keys.toList()..sort()) k: map[k] as T};

  Map<String, dynamic> toJson() => {
        'side': side,
        'stage': stage,
        'since': since,
        if (lost.isNotEmpty) 'lost': {for (final e in _sorted(lost).entries) e.key: _sorted(e.value)},
        if (done.isNotEmpty) 'done': [for (final c in Counter.values) if (done.contains(c)) c.name],
        if (fired.isNotEmpty) 'fired': fired.toList()..sort(),
        if (tags.isNotEmpty) 'tags': _sorted(tags),
        if (streaks.isNotEmpty) 'streaks': _sorted(streaks),
        if (due.isNotEmpty) 'due': _sorted(due),
        if (verdict != null) 'verdict': verdict!.toJson(),
      };

  factory ObjectiveState.fromJson(Map<String, dynamic> json) => ObjectiveState(
        side: json['side'] as String,
        stage: json['stage'] as String,
        since: json['since'] as int,
        lost: {
          for (final e in (json['lost'] as Map<String, dynamic>? ?? const {}).entries)
            e.key: {for (final c in (e.value as Map<String, dynamic>).entries) c.key: c.value as int},
        },
        done: {for (final name in (json['done'] as List? ?? const [])) Counter.values.byName(name as String)},
        fired: {...(json['fired'] as List? ?? const []).cast<String>()},
        tags: {
          for (final e in (json['tags'] as Map<String, dynamic>? ?? const {}).entries)
            e.key: (e.value as List).cast<String>(),
        },
        streaks: {for (final e in (json['streaks'] as Map<String, dynamic>? ?? const {}).entries) e.key: e.value as int},
        due: {for (final e in (json['due'] as Map<String, dynamic>? ?? const {}).entries) e.key: e.value as int},
        verdict: json['verdict'] == null ? null : Verdict.fromJson(json['verdict'] as Map<String, dynamic>),
      );

  @override
  List<Object?> get props => [side, stage, since, lost, done, fired, tags, streaks, due, verdict];
}
