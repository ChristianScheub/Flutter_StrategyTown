import '../neural/neural_agent.dart';
import 'ai_profile.dart';

/// The levels the player can pick. A level is a profile of the rule AI (the
/// same modules, other settings) or, later, a different kind of player.
enum AiDifficulty {
  /// The first rule AI: no research. Everything else it plays by the same rules.
  veryEasy('Very easy', 'Plays with what everyone starts with: no research.', true),

  /// The same AI, but it researches: library, universities, technologies, and
  /// it trains the better units and builds the bonus buildings they unlock.
  easy('Easy', 'Builds a library and universities, researches and uses what it learns.', true),

  /// Easy with a head start: a second settler, twice the start resources and
  /// one tile more sight. (More changes to its play may follow.)
  medium('Medium', 'Like Easy, with a head start (two settlers, double start resources, one tile more sight), smarter diplomacy, and it plays a doctrine: rusher, turtle, boomer, sky and sea or raider.', true),

  /// The improved strategy and tactics of [mediumEnhanced] without the head
  /// start and without a network: the step between [medium] and
  /// [mediumEnhanced]. Shown as "Hard".
  hardRules('Hard', 'The improved strategy and tactics (it fights only where it is stronger, fortifies, settles all the land it can), but without the head start of the levels above.', true),

  /// Shown as "Very hard". Medium with the improved strategy and tactics: the same head start, but
  /// it reckons who strikes first, guards its library, puts its surplus into
  /// towers and walls, keeps a peace for a while, strikes back at an army that
  /// hovers at its cities, defends where the strongest attack is and seeks an
  /// ally among three or more players. [medium] itself stays as
  /// it was (training and the simulation opponents are built on it).
  mediumEnhanced('Very hard', 'Medium (enhanced): the improved strategy and tactics together with the head start. Medium with better strategy and tactics: it fights only where it is stronger, guards its library, fortifies with its surplus, keeps its peace treaties, strikes back and defends where the main attack comes, takes enemy towers, besieges with towers of its own, guards threatened cities, settles all the land it can and does not give up a war it is winning.', true),

  /// Shown as "Adaptive AI". A neural network makes its big decisions (doctrine, target, research,
  /// unit mix, diplomacy); the rule AI carries them out. Offered once a
  /// trained network is built in.
  hard('Adaptive AI', 'A trained network adapts its playstyle as the game goes, on top of the Hard logic. Plays differently from Hard; no bonus start.', true),

  /// The next development version of [mediumEnhanced], compared with it in
  /// tournaments. Not offered to the player.
  mediumNext('Medium (next)', 'The next version of Medium (enhanced), in development.', false),
  veryHard('Master', 'Coming later.', false);

  final String label;
  final String description;

  final bool _available;

  /// Whether a player can fix this level's play style (a doctrine). The levels that
  /// play doctrines do; Very easy and Easy have none, and the Adaptive AI adapts by itself.
  bool get allowsPlaystyle =>
      this == AiDifficulty.medium || this == AiDifficulty.hardRules || this == AiDifficulty.mediumEnhanced;

  /// Whether the level can be played yet (Hard needs its trained network).
  bool get available => _available && (this != AiDifficulty.hard || hardIsTrained);

  const AiDifficulty(this.label, this.description, this._available);

  /// The settings of the rule AI for this level (only meaningful when [available]).
  AiProfile get profile => switch (this) {
        AiDifficulty.veryEasy => AiProfile.balanced,
        AiDifficulty.easy => AiProfile.balanced.copyWith(researches: true, diplomacy: DiplomacyLevel.full),
        // The improved Medium logic (as in Medium (enhanced)) without the head start; the
        // network moves the dials on top of the doctrine.
        AiDifficulty.hard => AiProfile.balanced.copyWith(
            researches: true, diplomacy: DiplomacyLevel.smart, doctrines: true, advanced: true, neural: true),
        AiDifficulty.medium => AiProfile.balanced
            .copyWith(researches: true, handicap: mediumHandicap, diplomacy: DiplomacyLevel.smart, doctrines: true),
        AiDifficulty.mediumEnhanced => AiDifficulty.medium.profile.copyWith(advanced: true),
        // The improved logic without the head start and without the network.
        AiDifficulty.hardRules => AiProfile.balanced
            .copyWith(researches: true, diplomacy: DiplomacyLevel.smart, doctrines: true, advanced: true),
        AiDifficulty.mediumNext => AiDifficulty.mediumEnhanced.profile.copyWith(next: true),
        _ => AiProfile.balanced.copyWith(researches: true),
      };

  /// What Medium gets on top of Easy.
  static const mediumHandicap = AiHandicap(resourceFactor: 2, visionBonus: 1, extraSettlers: 1);

  static AiDifficulty? byName(String name) {
    for (final d in values) {
      if (d.name == name) return d;
    }
    return null;
  }

  /// The level whose profile matches [profile] (used to show the current one).
  static AiDifficulty of(AiProfile profile) => profile.neural
      ? AiDifficulty.hard
      : profile.next
      ? AiDifficulty.mediumNext
      : profile.advanced
      ? (profile.handicap.isNone ? AiDifficulty.hardRules : AiDifficulty.mediumEnhanced)
      : !profile.handicap.isNone
      ? AiDifficulty.medium
      : (profile.researches ? AiDifficulty.easy : AiDifficulty.veryEasy);
}
