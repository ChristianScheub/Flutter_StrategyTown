import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

/// What an AI player would answer to an offer, as the diplomacy window shows
/// it before the offer is made: "Pact: likely yes · they want calm borders".
class OfferForecast {
  /// True or false when the answer can be told; null when it cannot (an AI
  /// that plays with a network or whose plan is not known here).
  final bool? yes;
  final String why;

  const OfferForecast(this.yes, this.why);

  /// The forecast for [me] offering [kind] to [other], or null when [other]
  /// is a person (people answer for themselves).
  static OfferForecast? of(WidgetRef ref, GameState state, String me, String other, ProposalKind kind) {
    // The window is rebuilt many times for one game state (hover, scroll,
    // animation) and a forecast plays the AI's reasoning: it is worked out
    // once per state. What an AI remembers changes only when a round is
    // played, which gives a new state.
    if (!identical(state, _cachedFor)) {
      _cachedFor = state;
      _cache.clear();
    }
    final key = '$me|$other|${kind.name}';
    if (_cache.containsKey(key)) return _cache[key];
    return _cache[key] = _compute(ref, state, me, other, kind);
  }

  static GameState? _cachedFor;
  static final Map<String, OfferForecast?> _cache = {};

  static OfferForecast? _compute(WidgetRef ref, GameState state, String me, String other, ProposalKind kind) {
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
    return OfferForecast(p.yes, p.why);
  }

  /// "likely yes", "likely no" or "unsure": the answer comes at the end of the
  /// round and the game can change before that (and some AIs answer on a whim).
  String get word => switch (yes) { true => 'likely yes', false => 'likely no', null => 'unsure' };
}
