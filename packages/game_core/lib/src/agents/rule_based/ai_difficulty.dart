import '../neural/neural_agent.dart';
import 'ai_levels.dart';
import 'ai_profile.dart';

/// The levels the player can pick. Every level is the same rule AI with other
/// dials (see [AiLevels], where all their values are), or that AI steered by a
/// network.
enum AiDifficulty {
  veryEasy('Very easy', 'Slow to act, small ambitions and loose groups; no research. Plays one style all game.', true),

  easy('Easy', 'Researches and attacks in small waves, but takes its time and fights plainly. Plays one style all game.', true),

  medium('Medium', 'Gathers its army before it strikes, builds towers and a strong army, with a head start (a second settler, double start resources). Plays one style all game.', true),

  /// Shown as "Hard" (the name is kept for saves).
  hardRules('Hard', 'Acts at once, plays to win, coordinates every front, fights with full tactics and adapts its style to the game. No head start.', true),

  /// Shown as "Very hard" (the name is kept for saves).
  mediumEnhanced('Very hard', 'Hard with a head start: a second settler, double start resources and one tile more sight.', true),

  /// Shown as "Adaptive AI". A neural network makes its big decisions (doctrine, target, research,
  /// unit mix, diplomacy); the rule AI carries them out. Offered once a
  /// trained network is built in.
  hard('Adaptive AI', 'A trained network adapts its playstyle as the game goes, on top of the Hard logic. Plays differently from Hard; no bonus start.', true),

  /// The next development version of Hard, compared with it in tournaments.
  /// Not offered to the player.
  mediumNext('Medium (next)', 'The next version of Medium (enhanced), in development.', false),
  veryHard('Master', 'Coming later.', false);

  final String label;
  final String description;

  final bool _available;

  /// Whether a player can fix this level's play style (a doctrine): every
  /// level of the rule AI; the Adaptive AI adapts by itself.
  bool get allowsPlaystyle => available && profile.doctrines && !profile.neural;

  /// Whether the level can be played yet (Hard needs its trained network).
  bool get available => _available && (this != AiDifficulty.hard || hardIsTrained);

  const AiDifficulty(this.label, this.description, this._available);

  /// The settings of the rule AI for this level (only meaningful when [available]).
  AiProfile get profile => switch (this) {
        AiDifficulty.veryEasy => AiLevels.veryEasy,
        AiDifficulty.easy => AiLevels.easy,
        AiDifficulty.medium => AiLevels.medium,
        AiDifficulty.hardRules => AiLevels.hard,
        AiDifficulty.mediumEnhanced => AiLevels.veryHard,
        AiDifficulty.hard => AiLevels.adaptive,
        AiDifficulty.mediumNext => AiLevels.hardNext,
        AiDifficulty.veryHard => AiLevels.hard,
      };

  static AiDifficulty? byName(String name) {
    for (final d in values) {
      if (d.name == name) return d;
    }
    return null;
  }

  /// The level whose dials match [profile] (used to show the current one);
  /// Easy for a profile that is no level.
  static AiDifficulty of(AiProfile profile) {
    for (final d in values) {
      if (d != AiDifficulty.veryHard && d.profile.sameDials(profile)) return d;
    }
    return AiDifficulty.easy;
  }
}
