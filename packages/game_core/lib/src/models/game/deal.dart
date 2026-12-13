import 'package:equatable/equatable.dart';

import '../resource/resource.dart';

/// What a proposal offers besides (or instead of) peace, a pact or an
/// alliance. Only in games with deep diplomacy. Read from the side of the one
/// who proposes: [give] goes from the proposer to the other, [get] the other
/// way. Payments are made once, when the offer is accepted; trade, shared
/// sight and the border guarantee run for [rounds] rounds as a [Deal].
class DealTerms extends Equatable {
  /// A payment once, from the proposer to the other player.
  final Map<ResourceType, int> give;

  /// A payment once, from the other player to the proposer.
  final Map<ResourceType, int> get;

  /// Trade, every round for [rounds] rounds: the proposer gives
  /// [tradeGiveAmount] of [tradeGive] and gets [tradeGetAmount] of [tradeGet].
  final ResourceType? tradeGive;
  final int tradeGiveAmount;
  final ResourceType? tradeGet;
  final int tradeGetAmount;

  /// Both see what the other's units and buildings see, for [rounds] rounds.
  final bool sight;

  /// Both keep their troops off the land of the other's cities, for [rounds] rounds.
  final bool guarantee;

  /// How long trade, sight and guarantee last (0 when there are none).
  final int rounds;

  const DealTerms({
    this.give = const {},
    this.get = const {},
    this.tradeGive,
    this.tradeGiveAmount = 0,
    this.tradeGet,
    this.tradeGetAmount = 0,
    this.sight = false,
    this.guarantee = false,
    this.rounds = 0,
  });

  bool get hasTrade => tradeGive != null && tradeGet != null;

  /// Whether anything runs over several rounds.
  bool get lasts => hasTrade || sight || guarantee;

  bool get hasPayment => give.values.any((v) => v > 0) || get.values.any((v) => v > 0);

  bool get isEmpty => !hasPayment && !lasts;

  /// Only payments: nothing that runs over time.
  bool get isSimplePayment => hasPayment && !lasts;

  int get giveTotal => give.values.fold(0, (a, b) => a + b);
  int get getTotal => get.values.fold(0, (a, b) => a + b);

  /// The same terms without the payments (what stays as a [Deal]).
  DealTerms get lastingPart => DealTerms(
      tradeGive: tradeGive,
      tradeGiveAmount: tradeGiveAmount,
      tradeGet: tradeGet,
      tradeGetAmount: tradeGetAmount,
      sight: sight,
      guarantee: guarantee,
      rounds: rounds);

  /// The terms seen from the other side (what they give is what I get).
  DealTerms get mirrored => DealTerms(
      give: get,
      get: give,
      tradeGive: tradeGet,
      tradeGiveAmount: tradeGetAmount,
      tradeGet: tradeGive,
      tradeGetAmount: tradeGiveAmount,
      sight: sight,
      guarantee: guarantee,
      rounds: rounds);

  DealTerms copyWith({
    Map<ResourceType, int>? give,
    Map<ResourceType, int>? get,
    bool? sight,
    bool? guarantee,
    int? rounds,
  }) =>
      DealTerms(
        give: give ?? this.give,
        get: get ?? this.get,
        tradeGive: tradeGive,
        tradeGiveAmount: tradeGiveAmount,
        tradeGet: tradeGet,
        tradeGetAmount: tradeGetAmount,
        sight: sight ?? this.sight,
        guarantee: guarantee ?? this.guarantee,
        rounds: rounds ?? this.rounds,
      );

  /// The same terms with a trade of [giveAmount] [giveType] for [getAmount] [getType].
  DealTerms withTrade(ResourceType giveType, int giveAmount, ResourceType getType, int getAmount) => DealTerms(
        give: give,
        get: get,
        tradeGive: giveType,
        tradeGiveAmount: giveAmount,
        tradeGet: getType,
        tradeGetAmount: getAmount,
        sight: sight,
        guarantee: guarantee,
        rounds: rounds,
      );

  static Map<String, dynamic> _bundle(Map<ResourceType, int> m) =>
      {for (final e in m.entries) if (e.value > 0) e.key.name: e.value};

  static Map<ResourceType, int> _bundleFrom(Object? json) => {
        for (final e in (json as Map<String, dynamic>? ?? const {}).entries)
          if (ResourceType.values.where((t) => t.name == e.key).firstOrNull case final t?)
            if (e.value is int && (e.value as int) > 0) t: e.value as int,
      };

  Map<String, dynamic> toJson() => {
        if (give.values.any((v) => v > 0)) 'give': _bundle(give),
        if (get.values.any((v) => v > 0)) 'get': _bundle(get),
        if (hasTrade)
          'trade': {
            'give': tradeGive!.name,
            'giveAmount': tradeGiveAmount,
            'get': tradeGet!.name,
            'getAmount': tradeGetAmount,
          },
        if (sight) 'sight': true,
        if (guarantee) 'guarantee': true,
        if (rounds > 0) 'rounds': rounds,
      };

  factory DealTerms.fromJson(Map<String, dynamic> json) {
    final trade = json['trade'] as Map<String, dynamic>?;
    ResourceType? type(Object? name) => ResourceType.values.where((t) => t.name == name).firstOrNull;
    final tg = trade == null ? null : type(trade['give']);
    final tr = trade == null ? null : type(trade['get']);
    final ok = tg != null && tr != null;
    return DealTerms(
      give: _bundleFrom(json['give']),
      get: _bundleFrom(json['get']),
      tradeGive: ok ? tg : null,
      tradeGiveAmount: ok ? trade!['giveAmount'] as int? ?? 0 : 0,
      tradeGet: ok ? tr : null,
      tradeGetAmount: ok ? trade!['getAmount'] as int? ?? 0 : 0,
      sight: json['sight'] == true,
      guarantee: json['guarantee'] == true,
      rounds: json['rounds'] as int? ?? 0,
    );
  }

  @override
  List<Object?> get props => [
        [for (final k in ResourceType.values) give[k] ?? 0],
        [for (final k in ResourceType.values) get[k] ?? 0],
        tradeGive,
        tradeGiveAmount,
        tradeGet,
        tradeGetAmount,
        sight,
        guarantee,
        rounds,
      ];
}

/// A running agreement between two players: what lasts of accepted
/// [DealTerms], from round [since] up to (not including) round [until].
class Deal extends Equatable {
  /// The one who proposed it and the one who accepted.
  final String a;
  final String b;
  final DealTerms terms;
  final int since;
  final int until;

  const Deal(this.a, this.b, this.terms, this.since, this.until);

  bool involves(String id) => a == id || b == id;

  String otherOf(String id) => id == a ? b : a;

  /// Rounds left in round [now].
  int roundsLeft(int now) => (until - now).clamp(0, 1 << 20);

  Map<String, dynamic> toJson() => {'a': a, 'b': b, 'terms': terms.toJson(), 'since': since, 'until': until};

  factory Deal.fromJson(Map<String, dynamic> json) => Deal(
        json['a'] as String,
        json['b'] as String,
        DealTerms.fromJson(json['terms'] as Map<String, dynamic>? ?? const {}),
        json['since'] as int? ?? 0,
        json['until'] as int? ?? 0,
      );

  @override
  List<Object?> get props => [a, b, terms, since, until];
}
