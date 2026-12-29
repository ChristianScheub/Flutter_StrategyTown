import 'package:game_core/game_core.dart';

import 'army_tactics.dart';
import 'bot.dart';
import 'solutions.dart';

/// One way of playing a mission: how long the army waits at the start, how near the enemy must come before it turns on
/// it, and the dice.
typedef Way = ({int wait, int radius, int seed});

/// Plays [m] with [policy] the given [way]; the ids of the bonus stars the win earned (null: not won).
Set<String>? starsOf(Scenario m, Policy policy, Way way) {
  GameRng.seed(way.seed);
  engageRadius = way.radius;
  try {
    final bot = Bot.of(m);
    var turns = 0;
    final verdict = bot.play((b) => turns++ < way.wait ? b.strike() : policy(b), rounds: m.objectives!.roundLimit! + 2);
    if (verdict == null || !verdict.won) return null;
    final view = ObjectiveView(bot.state, bot.state.scenario!.objectives!, verdict.round);
    return {for (final s in m.objectives!.stars) if (s.when.holds(view)) s.id};
  } finally {
    engageRadius = 7;
  }
}
