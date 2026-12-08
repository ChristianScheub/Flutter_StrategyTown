import 'package:equatable/equatable.dart';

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
/// without one, everything is forgotten.
class PlayerResearch extends Equatable {
  /// Ids of finished technologies.
  final Set<String> completed;

  /// University id -> research running there (one per university).
  final Map<String, ActiveResearch> active;

  const PlayerResearch({this.completed = const {}, this.active = const {}});

  static const PlayerResearch none = PlayerResearch();

  bool get isEmpty => completed.isEmpty && active.isEmpty;

  PlayerResearch copyWith({Set<String>? completed, Map<String, ActiveResearch>? active}) =>
      PlayerResearch(completed: completed ?? this.completed, active: active ?? this.active);

  Map<String, dynamic> toJson() => {
        'completed': completed.toList()..sort(),
        'active': {for (final e in active.entries) e.key: e.value.toJson()},
      };

  factory PlayerResearch.fromJson(Map<String, dynamic> json) => PlayerResearch(
        completed: {...(json['completed'] as List<dynamic>? ?? const []).cast<String>()},
        active: {
          for (final e in (json['active'] as Map<String, dynamic>? ?? const {}).entries)
            e.key: ActiveResearch.fromJson(e.value as Map<String, dynamic>),
        },
      );

  @override
  List<Object?> get props => [completed, active];
}
