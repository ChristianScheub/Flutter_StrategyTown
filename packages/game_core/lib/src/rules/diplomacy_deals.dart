import 'capital_rules.dart';
import '../models/game/deal.dart';
import '../models/game/diplomacy.dart';
import '../models/game/game_state.dart';
import '../models/buildings/buildings_by_owner.dart';
import '../models/research/technology.dart';
import '../models/resource/resource.dart';
import '../models/resource/resources_collection.dart';
import 'tech_trade_rules.dart';
import 'research_rules.dart';
import 'upkeep_rules.dart';
import 'action_result.dart';

/// Deals between players: payments once, trade every
/// round, shared sight, a border guarantee and a right of passage for some rounds. Pure and
/// deterministic: the rounds settle them in `DiplomacyRules.endOfRound`.
///
/// Numbers of the rules (caps, so that nobody ruins an economy with one
/// offer): a payment of one resource at once may be up to [paymentCap] (the
/// larger of [maxPayment] and [paymentShare] of the giver's store of it), a
/// trade moves up to [tradeCap] of one resource per round (the larger of
/// [maxTradePerRound] and [tradeIncomeFactor] times the giver's yield of it per
/// round), and what lasts runs [minRounds] to [maxRounds] rounds. A trade is a
/// swap between two players (what one gives the other gets), so no resource
/// appears from nowhere; the price of the swap is for the two to agree on.
/// The market's flat rate ([unitValue]) only measures what a swap is worth.
class DealRules {
  DealRules._();

  /// The most of one resource a payment may carry at least (the fixed floor
  /// of the cap, see [paymentCap]).
  static const int maxPayment = 300;

  /// The most of one resource a trade may move in a round at least (the fixed
  /// floor of the cap, see [tradeCap]).
  static const int maxTradePerRound = 20;

  /// A payment may be up to this share of the giver's store of the resource.
  static const double paymentShare = 0.10;

  /// A trade may move up to this many times the giver's round yield of the resource.
  static const int tradeIncomeFactor = 2;

  /// The most of [type] that [giver] may pay at once: [maxPayment], or
  /// [paymentShare] of the store if that is more (so that a deal still means
  /// something once the stores are in the millions).
  static int paymentCap(GameState state, String giver, ResourceType type) {
    final store = state.getPlayerResources(giver).getAmount(type);
    final relative = (store * paymentShare).floor();
    return relative > maxPayment ? relative : maxPayment;
  }

  /// What [player] gets of [type] each round from its buildings (before upkeep).
  static int roundYield(GameState state, String player, ResourceType type) =>
      type == ResourceType.food ? UpkeepRules.foodIncome(state, player) : _materialsOf(state, player).getAmount(type);

  /// The yield of [player] for every resource but food (every trade cap asks for it). It depends on the player's own
  /// buildings (the cities whose countryside they stand in are among them) and on its yield multipliers, so it is kept
  /// per group of those buildings (see [BuildingsByOwner]). Food depends on the weather as well and is not read from it.
  static ResourcesCollection _materialsOf(GameState state, String player) {
    // All three are asked every time, in the order of the collection itself.
    ResearchRules.yieldMultiplier(state, player, YieldKind.food);
    final wood = ResearchRules.yieldMultiplier(state, player, YieldKind.wood);
    final minerals = ResearchRules.yieldMultiplier(state, player, YieldKind.minerals);
    final own = BuildingsByOwner.of(state.buildings, player);
    final known = _materials[own];
    if (known != null && known.$1 == wood && known.$2 == minerals) return known.$3;
    final yields = state.collectResourcesForPlayer(player, ResourcesCollection.empty());
    _materials[own] = (wood, minerals, yields);
    return yields;
  }

  static final Expando<(double, double, ResourcesCollection)> _materials = Expando();

  /// The most of [type] that [giver] may move per round in a trade:
  /// [maxTradePerRound], or [tradeIncomeFactor] times its yield of [type] per
  /// round if that is more.
  static int tradeCap(GameState state, String giver, ResourceType type) {
    final relative = roundYield(state, giver, type) * tradeIncomeFactor;
    return relative > maxTradePerRound ? relative : maxTradePerRound;
  }

  /// Why the amounts of [terms] go over the caps, or null: [from] gives [give]
  /// and [tradeGive], [to] gives [get] and [tradeGet].
  static ActionError? _checkCaps(GameState state, String from, String to, DealTerms terms) {
    for (final e in terms.give.entries) {
      if (e.value < 0 || e.value > paymentCap(state, from, e.key)) return ActionError.diplomacyInvalid;
    }
    for (final e in terms.get.entries) {
      if (e.value < 0 || e.value > paymentCap(state, to, e.key)) return ActionError.diplomacyInvalid;
    }
    if (terms.hasTrade) {
      if (terms.tradeGiveAmount < 1 || terms.tradeGiveAmount > tradeCap(state, from, terms.tradeGive!)) {
        return ActionError.diplomacyInvalid;
      }
      if (terms.tradeGetAmount < 1 || terms.tradeGetAmount > tradeCap(state, to, terms.tradeGet!)) {
        return ActionError.diplomacyInvalid;
      }
    }
    return null;
  }

  /// How long what lasts may last, in rounds.
  static const int minRounds = 3;
  static const int maxRounds = 30;

  /// How long a right of passage lasts: exactly this many rounds (a warning two rounds before the end, then the troops that are
  /// left are moved out).
  static const int passageRounds = 10;

  /// How many rounds before its end the end of a passage is announced.
  static const int passageWarning = 2;

  /// What one unit of any resource is worth in "units": the market trades
  /// every resource for every other at the same rate (`TradeRules.rate`), so
  /// none is dearer than the other.
  static const double unitValue = 1.0;

  /// The worth of a bundle in units.
  static double worth(Map<ResourceType, int> bundle) =>
      bundle.values.fold(0, (a, b) => a + b) * unitValue;

  /// Why [terms] may not be offered by [from] to [to] as [kind], or null if
  /// they may. Checks the numbers, the stores of both sides and the deals
  /// that run already.
  static ActionError? check(GameState state, String from, String to, ProposalKind kind, DealTerms terms) {
    if (terms.isEmpty) return ActionError.diplomacyInvalid;
    if (kind == ProposalKind.pact || kind == ProposalKind.alliance) return ActionError.diplomacyInvalid;
    if (kind == ProposalKind.peace && terms.lasts) return ActionError.diplomacyInvalid;
    if (kind != ProposalKind.deal && terms.hasTech) return ActionError.diplomacyInvalid;
    if (kind == ProposalKind.deal && state.diplomacy.status(from, to) == DiplomaticStatus.war) {
      return ActionError.diplomacyInvalid;
    }
    final over = _checkCaps(state, from, to, terms);
    if (over != null) return over;
    if (terms.hasTrade) {
      if (terms.tradeGive == terms.tradeGet) return ActionError.diplomacyInvalid;
    } else if (terms.tradeGive != null ||
        terms.tradeGet != null ||
        terms.tradeGiveAmount != 0 ||
        terms.tradeGetAmount != 0) {
      return ActionError.diplomacyInvalid; // half a trade
    }
    if (terms.hasTech) {
      final tech = TechTradeRules.check(state, from, to, terms);
      if (tech != null) return tech;
    }
    if (terms.lasts && (terms.rounds < minRounds || terms.rounds > maxRounds)) return ActionError.diplomacyInvalid;
    if (!terms.lasts && terms.rounds != 0) return ActionError.diplomacyInvalid;
    final passage = _checkPassage(state, from, to, terms);
    if (passage != null) return passage;
    final held = _capitalHold(state, from, to, terms);
    if (held != null) return held;
    if (!state.getPlayerResources(from).hasEnoughMultiple(_positive(terms.give)) ||
        !state.getPlayerResources(to).hasEnoughMultiple(_positive(terms.get))) {
      return ActionError.notEnoughResources;
    }
    for (final d in state.diplomacy.deals) {
      if (d.involves(from) && d.involves(to) && _overlaps(terms, d.terms)) return ActionError.alreadyProposed;
    }
    return null;
  }

  /// Whether [terms] would start again something that [running] (the terms of a deal between the same two players) already
  /// holds: a trade, shared sight, a guarantee or a passage; and whether a passage and a guarantee would run side by side (they
  /// exclude each other: a guarantee keeps the troops off the border, a passage lets them in).
  static bool _overlaps(DealTerms terms, DealTerms running) =>
      (terms.hasTrade && running.hasTrade) ||
      (terms.sight && running.sight) ||
      (terms.guarantee && running.guarantee) ||
      (terms.passage && running.passage) ||
      (terms.passage && running.guarantee) ||
      (terms.guarantee && running.passage);

  /// Why a right of passage in [terms] may not be offered, or null: it stands alone in its deal (no other lasting term, no
  /// technology: the rounds of a deal are shared by everything that lasts), it lasts exactly [passageRounds], and there is
  /// nothing to open between allies.
  static ActionError? _checkPassage(GameState state, String from, String to, DealTerms terms) {
    if (!terms.passage) return null;
    if (terms.hasTrade || terms.sight || terms.guarantee || terms.hasTech) return ActionError.diplomacyInvalid;
    if (terms.rounds != passageRounds) return ActionError.diplomacyInvalid;
    if (state.diplomacy.status(from, to) == DiplomaticStatus.alliance) return ActionError.diplomacyInvalid;
    return null;
  }

  static Map<ResourceType, int> _positive(Map<ResourceType, int> m) => {
        for (final e in m.entries)
          if (e.value > 0) e.key: e.value,
      };

  /// Whose capital is taken keeps its resources (see [CapitalRules]).
  static ActionError? _capitalHold(GameState state, String from, String to, DealTerms terms) {
    final gives = terms.give.values.any((v) => v > 0) || terms.hasTrade;
    final gets = terms.get.values.any((v) => v > 0) || terms.hasTrade;
    return (gives ? CapitalRules.giveError(state, from) : null) ?? (gets ? CapitalRules.giveError(state, to) : null);
  }

  /// [proposal] was accepted: the payments are made now and what lasts
  /// becomes a [Deal]. Fails when either side cannot pay any more.
  static ActionResult accept(GameState state, Proposal proposal) {
    final terms = proposal.terms;
    if (terms == null) return ActionResult.ok(state);
    final give = _positive(terms.give), get = _positive(terms.get);
    // A capital may have been taken since the offer was made.
    final held = _capitalHold(state, proposal.from, proposal.to, terms);
    if (held != null) return ActionResult.fail(state, held);
    // The caps hold at the moment of the answer too (the stores may have moved).
    if (_checkCaps(state, proposal.from, proposal.to, terms) != null) {
      return ActionResult.fail(state, ActionError.diplomacyInvalid);
    }
    if (!state.getPlayerResources(proposal.from).hasEnoughMultiple(give) ||
        !state.getPlayerResources(proposal.to).hasEnoughMultiple(get)) {
      return ActionResult.fail(state, ActionError.notEnoughResources);
    }
    // Something of the same kind may have started since the offer was made.
    for (final d in state.diplomacy.deals) {
      if (d.involves(proposal.from) && d.involves(proposal.to) && _overlaps(terms, d.terms)) {
        return ActionResult.fail(state, ActionError.alreadyProposed);
      }
    }
    // The situation may have changed since the offer: an alliance was made.
    final passage = _checkPassage(state, proposal.from, proposal.to, terms);
    if (passage != null) return ActionResult.fail(state, passage);
    // A technology must still be tradable at the moment of the answer.
    if (terms.hasTech) {
      final tech = TechTradeRules.check(state, proposal.from, proposal.to, terms);
      if (tech != null) return ActionResult.fail(state, tech);
    }
    var next = state;
    final a = proposal.from, b = proposal.to;
    var ra = next.getPlayerResources(a), rb = next.getPlayerResources(b);
    ra = ra.subtractMultiple(give).addMultiple(get);
    rb = rb.subtractMultiple(get).addMultiple(give);
    next = next.updatePlayerResources(a, ra).updatePlayerResources(b, rb);
    if (terms.hasTech) next = TechTradeRules.apply(next, a, b, terms);
    if (terms.lasts) {
      final d = next.diplomacy;
      next = next.copyWith(
          diplomacy: d.copyWith(deals: [...d.deals, Deal(a, b, terms.lastingPart, state.turn, state.turn + terms.rounds)]));
    }
    return ActionResult.ok(next);
  }

  /// [player] ends every running deal with [other] early. It is allowed, and
  /// costs a small incident ([IncidentKind.dealEnded]) in the eyes of the other.
  static ActionResult end(GameState state, String player, String other) {
    final d = state.diplomacy;
    final ending = d.deals.where((x) => x.involves(player) && x.involves(other)).toList();
    if (player == other || ending.isEmpty) return ActionResult.fail(state, ActionError.diplomacyInvalid);
    return ActionResult.ok(state.copyWith(
        diplomacy: d.copyWith(
            deals: [for (final x in d.deals) if (!ending.contains(x)) x],
            incidents: [...d.incidents, Incident(IncidentKind.dealEnded, player, other, state.turn)])));
  }

  /// Whether [a] and [b] have a running deal with a border guarantee.
  static bool guarded(GameState state, String a, String b) => state.diplomacy.deals.any(
      (d) => d.terms.guarantee && d.involves(a) && d.involves(b) && state.turn < d.until);

  /// The round's end: deals that ran out go, trade moves its goods; a trade
  /// one side cannot pay ends with a broken treaty against that side.
  /// Returns the new state.
  static GameState settle(GameState state, bool Function(String) known) {
    final d = state.diplomacy;
    if (d.deals.isEmpty) return state;
    var next = state;
    final kept = <Deal>[];
    final incidents = <Incident>[];
    for (final deal in d.deals) {
      if (!known(deal.a) || !known(deal.b)) continue;
      if (state.turn > deal.until) continue;
      if (d.status(deal.a, deal.b) == DiplomaticStatus.war) continue;
      final t = deal.terms;
      if (t.hasTrade) {
        var ra = next.getPlayerResources(deal.a), rb = next.getPlayerResources(deal.b);
        final aCan = ra.hasEnough(t.tradeGive!, t.tradeGiveAmount);
        final bCan = rb.hasEnough(t.tradeGet!, t.tradeGetAmount);
        if (!aCan || !bCan) {
          if (!aCan) incidents.add(Incident(IncidentKind.treatyBroken, deal.a, deal.b, state.turn));
          if (!bCan) incidents.add(Incident(IncidentKind.treatyBroken, deal.b, deal.a, state.turn));
          continue;
        }
        ra = ra.subtract(t.tradeGive!, t.tradeGiveAmount).add(t.tradeGet!, t.tradeGetAmount);
        rb = rb.subtract(t.tradeGet!, t.tradeGetAmount).add(t.tradeGive!, t.tradeGiveAmount);
        next = next.updatePlayerResources(deal.a, ra).updatePlayerResources(deal.b, rb);
      }
      // The round of its last day moves the last goods and ends it.
      if (state.turn >= deal.until) continue;
      kept.add(deal);
    }
    final nd = next.diplomacy;
    return next.copyWith(diplomacy: nd.copyWith(deals: kept, incidents: [...nd.incidents, ...incidents]));
  }
}
