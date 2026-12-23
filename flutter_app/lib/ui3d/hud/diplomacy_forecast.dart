import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import '../../l10n/engine_sentences.dart';

/// What an AI player would answer to an offer, as the diplomacy window shows
/// it before the offer is made: "Pact: likely yes · they want calm borders".
class OfferForecast {
  /// True or false when the answer can be told; null when it cannot (an AI
  /// that plays with a network or whose plan is not known here).
  final bool? yes;

  /// The reason in one sentence, in the language of the app.
  String get why => answer == null ? _why : sentence(answer!.whyRef, _why);

  /// The engine's English when there is an [answer], else the app's own text.
  final String _why;

  /// The numbers behind the answer (null when it cannot be told).
  final DiplomacyAnswer? answer;

  const OfferForecast(this.yes, String why, [this.answer]) : _why = why;

  /// The forecast for [me] offering [kind] to [other], or null when [other]
  /// is a person (people answer for themselves).
  static OfferForecast? of(WidgetRef ref, GameState state, String me, String other, ProposalKind kind,
      {DealTerms? terms}) {
    // Terms are the player's draft and change as it is edited: not cached.
    if (terms != null) return _compute(ref, state, me, other, kind, terms);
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
    return _cache[key] = _compute(ref, state, me, other, kind, null);
  }

  static GameState? _cachedFor;
  static final Map<String, OfferForecast?> _cache = {};

  static OfferForecast? _compute(WidgetRef ref, GameState state, String me, String other, ProposalKind kind,
      DealTerms? terms) {
    if (state.playerManager.isHumanPlayer(other)) return null;
    final notifier = ref.read(gameStateProvider.notifier);
    final profile = notifier.aiProfileOf(other);
    // The AI's own memory holds the dials of its current plan; an AI wrapped
    // for its moods (or a network) is not listed, so its plan is not known.
    final memory = notifier.ruleAgents[other]?.memory;
    if (profile.neural) return OfferForecast(null, tr('diplomacyForecastText:planNotKnown'));
    if (profile.doctrines && memory == null) {
      // The plan comes from what the computer player remembers: it has none before its first round.
      return OfferForecast(null, tr('diplomacyForecastText:planNotKnownYet'));
    }
    final p = DiplomacyModule.prognosis(state, other, me, kind, profile: profile, memory: memory, terms: terms);
    return OfferForecast(p.yes, p.why, p);
  }

  /// What could change a no into a yes with what the rules allow today:
  /// waiting. The same calculation as the answer, tried again a few rounds on.
  /// Empty when the answer is a yes already, or waiting does not help (a
  /// veto that does not pass with time).
  static List<ForecastHelp> help(WidgetRef ref, GameState state, String me, String other, ProposalKind kind,
      {DealTerms? terms}) {
    final now = of(ref, state, me, other, kind, terms: terms);
    final answer = now?.answer;
    if (answer == null || answer.yes) return const [];
    final notifier = ref.read(gameStateProvider.notifier);
    final profile = notifier.aiProfileOf(other);
    final memory = notifier.ruleAgents[other]?.memory;
    final out = <ForecastHelp>[];
    for (final wait in const [1, 2, 3, 4, 6, 8, 12, 16, 24, 32]) {
      final later = DiplomacyModule.prognosis(state.copyWith(turn: state.turn + wait), other, me, kind,
          profile: profile, memory: memory, terms: terms);
      if (later.yes) {
        out.add(ForecastHelp(tr('diplomacyForecastText:waitRounds', count: wait, args: {'count': wait}), later.sum - answer.sum, true,
            tr('diplomacyForecastText:sameCalculation', count: wait, args: {'count': wait})));
        break;
      }
    }
    // A payment: the calculation says how much tips it, capped to what you hold.
    final units = answer.paymentUnits;
    if (units != null) {
      final stock = state.getPlayerResources(me);
      var type = ResourceType.values.first;
      for (final t in ResourceType.values) {
        if (stock.getAmount(t) > stock.getAmount(type)) type = t;
      }
      final affordable = units <= DealRules.paymentCap(state, me, type) && stock.getAmount(type) >= units;
      out.add(ForecastHelp(
          tr('diplomacyForecastText:addPayment', args: {'units': units, 'resource': type.wordIn(null)}),
          affordable ? units * DealWeights.unitPoints : 0,
          affordable,
          affordable
              ? tr('diplomacyForecastText:worthPoints', args: {'points': DealWeights.unitPoints})
              : tr('diplomacyForecastText:moreThanGive')));
    }
    return out;
  }

  /// What a computer player says in answer, in its own voice (display only).
  static String? voice(WidgetRef ref, GameState state, String ai, SayOccasion occasion) {
    if (state.playerManager.isHumanPlayer(ai)) return null;
    final doctrine = ref.read(gameStateProvider.notifier).ruleAgents[ai]?.memory.doctrine;
    return sentence(DiplomacyTexts.sayRef(doctrine, occasion, state.turn, ai),
        DiplomacyTexts.say(doctrine, occasion, state.turn, ai));
  }

  /// "likely yes", "likely no" or "unsure": the answer comes at the end of the
  /// round and the game can change before that (and some AIs answer on a whim).
  String get word => switch (yes) {
        true => tr('diplomacyForecastText:likelyYes'),
        false => tr('diplomacyForecastText:likelyNo'),
        null => tr('diplomacyForecastText:unsure'),
      };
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
