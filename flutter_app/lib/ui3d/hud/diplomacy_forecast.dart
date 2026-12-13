import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

/// What an AI player would answer to an offer, as the diplomacy window shows
/// it before the offer is made: "Pact: likely yes · they want calm borders".
class OfferForecast {
  /// True or false when the answer can be told; null when it cannot (an AI
  /// that plays with a network or whose plan is not known here).
  final bool? yes;
  final String why;

  /// The numbers behind the answer (null when it cannot be told).
  final DiplomacyAnswer? answer;

  const OfferForecast(this.yes, this.why, [this.answer]);

  /// The forecast for [me] offering [kind] to [other], or null when [other]
  /// is a person (people answer for themselves).
  static OfferForecast? of(WidgetRef ref, GameState state, String me, String other, ProposalKind kind) {
    if (state.playerManager.isHumanPlayer(other)) return null;
    final notifier = ref.read(gameStateProvider.notifier);
    final profile = notifier.aiProfileOf(other);
    // The AI's own memory holds the dials of its current plan; an AI wrapped
    // for its moods (or a network) is not listed, so its plan is not known.
    final memory = notifier.ruleAgents[other]?.memory;
    if (profile.neural || (profile.doctrines && memory == null)) {
      return const OfferForecast(null, 'their plan is not known');
    }
    final p = DiplomacyModule.prognosis(state, other, me, kind, profile: profile, memory: memory);
    return OfferForecast(p.yes, p.why, p);
  }

  /// What could change a no into a yes with what the rules allow today:
  /// waiting. The same calculation as the answer, tried again a few rounds on.
  /// Empty when the answer is a yes already, or waiting does not help (a
  /// veto that does not pass with time).
  static List<ForecastHelp> help(WidgetRef ref, GameState state, String me, String other, ProposalKind kind) {
    final now = of(ref, state, me, other, kind);
    final answer = now?.answer;
    if (answer == null || answer.yes) return const [];
    final notifier = ref.read(gameStateProvider.notifier);
    final profile = notifier.aiProfileOf(other);
    final memory = notifier.ruleAgents[other]?.memory;
    for (final wait in const [1, 2, 3, 4, 6, 8, 12, 16, 24, 32]) {
      final later = DiplomacyModule.prognosis(state.copyWith(turn: state.turn + wait), other, me, kind,
          profile: profile, memory: memory);
      if (later.yes) {
        return [
          ForecastHelp('Wait $wait ${wait == 1 ? 'round' : 'rounds'}', later.sum - answer.sum, true,
              'the same calculation, $wait ${wait == 1 ? 'round' : 'rounds'} on'),
        ];
      }
    }
    return const [];
  }

  /// "likely yes", "likely no" or "unsure": the answer comes at the end of the
  /// round and the game can change before that (and some AIs answer on a whim).
  String get word => switch (yes) { true => 'likely yes', false => 'likely no', null => 'unsure' };
}

/// One thing that would change an answer ("Wait 3 rounds"): how much the sum
/// moves and whether that makes it a yes.
class ForecastHelp {
  final String label;
  final double delta;
  final bool makesYes;
  final String hint;

  const ForecastHelp(this.label, this.delta, this.makesYes, this.hint);
}
