import '../models/game/deal.dart';
import '../models/game/game_state.dart';
import '../models/game/text_ref.dart';
import '../models/research/technology.dart';
import 'action_result.dart';
import 'era_rules.dart';
import 'research_rules.dart';

/// Why a technology may not change hands in a deal: the rule broken and the
/// words for the player (the computer players give it as their reason).
class TechTradeProblem {
  final TechTradeRule rule;
  final String reason;

  /// [reason] as a key and values, for other languages.
  final TextRef? reasonRef;
  const TechTradeProblem(this.rule, this.reason, [this.reasonRef]);

  @override
  String toString() => reason;
}

enum TechTradeRule {
  notTradable,
  /// More than one technology in a deal.
  oneOnly,

  /// No such technology, or one that cannot be researched yet.
  unknown,

  /// The one who gives it does not have it.
  notKnownToGiver,

  /// The one who gets it has it (or is researching it).
  alreadyKnown,

  /// The one who gets it has no library to keep it in.
  noLibrary,

  /// The technology is of a later era than the one who gets it stands in.
  eraTooHigh,

  /// The window between two technologies is not over.
  window,

  /// The technology was bought a short while ago and cannot be sold on.
  resale,
}

/// Technology as a term of a deal. A technology changes
/// hands at once when the offer is accepted; the one who gets it may use it as
/// if it had been researched. The rules, in one place with their numbers in
/// [EraRules]:
///  * only a technology the giver has and the receiver lacks (nor works on),
///    of the receiver's era or an earlier one , and the receiver needs a library to keep it;
///  * between two computer players at most one technology in
///    [EraRules.aiWindow] rounds for each of them (given or taken); where a
///    person is one of the two, one in [EraRules.humanWindow] rounds for the
///    pair;
///  * a technology that came by a trade cannot be given on for
///    [EraRules.resaleBan] rounds;
///  * one technology per deal.
/// The price is for the two to agree on in the other terms of the deal; what a
/// technology is worth in "value points" is [EraRules.valueOf].
class TechTradeRules {
  TechTradeRules._();

  /// Whether [id] is a computer player.
  static bool isComputer(GameState state, String id) => state.playerManager.getPlayer(id)?.isAI ?? false;

  /// The technology of [terms] and who gives it: (giver, receiver, id), read
  /// with [from] the proposer and [to] the other player. Null without one.
  static (String, String, String)? transferOf(String from, String to, DealTerms terms) {
    if (terms.techGive != null) return (from, to, terms.techGive!);
    if (terms.techGet != null) return (to, from, terms.techGet!);
    return null;
  }

  /// Why [terms] may not carry its technology between [from] (who proposes)
  /// and [to], or null if it may (or there is none).
  static TechTradeProblem? problem(GameState state, String from, String to, DealTerms terms,
      {TechTree tree = TechTree.standard}) {
    if (!terms.hasTech) return null;
    if (terms.techGive != null && terms.techGet != null) {
      return const TechTradeProblem(
          TechTradeRule.oneOnly, 'a deal carries one technology only', TextRef('tradeReason:oneOnly'));
    }
    final (giver, receiver, id) = transferOf(from, to, terms)!;
    final tech = tree.byId(id);
    if (tech == null || !tech.implemented) {
      return const TechTradeProblem(
          TechTradeRule.unknown, 'there is no such technology', TextRef('tradeReason:unknown'));
    }
    if (!tech.tradable) {
      return const TechTradeProblem(
          TechTradeRule.notTradable, 'AGI cannot be traded', TextRef('tradeReason:notTradable'));
    }
    final have = state.researchOf(giver);
    final got = state.researchOf(receiver);
    if (!have.completed.contains(id)) {
      return TechTradeProblem(TechTradeRule.notKnownToGiver, 'the giver does not know ${tech.name}',
          TextRef('tradeReason:notKnownToGiver', {'techId': id}));
    }
    if (got.completed.contains(id)) {
      return TechTradeProblem(TechTradeRule.alreadyKnown, '${tech.name} is already known',
          TextRef('tradeReason:alreadyKnown', {'techId': id}));
    }
    if (got.active.values.any((a) => a.techId == id)) {
      return TechTradeProblem(TechTradeRule.alreadyKnown, '${tech.name} is already known (under research)',
          TextRef('tradeReason:underResearch', {'techId': id}));
    }
    if (!ResearchRules.hasLibrary(state, receiver)) {
      return const TechTradeProblem(
          TechTradeRule.noLibrary, 'no library to keep the technology in', TextRef('tradeReason:noLibrary'));
    }
    final era = EraRules.eraOf(state, receiver, tree: tree);
    if (tech.era > era) {
      return TechTradeProblem(
          TechTradeRule.eraTooHigh,
          'era too high: ${tech.name} belongs to era ${EraRules.romanOf(tech.era)}, '
          'the receiver stands in era ${EraRules.romanOf(era)}',
          TextRef('tradeReason:eraTooHigh',
              {'techId': id, 'techEra': EraRules.romanOf(tech.era), 'receiverEra': EraRules.romanOf(era)}));
    }
    final wait = windowLeft(state, giver, receiver);
    if (wait > 0) {
      return TechTradeProblem(TechTradeRule.window, 'time window not over yet ($wait more ${wait == 1 ? 'round' : 'rounds'})',
          TextRef('tradeReason:window', const {}, wait));
    }
    final resale = resaleLeft(state, giver, id);
    if (resale > 0) {
      return TechTradeProblem(
          TechTradeRule.resale,
          '${tech.name} was bought lately and cannot be sold on for $resale more ${resale == 1 ? 'round' : 'rounds'}',
          TextRef('tradeReason:resale', {'techId': id}, resale));
    }
    return null;
  }

  /// The same as [problem] as the error of an action: null, or
  /// [ActionError.techTradeInvalid].
  static ActionError? check(GameState state, String from, String to, DealTerms terms,
      {TechTree tree = TechTree.standard}) =>
      problem(state, from, to, terms, tree: tree) == null ? null : ActionError.techTradeInvalid;

  /// Rounds left before [giver] and [receiver] may trade a technology again
  /// (0: they may now).
  static int windowLeft(GameState state, String giver, String receiver) {
    final both = isComputer(state, giver) && isComputer(state, receiver);
    var left = 0;
    for (final t in state.diplomacy.techTransfers) {
      final window = both ? EraRules.aiWindow : EraRules.humanWindow;
      final concerns = both
          // Each of the two computer players has its own count, with any
          // computer player (not with a person).
          ? (t.from == giver || t.to == giver || t.from == receiver || t.to == receiver) &&
              isComputer(state, t.from) &&
              isComputer(state, t.to)
          : ((t.from == giver && t.to == receiver) || (t.from == receiver && t.to == giver));
      if (!concerns) continue;
      final rest = window - (state.turn - t.round);
      if (rest > left) left = rest;
    }
    return left;
  }

  /// Rounds left in which [giver] may not give [techId] on because it got it
  /// by a trade (0: it may).
  static int resaleLeft(GameState state, String giver, String techId) {
    var left = 0;
    for (final t in state.diplomacy.techTransfers) {
      if (t.to != giver || t.techId != techId) continue;
      final rest = EraRules.resaleBan - (state.turn - t.round);
      if (rest > left) left = rest;
    }
    return left;
  }

  /// [state] after the technology of [terms] (given by [from] to [to], or the
  /// other way) has changed hands: the receiver knows it, and the transfer is
  /// noted. Old records are dropped. The terms are expected to be valid.
  static GameState apply(GameState state, String from, String to, DealTerms terms,
      {TechTree tree = TechTree.standard}) {
    final transfer = transferOf(from, to, terms);
    if (transfer == null) return state;
    final (giver, receiver, id) = transfer;
    final granted = ResearchRules.grant(state, receiver, id, tree: tree);
    final d = granted.diplomacy;
    final kept = [
      for (final t in d.techTransfers)
        if (EraRules.recent(t, state.turn, EraRules.recordRounds)) t,
      TechTransfer(state.turn, giver, receiver, id),
    ];
    return granted.copyWith(diplomacy: d.copyWith(techTransfers: kept));
  }
}
