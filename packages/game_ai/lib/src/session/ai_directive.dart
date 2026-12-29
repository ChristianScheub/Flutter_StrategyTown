import 'package:game_core/ai_support.dart';

/// What a computer player is told for one turn: the free turn, the turn of the combat autopilot, or that of a side its
/// mission directs (`DirectiveReader`). Worked out from the game each turn, never saved.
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
    this.fieldArmy = false,
    this.orders = const {},
    this.otherwise = const Free(),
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

  /// Whether the side may have no city, so that it judges from where its army stands.
  final bool fieldArmy;

  /// What each unit under an order does this turn (unit id to behaviour); a unit that is not listed is free.
  final Map<String, Behaviour> orders;

  /// What a unit without an order of the mission does: `Free` as a rule. Whoever is not free by it is in [orders].
  final Behaviour otherwise;
}
