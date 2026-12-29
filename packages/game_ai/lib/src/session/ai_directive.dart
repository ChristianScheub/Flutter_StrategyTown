/// What a computer player is told for one turn. Today there are two: the free turn and the turn of the combat
/// autopilot; orders for missions come with stage 5 of the concept of the central AI (6.2.2).
final class AiDirective {
  /// The free game: play as always. One constant, so a free side costs nothing per turn.
  static const free = AiDirective(economy: true, expansion: true, diplomacy: true);

  const AiDirective({
    required this.economy,
    required this.expansion,
    required this.diplomacy,
    this.headStart = true,
    this.fightingOnly = false,
    this.defendOnly = false,
    this.reserved = const {},
  });

  /// The combat autopilot: the troops fight and nothing else happens. The units in [reserved] are steered by the player;
  /// with [defendOnly] nothing is started away from home.
  const AiDirective.combat({required Set<String> reserved, required bool defendOnly})
      : this(
          economy: false,
          expansion: false,
          diplomacy: false,
          headStart: false,
          fightingOnly: true,
          defendOnly: defendOnly,
          reserved: reserved,
        );

  /// May it build, train, research, trade and spend this turn?
  final bool economy;

  /// May it look for new land and found cities?
  final bool expansion;

  /// May it offer and accept treaties?
  final bool diplomacy;

  /// Whether the head start of its level counts.
  final bool headStart;

  /// Whether the modules that can do more than fight hold back to fighting.
  final bool fightingOnly;

  /// Whether it starts nothing away from home.
  final bool defendOnly;

  /// Units somebody else steers.
  final Set<String> reserved;
}
