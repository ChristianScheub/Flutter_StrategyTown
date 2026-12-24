import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';



/// What the research autopilot researches.
enum ResearchGoal {
  recommended('Recommended path', 'Follows the star of the tech tree.'),
  era('Reach an era', 'Researches what opens the chosen era, key technology first.'),
  tech('Reach one technology', 'Researches the technology and everything it needs.');

  final String _label, _help;
  const ResearchGoal(this._label, this._help);

  String get label => tr('researchGoal:$name.title', fallback: _label);
  String get help => tr('researchGoal:$name.help', fallback: _help);
}

/// Breaks ties between technologies that fit the goal.
enum ResearchPreference {
  balanced('Balanced'),
  economy('Economy'),
  military('Military');

  final String _label;
  const ResearchPreference(this._label);

  String get label => tr('researchPreference:$name.title', fallback: _label);
}

/// The settings of the research autopilot (app only, saved next to the game).
class ResearchSettings {
  final bool enabled;
  final ResearchGoal goal;

  /// The era (2 to the top era of the tree) of the goal "Reach an era".
  final int era;

  /// The technology of the goal "Reach one technology".
  final String? techId;

  /// How many technologies the way to [techId] had when the goal was set from the research screen, for "2 of 13 done"
  /// (0: not known, e.g. a goal set in the autopilot window). Only a display: the planner does not read it.
  final int goalSteps;
  final ResearchPreference preference;

  /// Technologies a rival or ally has are cheaper (catch-up): take them first.
  final bool preferRival;

  /// Free era gift: false asks the player, true picks the line with most units.
  final bool pickGift;

  /// Buy mastery levels with a university that would be idle.
  final bool mastery;

  /// Build more libraries and universities (done by the architects, shared
  /// with their goal "Research buildings").
  final bool buildMore;

  const ResearchSettings({
    this.enabled = false,
    this.goal = ResearchGoal.recommended,
    this.era = 2,
    this.techId,
    this.goalSteps = 0,
    this.preference = ResearchPreference.balanced,
    this.preferRival = true,
    this.pickGift = false,
    this.mastery = false,
    this.buildMore = false,
  });

  static const ResearchSettings off = ResearchSettings();

  ResearchSettings copyWith({
    bool? enabled,
    ResearchGoal? goal,
    int? era,
    String? techId,
    int? goalSteps,
    ResearchPreference? preference,
    bool? preferRival,
    bool? pickGift,
    bool? mastery,
    bool? buildMore,
  }) =>
      ResearchSettings(
        enabled: enabled ?? this.enabled,
        goal: goal ?? this.goal,
        era: era ?? this.era,
        techId: techId ?? this.techId,
        // A goal chosen elsewhere forgets the length of the old way.
        goalSteps: goalSteps ?? (techId == null || techId == this.techId ? this.goalSteps : 0),
        preference: preference ?? this.preference,
        preferRival: preferRival ?? this.preferRival,
        pickGift: pickGift ?? this.pickGift,
        mastery: mastery ?? this.mastery,
        buildMore: buildMore ?? this.buildMore,
      );

  bool get isOn => enabled;

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'goal': goal.name,
        'era': era,
        if (techId != null) 'techId': techId,
        if (goalSteps > 0) 'goalSteps': goalSteps,
        'preference': preference.name,
        'preferRival': preferRival,
        'pickGift': pickGift,
        'mastery': mastery,
        'buildMore': buildMore,
      };

  factory ResearchSettings.fromJson(Object? json) {
    if (json is! Map) return off;
    T pick<T extends Enum>(List<T> values, Object? name, T fallback) {
      for (final v in values) {
        if (v.name == name) return v;
      }
      return fallback;
    }

    final era = json['era'];
    return ResearchSettings(
      enabled: json['enabled'] == true,
      goal: pick(ResearchGoal.values, json['goal'], ResearchGoal.recommended),
      era: era is int && era >= 2 && era <= TechTree.standard.maxEra ? era : 2,
      techId: json['techId'] is String ? json['techId'] as String : null,
      goalSteps: json['goalSteps'] is int ? json['goalSteps'] as int : 0,
      preference: pick(ResearchPreference.values, json['preference'], ResearchPreference.balanced),
      preferRival: json['preferRival'] != false,
      pickGift: json['pickGift'] == true,
      mastery: json['mastery'] == true,
      buildMore: json['buildMore'] == true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ResearchSettings &&
      other.enabled == enabled &&
      other.goal == goal &&
      other.era == era &&
      other.techId == techId &&
      other.goalSteps == goalSteps &&
      other.preference == preference &&
      other.preferRival == preferRival &&
      other.pickGift == pickGift &&
      other.mastery == mastery &&
      other.buildMore == buildMore;

  @override
  int get hashCode => Object.hash(enabled, goal, era, techId, goalSteps, preference, preferRival, pickGift, mastery, buildMore);
}
