import '../models/buildings/building.dart';
import '../models/game/diplomacy.dart';
import '../models/game/game_state.dart';
import '../models/game/type_counts.dart';
import 'action_result.dart';

/// The coalition against a player who pulls ahead of everybody (a match option, `GameState.coalitions`).
///
/// A player pledges to stand against the leader ([join]). The pledge is public: it is the warning the leader gets. What
/// follows from it (alliances between those who pledged, and war on the leader after [noticeRounds]) is each player's own
/// doing through the usual commands; the computer players of the levels with `AiProfile.coalitions` do it
/// (`DiplomacyModule`). A pledge ends by itself when the leader is no longer ahead ([endOfRound]).
abstract final class CoalitionRules {
  /// How many times the cities of another a runaway holds, and how many more at least.
  static const double leadRatio = 1.3;
  static const int leadCities = 3;

  /// How far it must be ahead of every other player on top of that before anybody can pledge against it: two players
  /// who are both far ahead are a race, not a runaway. The share keeps a couple of cities from being enough where
  /// everybody holds many (a scenario starts with six to nine).
  static const int runnerUpLead = 2;
  static const double runnerUpRatio = 1.25;

  /// A pledge holds while the leader keeps this much of its lead over the one who gave it. Less than it takes to give it,
  /// so that a city that changes hands does not end and renew it every few rounds.
  static const double holdRatio = 1.15;
  static const int holdCities = 2;

  /// No pledge before this round (the first cities decide nothing yet).
  static const int fromRound = 40;

  /// Rounds between a pledge and the war it may bring.
  static const int noticeRounds = 5;

  static int cities(GameState state, String id) => TypeCounts.buildings(state.buildings, id, BuildingType.cityCenter);

  /// Whether [leader] runs away from [other]: it holds the most cities of all and clearly more than [other].
  static bool runsAway(GameState state, String leader, String other) {
    final theirs = cities(state, leader), mine = cities(state, other);
    if (theirs < leadRatio * mine || theirs < mine + leadCities) return false;
    return state.activePlayerIds.every((id) => id == leader || cities(state, id) <= theirs);
  }

  /// Why [player] may not pledge against [target] now, or null. It takes three players (with two there is nobody to stand
  /// with), one pledge at a time, no pledge against an ally, and a [target] that runs away from [player] and is well ahead
  /// of everybody else.
  static ActionError? joinError(GameState state, String player, String target) {
    if (!state.coalitions || player == target || state.turn < fromRound) return ActionError.diplomacyInvalid;
    final active = state.activePlayerIds;
    if (active.length < 3 || !active.contains(player) || !active.contains(target)) return ActionError.diplomacyInvalid;
    if (state.diplomacy.status(player, target) == DiplomaticStatus.alliance) return ActionError.diplomacyInvalid;
    if (state.diplomacy.pledgeOf(player) != null) return ActionError.alreadyProposed;
    if (!runsAway(state, target, player)) return ActionError.diplomacyInvalid;
    final theirs = cities(state, target);
    for (final id in active) {
      if (id == target) continue;
      final other = cities(state, id);
      if (theirs < other + runnerUpLead || theirs < runnerUpRatio * other) return ActionError.diplomacyInvalid;
    }
    return null;
  }

  /// [player] pledges to stand against [target].
  static ActionResult join(GameState state, String player, String target) {
    final refused = joinError(state, player, target);
    if (refused != null) return ActionResult.fail(state, refused);
    final d = state.diplomacy;
    return ActionResult.ok(
        state.copyWith(diplomacy: d.copyWith(pledges: [...d.pledges, CoalitionPledge(player, target, state.turn)])));
  }

  /// Whether [pledge] still stands: the option is on, both are still in the game and not allied, and the target still
  /// holds the most cities and enough more than the one who pledged.
  static bool holds(GameState state, CoalitionPledge pledge) {
    final CoalitionPledge(:member, :target) = pledge;
    if (!state.coalitions || state.isEliminated(member) || state.isEliminated(target)) return false;
    if (state.diplomacy.status(member, target) == DiplomaticStatus.alliance) return false;
    final theirs = cities(state, target), mine = cities(state, member);
    if (theirs < holdRatio * mine || theirs < mine + holdCities) return false;
    return state.activePlayerIds.every((id) => id == target || cities(state, id) < theirs);
  }

  /// At the end of a round: the pledges that no longer stand go.
  static GameState endOfRound(GameState state) {
    final d = state.diplomacy;
    if (d.pledges.isEmpty) return state;
    final kept = [
      for (final p in d.pledges)
        if (holds(state, p)) p,
    ];
    if (kept.length == d.pledges.length) return state;
    return state.copyWith(diplomacy: d.copyWith(pledges: kept));
  }
}
