import 'package:equatable/equatable.dart';

import 'mastery.dart';

/// A research in progress at one university.
class ActiveResearch extends Equatable {
  final String techId;
  final int turnsLeft;
  const ActiveResearch(this.techId, this.turnsLeft);

  ActiveResearch ticked() => ActiveResearch(techId, turnsLeft - 1);

  Map<String, dynamic> toJson() => {'techId': techId, 'turnsLeft': turnsLeft};
  factory ActiveResearch.fromJson(Map<String, dynamic> json) =>
      ActiveResearch(json['techId'] as String, json['turnsLeft'] as int);

  @override
  List<Object?> get props => [techId, turnsLeft];
}

/// What one player knows and is working on. Knowledge lives in the library:
/// without one, everything is forgotten. Military mastery is kept apart from
/// the technologies (it is not an id in [completed]) and stays when the
/// library is lost; only what runs at a university is lost.
class PlayerResearch extends Equatable {
  /// Ids of finished technologies.
  final Set<String> completed;

  /// University id -> research running there (one per university).
  final Map<String, ActiveResearch> active;

  /// Mastery level per line (a line at level 0 is not in the map).
  final Map<MasteryLine, int> mastery;

  /// University id -> mastery level running there (shares the universities
  /// with [active]: a university does one or the other).
  final Map<String, ActiveMastery> masteryActive;

  /// The highest era for which the free mastery level was given (1: none yet).
  final int giftEra;

  /// Free mastery levels waiting for the player to choose a line.
  final int giftsPending;

  /// The round after which a hack on this player's research is over (0: never hacked). The hack is active while `state.turn` is
  /// below it; the drag is derived and never stored (`CyberRules.dragOf`, arsenal concept 6.2.5). It stays when the library is lost.
  final int hackedUntil;

  /// The player whose hack set [hackedUntil] ('' : none; arsenal concept 6.2.5 rule 3, D-70). Stored for every hack and shown only to the
  /// hacker and to a victim with `cryptography` (`CyberRules.culpritSeenBy`); a later hack that refreshes [hackedUntil] replaces it.
  final String hackedBy;

  const PlayerResearch({
    this.completed = const {},
    this.active = const {},
    this.mastery = const {},
    this.masteryActive = const {},
    this.giftEra = 1,
    this.giftsPending = 0,
    this.hackedUntil = 0,
    this.hackedBy = '',
  });

  static const PlayerResearch none = PlayerResearch();

  bool get isEmpty =>
      completed.isEmpty &&
      active.isEmpty &&
      mastery.isEmpty &&
      masteryActive.isEmpty &&
      giftEra <= 1 &&
      giftsPending == 0 &&
      hackedUntil == 0 &&
      hackedBy.isEmpty;

  /// Whether the university [id] has a technology or a mastery level running.
  bool busy(String id) => active.containsKey(id) || masteryActive.containsKey(id);

  /// Universities that are working, whatever they work on.
  int get busyCount => active.length + masteryActive.length;

  /// The level of [line] (0 when never bought).
  int levelOf(MasteryLine line) => mastery[line] ?? 0;

  PlayerResearch copyWith({
    Set<String>? completed,
    Map<String, ActiveResearch>? active,
    Map<MasteryLine, int>? mastery,
    Map<String, ActiveMastery>? masteryActive,
    int? giftEra,
    int? giftsPending,
    int? hackedUntil,
    String? hackedBy,
  }) =>
      PlayerResearch(
        completed: completed ?? this.completed,
        active: active ?? this.active,
        mastery: mastery ?? this.mastery,
        masteryActive: masteryActive ?? this.masteryActive,
        giftEra: giftEra ?? this.giftEra,
        giftsPending: giftsPending ?? this.giftsPending,
        hackedUntil: hackedUntil ?? this.hackedUntil,
        hackedBy: hackedBy ?? this.hackedBy,
      );

  /// Only what differs from the default is written (old saves stay valid).
  Map<String, dynamic> toJson() => {
        'completed': completed.toList()..sort(),
        'active': {for (final e in active.entries) e.key: e.value.toJson()},
        if (mastery.isNotEmpty)
          'mastery': {for (final l in MasteryLine.values) if (levelOf(l) > 0) l.name: levelOf(l)},
        if (masteryActive.isNotEmpty) 'masteryActive': {for (final e in masteryActive.entries) e.key: e.value.toJson()},
        if (giftEra > 1) 'giftEra': giftEra,
        if (giftsPending > 0) 'giftsPending': giftsPending,
        if (hackedUntil > 0) 'hackedUntil': hackedUntil,
        if (hackedBy.isNotEmpty) 'hackedBy': hackedBy,
      };

  factory PlayerResearch.fromJson(Map<String, dynamic> json) => PlayerResearch(
        completed: {...(json['completed'] as List<dynamic>? ?? const []).cast<String>()},
        active: {
          for (final e in (json['active'] as Map<String, dynamic>? ?? const {}).entries)
            e.key: ActiveResearch.fromJson(e.value as Map<String, dynamic>),
        },
        mastery: {
          for (final e in (json['mastery'] as Map<String, dynamic>? ?? const {}).entries)
            MasteryLine.values.firstWhere((l) => l.name == e.key): e.value as int,
        },
        masteryActive: {
          for (final e in (json['masteryActive'] as Map<String, dynamic>? ?? const {}).entries)
            e.key: ActiveMastery.fromJson(e.value as Map<String, dynamic>),
        },
        giftEra: json['giftEra'] as int? ?? 1,
        giftsPending: json['giftsPending'] as int? ?? 0,
        hackedUntil: json['hackedUntil'] as int? ?? 0,
        hackedBy: json['hackedBy'] as String? ?? '',
      );

  @override
  List<Object?> get props => [completed, active, mastery, masteryActive, giftEra, giftsPending, hackedUntil, hackedBy];
}
