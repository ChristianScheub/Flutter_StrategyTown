import '../../models/game/deal.dart';
import '../../models/game/diplomacy_factors.dart';
import '../../models/game/text_ref.dart';
import '../../models/research/technology.dart';
import '../../models/resource/resource.dart';
import '../../rules/era_rules.dart';

/// What a computer player does with deals. One table by
/// level (`AiProfile.dealPolicy`) and one block of numbers ([DealWeights]):
/// everything the AI weighs about a deal is here and nowhere else, so it can
/// be tuned or swapped in one place.
class DealPolicy {
  /// Whether it takes any payment (a tribute for peace, a gift, a fee).
  final bool acceptsPayments;

  /// Whether it also takes trade, shared sight and border guarantees.
  final bool acceptsLasting;

  /// Whether it offers deals of its own now and then ([DealWeights.offerEvery]).
  final bool offers;

  const DealPolicy({this.acceptsPayments = false, this.acceptsLasting = false, this.offers = false});

  /// Very easy: no deals at all.
  static const none = DealPolicy();

  /// Easy: takes simple payments and tribute, nothing else.
  static const simplePayments = DealPolicy(acceptsPayments: true);

  /// Medium and above: everything.
  static const all = DealPolicy(acceptsPayments: true, acceptsLasting: true, offers: true);
}

/// The numbers a computer player weighs a deal by ("points", the same scale as
/// the opinion factors: the answer is a yes when the points are above zero).
/// First values, not tuned.
class DealWeights {
  DealWeights._();

  /// Points for each unit of a payment the AI receives (minus for each it pays).
  /// Units are worth the same for every resource (`DealRules.unitValue`).
  static const double unitPoints = 0.1;

  /// Points for each unit more the AI gets than it gives over a whole trade.
  static const double tradeUnitPoints = 0.05;

  /// What any trade is worth to the AI by itself (both sides profit from
  /// swapping a surplus for a need); an even trade with someone it dislikes
  /// then still fails on the opinion.
  static const double tradeWelcome = 10;

  /// Fixed worth of shared sight, of a border guarantee and of a right of passage (a passage is a smaller sign of trust: the
  /// other's army may walk in as well).
  static const double sightPoints = 6;
  static const double guaranteePoints = 8;
  static const double passagePoints = 3;

  /// Rounds between two offers of its own to one player.
  static const int offerEvery = 12;

  // ---- technologies (see TechTradeRules) ----

  /// A technology counts its value points ([EraRules.valueOf]) as units of
  /// payment, at [unitPoints] each. Given away it counts [techSellFactor]
  /// times as much (it gives a rival an edge), so the price has to be that
  /// much higher; got, it counts once.
  static const double techSellFactor = 1.5;

  /// It offers to buy a technology it sees a player has at this many times
  /// the value points (a little above what a seller wants), and at most once
  /// in [techOfferEvery] rounds to one player, from this round on.
  static const double techBuyPrice = 1.6;
  static const int techOfferEvery = 24;
  static const int techOfferFrom = 30;

  /// It offers to buy only from players it thinks this well of (opinion points).
  static const double techFriendOpinion = 0;

  /// It pays at most this share of a store and keeps its reserve for a
  /// technology.
  static const double techPayShare = 0.5;

  /// The points of the technology of [terms] as the one who is asked sees
  /// it (terms from the proposer's side): [scale] divides the worth of units
  /// as for payments. Null without a technology.
  static DiplomacyFactor? techFactor(DealTerms terms, {double scale = 1}) {
    if (!terms.hasTech) return null;
    final id = terms.techGive ?? terms.techGet!;
    final tech = TechTree.standard.byId(id);
    final value = tech == null ? 0 : EraRules.valueOf(tech);
    final name = tech?.name ?? id;
    if (terms.techGive != null) {
      return DiplomacyFactor('Technology to them', value * unitPoints / scale, '$name, worth $value points',
          const TextRef('dealFactor:techToThem'), TextRef('dealFactor:techWorth', {'techId': id, 'points': value}));
    }
    return DiplomacyFactor(
        'Technology from them',
        -value * techSellFactor * unitPoints / scale,
        '$name, worth $value points, they ask ${techSellFactor}x',
        const TextRef('dealFactor:techFromThem'),
        TextRef('dealFactor:techWorthAsked', {'techId': id, 'points': value, 'factor': techSellFactor}));
  }

  /// A tribute for peace: this share of its largest store, at least [tributeMin].
  static const double tributeShare = 0.1;
  static const int tributeMin = 20;

  /// An offered trade moves at least this much per round.
  static const int tradeAmount = 5;

  /// Shared sight offered to an ally, in rounds.
  static const int sightRounds = 20;

  /// Offers of a trader (improved logic): no offers to players it thinks this badly of.
  static const double dislike = -15;


  /// A trade needs this much of the surplus resource, and the resource it is
  /// short of below a [tradeImbalance]-th of it.
  static const int tradeSurplus = 200;
  static const int tradeImbalance = 3;

  /// Per round it trades this share of its surplus (between [tradeAmount] and
  /// the rules' cap), for this many rounds.
  static const double tradeShare = 0.02;
  static const int traderRounds = 15;

  /// Below this much of a resource it buys [buyAmount] of it once, paying
  /// [buyPremium] times as much of its surplus.
  static const int buyBelow = 40;
  static const int buyAmount = 100;
  static const double buyPremium = 1.3;

  /// A demand from a player whose army is more than [fearFrom] times its own
  /// counts [fearPoints] for each time more (at most [fearMax]): twice the army
  /// gets a tribute of about 300, a little more gets nothing.
  static const double fearFrom = 1.3;
  static const double fearPoints = 35;
  static const double fearMax = 60;

  /// It asks a tribute of [demandAmount] from players whose army is less than
  /// a [demandFrom]-th of its own.
  static const double demandFrom = 2;
  static const int demandAmount = 150;

  /// A tribute asked and a purchase are at least this share of its surplus.
  static const double sizeShare = 0.01;

  /// The factors for [terms] as the one who is asked sees them. [terms] are
  /// read from the proposer's side: what the proposer gives, the AI gets.
  ///
  /// [scale] divides what payments and trade amounts are worth (see
  /// [paymentScale]): 1 counts every unit alike.
  ///
  /// [stock] (improved logic) is the AI's own store: then each resource is worth
  /// what the AI needs it (see [needScale]), not only how much it is.
  static List<DiplomacyFactor> factors(DealTerms terms, {double scale = 1, Map<ResourceType, int>? stock}) {
    if (stock != null) return _byNeed(terms, stock);
    final out = <DiplomacyFactor>[];
    if (terms.hasPayment) {
      final net = terms.giveTotal - terms.getTotal;
      out.add(DiplomacyFactor(
          net >= 0 ? 'Payment to them' : 'Payment from them',
          net * unitPoints / scale,
          '${terms.giveTotal} given, ${terms.getTotal} asked',
          TextRef(net >= 0 ? 'dealFactor:paymentToThem' : 'dealFactor:paymentFromThem'),
          TextRef('dealFactor:payment', {'given': terms.giveTotal, 'asked': terms.getTotal})));
    }
    if (terms.hasTrade) {
      final net = (terms.tradeGiveAmount - terms.tradeGetAmount) * terms.rounds;
      out.add(DiplomacyFactor(
          'Trade for ${terms.rounds} rounds',
          tradeWelcome + net * tradeUnitPoints / scale,
          '${terms.tradeGiveAmount} ${terms.tradeGive!.name} for ${terms.tradeGetAmount} ${terms.tradeGet!.name} a round',
          TextRef('dealFactor:trade', {'rounds': terms.rounds}),
          TextRef('dealFactor:tradeAmounts', {
            'giveAmount': terms.tradeGiveAmount,
            'resourceGive': terms.tradeGive!.name,
            'getAmount': terms.tradeGetAmount,
            'resourceGet': terms.tradeGet!.name,
          })));
    }
    out.addAll(_lasting(terms));
    final tech = techFactor(terms, scale: scale);
    if (tech != null) out.add(tech);
    return out;
  }

  /// The factors of the lasting terms other than trade, worth the same however they are judged.
  static List<DiplomacyFactor> _lasting(DealTerms terms) => [
        if (terms.sight)
          const DiplomacyFactor('Shared sight', sightPoints, 'both see what the other sees',
              TextRef('dealFactor:sharedSight'), TextRef('dealFactor:sharedSightHint')),
        if (terms.guarantee)
          const DiplomacyFactor('Border guarantee', guaranteePoints, 'troops stay off each other\'s land',
              TextRef('dealFactor:borderGuarantee'), TextRef('dealFactor:borderGuaranteeHint')),
        if (terms.passage)
          const DiplomacyFactor('Right of passage', passagePoints, 'both may cross the other\'s land',
              TextRef('dealFactor:passage'), TextRef('dealFactor:passageHint')),
      ];

  /// A unit of a resource is worth this many times less, the more
  /// of it the AI has: up to [wealthUnit] in store every unit counts fully,
  /// with ten times that a tenth. 999,999 food more is nice to have, no reason
  /// to give anything for it.
  static double needScale(int store) => store <= wealthUnit ? 1 : store / wealthUnit;

  static double _worth(Map<ResourceType, int> bundle, Map<ResourceType, int> stock) =>
      bundle.entries.fold(0.0, (a, e) => a + e.value / needScale(stock[e.key] ?? 0));

  /// [factors] judged by need: what the AI gets counts by how short of it it
  /// is, what it gives by how much it has. A trade is welcome only for
  /// something it has less of than what it gives.
  static List<DiplomacyFactor> _byNeed(DealTerms terms, Map<ResourceType, int> stock) {
    final out = <DiplomacyFactor>[];
    if (terms.hasPayment) {
      final net = _worth(terms.give, stock) - _worth(terms.get, stock);
      out.add(DiplomacyFactor(
          net >= 0 ? 'Payment to them' : 'Payment from them',
          net * unitPoints,
          '${terms.giveTotal} given, ${terms.getTotal} asked, by what they need',
          TextRef(net >= 0 ? 'dealFactor:paymentToThem' : 'dealFactor:paymentFromThem'),
          TextRef('dealFactor:paymentByNeed', {'given': terms.giveTotal, 'asked': terms.getTotal})));
    }
    if (terms.hasTrade) {
      final gets = terms.tradeGive!, gives = terms.tradeGet!;
      final net = (terms.tradeGiveAmount / needScale(stock[gets] ?? 0) -
              terms.tradeGetAmount / needScale(stock[gives] ?? 0)) *
          terms.rounds;
      final wanted = (stock[gets] ?? 0) < (stock[gives] ?? 0);
      out.add(DiplomacyFactor(
          'Trade for ${terms.rounds} rounds',
          (wanted ? tradeWelcome : 0) + net * tradeUnitPoints,
          '${terms.tradeGiveAmount} ${gets.name} for ${terms.tradeGetAmount} ${gives.name} a round'
              '${wanted ? '' : ', they have enough ${gets.name}'}',
          TextRef('dealFactor:trade', {'rounds': terms.rounds}),
          TextRef(wanted ? 'dealFactor:tradeAmounts' : 'dealFactor:tradeAmountsEnough', {
            'giveAmount': terms.tradeGiveAmount,
            'resourceGive': gets.name,
            'getAmount': terms.tradeGetAmount,
            'resourceGet': gives.name,
          })));
    }
    out.addAll(_lasting(terms));
    // A technology is worth what a unit is worth to a player with this much in store (on average).
    final mean = stock.values.isEmpty ? 0 : stock.values.fold(0, (a, b) => a + b) ~/ stock.length;
    final tech = techFactor(terms, scale: needScale(mean));
    if (tech != null) out.add(tech);
    return out;
  }

  /// How many units of payment make the points come out above zero when they
  /// are [shortfall] short (at least 1).
  static int paymentFor(double shortfall, {double scale = 1}) => (shortfall * scale / unitPoints).floor() + 1;

  /// A payment is worth what it is to the one who gets or gives
  /// it. Up to [wealthUnit] in store every unit counts alike; a player with
  /// more counts each unit that many times less (a few hundred are a lot to a
  /// poor player and nothing to one with a million).
  static double paymentScale(int store) => store <= wealthUnit ? 1 : store / wealthUnit;

  static const int wealthUnit = 3000;

  /// The resource of [stock] there is most of (ties: the first in the enum).
  static ResourceType richest(Map<ResourceType, int> stock) {
    var best = ResourceType.values.first;
    for (final t in ResourceType.values) {
      if ((stock[t] ?? 0) > (stock[best] ?? 0)) best = t;
    }
    return best;
  }
}
