import 'ai_handicap.dart';

/// The levels the player can pick. Every level is the same rule AI with other
/// dials, or that AI steered by a network. The dials belong to the computer
/// players (`AiLevels`); what a menu, a save and a start need is here.
enum AiDifficulty {
  veryEasy('Very easy', 'Slow to act, small ambitions and loose groups; no research. Plays one style all game.',
      available: true, allowsPlaystyle: true),

  easy('Easy', 'Researches and attacks in small waves, but takes its time and fights plainly. Plays one style all game.',
      available: true, allowsPlaystyle: true),

  medium('Medium', 'Gathers its army before it strikes, builds towers and a strong army, with a head start (a second settler, double start resources). Plays one style all game.',
      available: true, allowsPlaystyle: true, handicap: AiHandicap.headStart),

  /// Shown as "Hard" (the name is kept for saves).
  hardRules('Hard', 'Acts at once, plays to win, coordinates every front, fights with full tactics and adapts its style to the game. No head start.',
      available: true, allowsPlaystyle: true),

  /// Shown as "Very hard" (the name is kept for saves).
  mediumEnhanced('Very hard', 'Hard with a head start: a second settler, double start resources and one tile more sight.',
      available: true, allowsPlaystyle: true, handicap: AiHandicap.headStartWithSight),

  /// Shown as "Adaptive AI". A neural network makes its big decisions (doctrine, target, research,
  /// unit mix, diplomacy); the rule AI carries them out. Offered once a
  /// trained network is built in.
  hard('Adaptive AI', 'A trained network adapts its playstyle as the game goes, on top of the Hard logic. Plays differently from Hard; no bonus start.',
      available: true, allowsPlaystyle: false),

  /// The next development version of Hard, compared with it in tournaments.
  /// Not offered to the player.
  mediumNext('Medium (next)', 'The next version of Medium (enhanced), in development.', available: false, allowsPlaystyle: false),
  veryHard('Master', 'Coming later.', available: false, allowsPlaystyle: false);

  final String label;
  final String description;

  /// Whether the level can be played yet.
  final bool available;

  /// Whether a player can fix this level's play style (a doctrine): every
  /// level of the rule AI; the Adaptive AI adapts by itself.
  final bool allowsPlaystyle;

  /// What a computer player of this level gets on top of the rules at the start.
  final AiHandicap handicap;

  const AiDifficulty(this.label, this.description,
      {required this.available, required this.allowsPlaystyle, this.handicap = AiHandicap.none});

  static AiDifficulty? byName(String name) {
    for (final d in values) {
      if (d.name == name) return d;
    }
    return null;
  }
}
