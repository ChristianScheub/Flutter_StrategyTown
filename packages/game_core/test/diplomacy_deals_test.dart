import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_memory.dart';
import 'package:game_core/src/agents/rule_based/deal_policy.dart';
import 'package:game_core/src/agents/rule_based/diplomacy_module.dart';
import 'package:game_core/src/agents/rule_based/diplomacy_texts.dart';
import 'package:game_core/src/agents/rule_based/doctrine.dart';
import 'package:game_core/src/models/game/player.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

/// Players a (the AI), b, c, d with a city and five soldiers each, and 500 of each resource.
GameState world({bool deep = true, int turn = 30, Map<String, int> soldiers = const {}}) {
  final ids = ['a', 'b', 'c', 'd'];
  // 500 of each resource.
  final rich = ResourcesCollection.initial()
      .add(ResourceType.stone, 300)
      .add(ResourceType.iron, 400)
      .add(ResourceType.food, 300);
  return GameState.empty().copyWith(
    diplomacyDeep: deep,
    playerManager: PlayerManager(players: {
      for (final id in ids) id: Player.ai(id: id, name: id, resources: rich),
    }),
    currentPlayerId: 'a',
    turn: turn,
    buildings: [
      for (var i = 0; i < ids.length; i++) Building.create(BuildingType.cityCenter, pos(i * 100, 100), ownerID: ids[i]),
    ],
    units: [
      for (var i = 0; i < ids.length; i++)
        for (var n = 0; n < (soldiers[ids[i]] ?? 5); n++)
          UnitFactory.createUnit(UnitType.soldierTroop, pos(i * 100 + n, 90), ownerID: ids[i]),
    ],
  );
}

int amount(GameState s, String id, ResourceType t) => s.getPlayerResources(id).getAmount(t);

GameState ok(GameState s, GameCommand c) {
  final r = executeCommand(s, c);
  expect(r.ok, isTrue, reason: '${c.type}: ${r.error}');
  return r.state;
}

ActionError? fails(GameState s, GameCommand c) {
  final r = executeCommand(s, c);
  expect(r.ok, isFalse, reason: c.type);
  return r.error;
}

GameState atWar(GameState s, String x, String y, {int since = 1}) =>
    s.copyWith(diplomacy: s.diplomacy.withRelation(x, y, Relation(DiplomaticStatus.war, since: since)));

GameState advance(GameState s, int rounds) {
  for (var i = 0; i < rounds; i++) {
    s = DiplomacyRules.endOfRound(s.copyWith(turn: s.turn + 1));
  }
  return s;
}

const trade = DealTerms(rounds: 5);
final tradeIronForFood = trade.withTrade(ResourceType.iron, 10, ResourceType.food, 10);

/// The same trade the other way: food comes in, iron goes out.
final tradeFoodForIron = trade.withTrade(ResourceType.food, 10, ResourceType.iron, 10);

/// [s] with a short of food (300 instead of 500): a trade that brings food
/// in is what it needs.
GameState shortOfFood(GameState s) =>
    s.updatePlayerResources('a', s.getPlayerResources('a').subtract(ResourceType.food, 200));

/// b proposes [terms] as [kind] to a and a accepts.
GameState agreed(GameState s, DealTerms terms, {ProposalKind kind = ProposalKind.deal, String from = 'b', String to = 'a'}) {
  s = ok(s, Propose(from, to, kind, terms));
  return ok(s, Respond(to, from, true));
}

void main() {
  setUp(() => GameRng.seed(1));
  final medium = AiDifficulty.medium.profile;
  final easy = AiDifficulty.easy.profile;

  group('the rules', () {
    test('a classic game takes no terms and no deals', () {
      final s = world(deep: false);
      expect(fails(s, Propose('b', 'a', ProposalKind.deal, tradeIronForFood)), ActionError.diplomacyInvalid);
      expect(fails(atWar(s, 'b', 'a'), Propose('b', 'a', ProposalKind.peace, const DealTerms(give: {ResourceType.iron: 10}))),
          ActionError.diplomacyInvalid);
      expect(fails(s, EndDeal('b', 'a')), ActionError.diplomacyInvalid);
      // Without terms, everything is as before.
      ok(atWar(s, 'b', 'a'), const Propose('b', 'a', ProposalKind.peace));
    });

    test('peace for a payment: paid when accepted, and not before', () {
      final s = atWar(world(), 'b', 'a');
      var p = ok(s, const Propose('b', 'a', ProposalKind.peace, DealTerms(give: {ResourceType.iron: 100})));
      expect(amount(p, 'b', ResourceType.iron), 500);
      p = ok(p, const Respond('a', 'b', true));
      expect(p.diplomacy.status('a', 'b'), DiplomaticStatus.peace);
      expect(amount(p, 'b', ResourceType.iron), 400);
      expect(amount(p, 'a', ResourceType.iron), 600);
      // Declined: nothing moves.
      final d = ok(ok(s, const Propose('b', 'a', ProposalKind.peace, DealTerms(give: {ResourceType.iron: 100}))),
          const Respond('a', 'b', false));
      expect(amount(d, 'b', ResourceType.iron), 500);
    });

    test('a payment asked for goes the other way', () {
      final s = agreed(world(), const DealTerms(get: {ResourceType.stone: 50, ResourceType.food: 20}));
      expect(amount(s, 'b', ResourceType.stone), 550);
      expect(amount(s, 'a', ResourceType.stone), 450);
      expect(amount(s, 'b', ResourceType.food), 520);
      expect(s.diplomacy.deals, isEmpty); // a payment is no running deal
    });

    group('the caps follow the stores', () {
      GameState rich(GameState s, String id, int amountEach) => s.updatePlayerResources(
          id, ResourcesCollection.empty().add(ResourceType.iron, amountEach).add(ResourceType.food, amountEach));

      test('small stores: the fixed caps hold', () {
        final s = world();
        expect(DealRules.paymentCap(s, 'b', ResourceType.iron), 300);
        expect(DealRules.tradeCap(s, 'b', ResourceType.iron), 20);
        // 10 % of 2900 is still below 300.
        expect(DealRules.paymentCap(rich(s, 'b', 2900), 'b', ResourceType.iron), 300);
      });

      test('big stores: a payment may be a tenth of the giver\'s store', () {
        var s = rich(world(), 'b', 100000);
        s = rich(s, 'a', 50000);
        expect(DealRules.paymentCap(s, 'b', ResourceType.iron), 10000);
        Propose give(int n) => Propose('b', 'a', ProposalKind.deal, DealTerms(give: {ResourceType.iron: n}));
        Propose ask(int n) => Propose('b', 'a', ProposalKind.deal, DealTerms(get: {ResourceType.iron: n}));
        ok(s, give(10000));
        expect(fails(s, give(10001)), ActionError.diplomacyInvalid);
        // What is asked is capped by the other side's store.
        ok(s, ask(5000));
        expect(fails(s, ask(5001)), ActionError.diplomacyInvalid);
        // Accepting moves exactly the amounts and creates nothing.
        final done = agreed(s, const DealTerms(give: {ResourceType.iron: 10000}));
        expect(amount(done, 'b', ResourceType.iron), 90000);
        expect(amount(done, 'a', ResourceType.iron), 60000);
      });

      test('the caps are checked again on acceptance and the stores on settling', () {
        var s = rich(world(), 'b', 100000);
        s = ok(s, const Propose('b', 'a', ProposalKind.deal, DealTerms(give: {ResourceType.iron: 10000})));
        // Meanwhile b spent most of it: the offer is beyond the cap now.
        final spent = rich(s, 'b', 20000);
        expect(fails(spent, const Respond('a', 'b', true)), ActionError.diplomacyInvalid);
        // And with less than the offer, there is not enough.
        final broke = rich(s, 'b', 5);
        expect(fails(broke, const Respond('a', 'b', true)), isNotNull);
        // A running trade cannot move what a side has not got.
        final run = agreed(world(), tradeIronForFood);
        final drained = run.updatePlayerResources('b', ResourcesCollection.empty());
        final after = DealRules.settle(drained, (_) => true);
        expect(after.diplomacy.deals, isEmpty);
        expect(amount(after, 'a', ResourceType.iron), amount(drained, 'a', ResourceType.iron));
      });

      test('a trade may move twice the giver\'s yield of the resource; it stays a swap', () {
        var s = world();
        s = s.copyWith(buildings: [
          ...s.buildings,
          for (var i = 0; i < 12; i++) Building.create(BuildingType.farm, pos(i, 105), ownerID: 'a'),
        ]);
        final income = UpkeepRules.foodIncome(s, 'a');
        expect(income, greaterThan(20));
        expect(DealRules.tradeCap(s, 'a', ResourceType.food), income * 2);
        // a gives food (the tradeGet side of b's offer), b gives iron.
        DealTerms food(int n) => trade.withTrade(ResourceType.iron, 20, ResourceType.food, n);
        Propose p(int n) => Propose('b', 'a', ProposalKind.deal, food(n));
        ok(s, p(income * 2));
        expect(fails(s, p(income * 2 + 1)), ActionError.diplomacyInvalid);
        // b has no yield: its side stays at 20.
        expect(
            fails(s, Propose('b', 'a', ProposalKind.deal, trade.withTrade(ResourceType.iron, 21, ResourceType.food, 5))),
            ActionError.diplomacyInvalid);
        final run = agreed(s, food(income * 2));
        int total(GameState g, ResourceType t) => amount(g, 'a', t) + amount(g, 'b', t);
        final settled = DealRules.settle(run, (_) => true);
        for (final t in ResourceType.values) {
          expect(total(settled, t), total(run, t), reason: '${t.name} neither appears nor vanishes');
        }
        expect(amount(settled, 'a', ResourceType.food), amount(run, 'a', ResourceType.food) - income * 2);
        expect(amount(settled, 'a', ResourceType.iron), amount(run, 'a', ResourceType.iron) + 20);
      });
    });

    test('the caps and the stores are checked when the offer is sent', () {
      final s = world();
      Propose deal(DealTerms t) => Propose('b', 'a', ProposalKind.deal, t);
      expect(fails(s, deal(const DealTerms(give: {ResourceType.iron: 301}))), ActionError.diplomacyInvalid);
      expect(fails(s, deal(const DealTerms(give: {ResourceType.iron: 450}))), ActionError.diplomacyInvalid);
      final poor = s.updatePlayerResources('b', ResourcesCollection.empty());
      expect(fails(poor, deal(const DealTerms(give: {ResourceType.iron: 10}))), ActionError.notEnoughResources);
      expect(fails(poor, deal(const DealTerms(get: {ResourceType.stone: 400}))), ActionError.diplomacyInvalid);
      expect(fails(s, deal(const DealTerms())), ActionError.diplomacyInvalid);
      // Trade: both amounts and the time are limited, and a trade needs two resources.
      expect(fails(s, deal(trade.withTrade(ResourceType.iron, 21, ResourceType.food, 5))), ActionError.diplomacyInvalid);
      expect(fails(s, deal(trade.withTrade(ResourceType.iron, 5, ResourceType.iron, 5))), ActionError.diplomacyInvalid);
      expect(fails(s, deal(const DealTerms(rounds: 2).withTrade(ResourceType.iron, 5, ResourceType.food, 5))),
          ActionError.diplomacyInvalid);
      expect(fails(s, deal(const DealTerms(rounds: 31).withTrade(ResourceType.iron, 5, ResourceType.food, 5))),
          ActionError.diplomacyInvalid);
      expect(fails(s, deal(const DealTerms(sight: true))), ActionError.diplomacyInvalid); // no time
      // Pacts and alliances carry nothing; a deal needs peace or better.
      expect(fails(s, Propose('b', 'a', ProposalKind.pact, const DealTerms(give: {ResourceType.iron: 5}))),
          ActionError.diplomacyInvalid);
      expect(fails(atWar(s, 'b', 'a'), deal(tradeIronForFood)), ActionError.diplomacyInvalid);
      // Peace takes a payment, not a trade.
      expect(fails(atWar(s, 'b', 'a'), Propose('b', 'a', ProposalKind.peace, tradeIronForFood)), ActionError.diplomacyInvalid);
    });

    test('no second offer of the same kind, and no second deal of the same kind', () {
      var s = ok(world(), Propose('b', 'a', ProposalKind.deal, tradeIronForFood));
      expect(fails(s, Propose('b', 'a', ProposalKind.deal, tradeIronForFood)), ActionError.alreadyProposed);
      s = ok(s, const Respond('a', 'b', true));
      expect(s.diplomacy.deals, hasLength(1));
      expect(fails(s, Propose('a', 'b', ProposalKind.deal, tradeIronForFood)), ActionError.alreadyProposed);
      // Something else is fine.
      ok(s, const Propose('a', 'b', ProposalKind.deal, DealTerms(sight: true, rounds: 5)));
    });

    test('trade moves the goods every round for N rounds and ends clean', () {
      var s = agreed(world(), tradeIronForFood);
      expect(s.diplomacy.deals.single.until, 35);
      final ironB = amount(s, 'b', ResourceType.iron), foodA = amount(s, 'a', ResourceType.food);
      for (var i = 1; i <= 5; i++) {
        s = advance(s, 1);
        expect(amount(s, 'b', ResourceType.iron), ironB - 10 * i, reason: 'round $i');
        expect(amount(s, 'a', ResourceType.food), foodA - 10 * i, reason: 'round $i');
        expect(amount(s, 'a', ResourceType.iron), 500 + 10 * i);
        expect(amount(s, 'b', ResourceType.food), 500 + 10 * i);
      }
      expect(s.diplomacy.deals, isEmpty);
      s = advance(s, 3);
      expect(amount(s, 'b', ResourceType.iron), ironB - 50);
      expect(s.diplomacy.incidents.where((i) => i.kind == IncidentKind.treatyBroken), isEmpty);
    });

    test('a side that cannot deliver ends the deal and is held to it', () {
      var s = agreed(world(), tradeIronForFood);
      // a has no food left after the first round.
      s = advance(s, 1);
      s = s.updatePlayerResources('a', s.getPlayerResources('a').subtract(ResourceType.food, amount(s, 'a', ResourceType.food)));
      s = advance(s, 1);
      expect(s.diplomacy.deals, isEmpty);
      final broken = s.diplomacy.incidents.where((i) => i.kind == IncidentKind.treatyBroken).single;
      expect((broken.actor, broken.victim), ('a', 'b'));
      expect(DiplomacyOpinion.reputationOf(s, 'a'), lessThan(0));
    });

    test('a declaration of war breaks every deal with that player', () {
      var s = agreed(agreed(world(), tradeIronForFood), const DealTerms(sight: true, rounds: 10));
      s = agreed(s, const DealTerms(sight: true, rounds: 10), from: 'c');
      expect(s.diplomacy.deals, hasLength(3));
      s = ok(s, const DeclareWar('b', 'a'));
      expect(s.diplomacy.deals.map((d) => d.involves('c')), [true]);
      final kinds = s.diplomacy.incidents.map((i) => i.kind);
      expect(kinds, contains(IncidentKind.treatyBroken));
      expect(s.diplomacy.incidents.where((i) => i.kind == IncidentKind.treatyBroken).length, 1);
    });

    test('ending a deal early costs a small incident', () {
      var s = agreed(world(), tradeIronForFood);
      s = ok(s, const EndDeal('a', 'b'));
      expect(s.diplomacy.deals, isEmpty);
      expect(s.diplomacy.incidents.single, Incident(IncidentKind.dealEnded, 'a', 'b', 30));
      expect(fails(s, const EndDeal('a', 'b')), ActionError.diplomacyInvalid);
      // b feels it a little.
      expect(DiplomacyOpinion.of(s, 'b', 'a').factors.map((f) => f.label), contains(IncidentKind.dealEnded.label));
    });

    test('shared sight counts for the deal partner only in deep games and only while it runs', () {
      final s = agreed(world(), const DealTerms(sight: true, rounds: 5));
      expect(Vision.sideOf(s, 'a'), {'a', 'b'});
      expect(Vision.sideOf(s, 'b'), {'a', 'b'});
      expect(Vision.sideOf(s, 'c'), {'c'});
      expect(Vision.sideOf(s.copyWith(turn: 34), 'a'), {'a', 'b'});
      expect(Vision.sideOf(s.copyWith(turn: 35), 'a'), {'a'});
      expect(Vision.sideOf(s.copyWith(diplomacyDeep: false), 'a'), {'a'});
      expect(Vision.sideOf(advance(s, 6), 'a'), {'a'});
      // With fog, a sees b's units while it runs.
      final fog = s.copyWith(fogOfWar: true, units: [
        ...s.units,
        UnitFactory.createUnit(UnitType.soldierTroop, pos(60, 60), ownerID: 'c'),
      ]);
      bool sees(GameState g) => Perception.of(g, 'a').units.any((u) => u.ownerID == 'c');
      expect(sees(fog), isFalse);
      expect(sees(fog.copyWith(units: [...fog.units, UnitFactory.createUnit(UnitType.soldierTroop, pos(59, 60), ownerID: 'b')])), isTrue);
      expect(sees(fog.copyWith(units: [...fog.units, UnitFactory.createUnit(UnitType.soldierTroop, pos(59, 60), ownerID: 'b')], diplomacyDeep: false)), isFalse);
    });

    test('concealed ships do not trigger tension or break a guarantee until detected', () {
      for (final guarantee in [false, true]) {
        final base = guarantee ? agreed(world(), const DealTerms(guarantee: true, rounds: 10)) : world();
        final subs = [for (final x in [99, 100, 101]) UnitFactory.createUnit(UnitType.submarine, pos(x, 106), ownerID: 'a')];
        final hidden = base.copyWith(units: [...base.units, ...subs]);
        final quiet = advance(hidden, 1);
        expect(quiet.diplomacy.incidents, isEmpty);
        expect(quiet.diplomacy.deals.length, guarantee ? 1 : 0);
        final detected = hidden.copyWith(units: [...hidden.units, UnitFactory.createUnit(UnitType.destroyer, pos(100, 104), ownerID: 'b')]);
        final result = advance(detected, 1);
        expect(result.diplomacy.incidents.map((i) => i.kind), contains(guarantee ? IncidentKind.borderViolation : IncidentKind.borderTension));
        expect(result.diplomacy.deals, isEmpty);
      }
    });

    test('troops at the other side\'s border break a border guarantee, and count twice', () {
      var s = agreed(world(), const DealTerms(guarantee: true, rounds: 10));
      // Two tiles from the land of b (its city at (100,100) holds y 95 to 105): at its border.
      s = s.copyWith(units: [
        ...s.units,
        for (final (dx, dy) in [(0, 0), (0, -1), (1, -1)]) UnitFactory.createUnit(UnitType.soldierTroop, pos(100 + dx, 107 + dy), ownerID: 'a'),
      ]);
      s = advance(s, 1);
      expect(s.diplomacy.deals, isEmpty);
      final kinds = s.diplomacy.incidents.map((i) => i.kind).toList();
      expect(kinds.where((k) => k == IncidentKind.borderViolation).length, 2);
      expect(kinds.where((k) => k == IncidentKind.treatyBroken).length, 1);
      // The breaker is the side whose troops stand at the border (a), against the other (b).
      expect(s.diplomacy.incidents.map((i) => (i.actor, i.victim)).toSet(), {('a', 'b')});
      expect(DiplomacyRules.hasCause(s, 'b', 'a'), isTrue, reason: 'the breach is a cause for war');
      // In the next rounds the same troops are no tension on top of it, within the cooldown.
      final again = advance(s, 2);
      expect(again.diplomacy.incidents.where((i) => i.kind == IncidentKind.borderTension), isEmpty);
      // Without the guarantee it is a tension, once for the pair.
      var plain = world().copyWith(units: s.units);
      plain = advance(plain, 1);
      expect(plain.diplomacy.incidents.map((i) => i.kind), [IncidentKind.borderTension]);
    });

    test('players who left the game take their deals with them', () {
      var s = agreed(world(), tradeIronForFood);
      s = s.copyWith(
          units: s.units.where((u) => u.ownerID != 'b').toList(),
          buildings: s.buildings.where((b) => b.ownerID != 'b').toList());
      s = advance(s, 1);
      expect(s.diplomacy.deals, isEmpty);
    });
  });

  group('saves and commands', () {
    test('deals and terms make the round trip; old saves have none', () {
      var s = ok(world(), Propose('b', 'a', ProposalKind.deal, tradeIronForFood));
      s = ok(s, const Propose('c', 'a', ProposalKind.deal, DealTerms(sight: true, guarantee: true, rounds: 8)));
      s = ok(s, const Respond('a', 'c', true));
      final back = GameState.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);
      expect(back.diplomacy.proposals, s.diplomacy.proposals);
      expect(back.diplomacy.deals, s.diplomacy.deals);
      expect(back.diplomacy.proposals.single.terms, tradeIronForFood);
      final json = jsonDecode(jsonEncode(world(deep: false).toJson())) as Map<String, dynamic>;
      expect((json['diplomacy'] as Map).containsKey('deals'), isFalse);
      expect(GameState.fromJson(json).diplomacy.deals, isEmpty);
      expect(const Proposal('a', 'b', ProposalKind.peace, 3).toJson().containsKey('terms'), isFalse);
    });

    test('the new commands go through the codec and a recording replays', () {
      final commands = <GameCommand>[
        Propose('b', 'a', ProposalKind.deal, tradeIronForFood.copyWith(give: const {ResourceType.wood: 5})),
        const Respond('a', 'b', true),
        const EndDeal('a', 'b'),
        const Propose('b', 'a', ProposalKind.pact),
      ];
      for (final c in commands) {
        final back = CommandCodec.fromJson(jsonDecode(jsonEncode(CommandCodec.toJson(c))) as Map<String, dynamic>);
        expect(CommandCodec.toJson(back), CommandCodec.toJson(c));
      }
      // The same commands on the same state give the same state, twice.
      GameState run() {
        var s = world();
        for (final c in commands.take(3)) {
          s = ok(s, CommandCodec.fromJson(CommandCodec.toJson(c)));
        }
        return s;
      }

      expect(jsonEncode(run().diplomacy.toJson()), jsonEncode(run().diplomacy.toJson()));
      expect(run().diplomacy.incidents.single.kind, IncidentKind.dealEnded);
    });
  });

  group('the computer players', () {
    GameState friends(GameState s) => s.copyWith(
        diplomacy: s.diplomacy.copyWith(incidents: [
          for (var i = 0; i < 3; i++) Incident(IncidentKind.sharedWar, 'a', 'b', 30),
        ]));

    test('an even trade is taken, one that robs them is not', () {
      final s = shortOfFood(world());
      final even = DiplomacyModule.prognosis(s, 'a', 'b', ProposalKind.deal, profile: medium, terms: tradeFoodForIron);
      expect(even.yes, isTrue);
      expect(even.factors.map((f) => f.label), contains('Trade for 5 rounds'));
      final robbery = DiplomacyModule.prognosis(s, 'a', 'b', ProposalKind.deal,
          profile: medium, terms: const DealTerms(rounds: 30).withTrade(ResourceType.iron, 1, ResourceType.food, 20));
      expect(robbery.yes, isFalse);
      expect(robbery.paymentUnits, isNotNull);
      // Somebody they dislike does not get even a fair one.
      final grudge = s.copyWith(
          diplomacy: s.diplomacy.copyWith(incidents: [
        for (var i = 0; i < 3; i++) Incident(IncidentKind.cityTaken, 'b', 'a', 30),
      ]));
      expect(DiplomacyModule.prognosis(grudge, 'a', 'b', ProposalKind.deal, profile: medium, terms: tradeFoodForIron).yes, isFalse);
      // An even trade that takes away what they are short of is not worth it.
      expect(DiplomacyModule.prognosis(s, 'a', 'b', ProposalKind.deal, profile: medium, terms: tradeIronForFood).yes, isFalse);
    });

    test('a payment that closes the gap turns the answer', () {
      final s = world();
      const asks = DealTerms(rounds: 30);
      final robbery = asks.withTrade(ResourceType.iron, 1, ResourceType.food, 20);
      final no = DiplomacyModule.prognosis(s, 'a', 'b', ProposalKind.deal, profile: medium, terms: robbery);
      final pay = no.paymentUnits!;
      final paid = robbery.copyWith(give: {ResourceType.stone: pay});
      expect(DiplomacyModule.prognosis(s, 'a', 'b', ProposalKind.deal, profile: medium, terms: paid).yes, isTrue);
      expect(DiplomacyModule.prognosis(s, 'a', 'b', ProposalKind.deal, profile: medium,
              terms: robbery.copyWith(give: {ResourceType.stone: pay - 1})).yes,
          isFalse);
    });

    test('vetoes hold for deals too', () {
      final s = friends(world());
      final traitor = s.copyWith(diplomacy: s.diplomacy.copyWith(traitors: {'b'}));
      final p = DiplomacyModule.prognosis(traitor, 'a', 'b', ProposalKind.deal, profile: medium,
          terms: const DealTerms(give: {ResourceType.iron: 300}));
      expect(p.yes, isFalse);
      expect(p.vetoed, isTrue);
      expect(p.paymentUnits, isNull);
      // Peace with a tribute: a war that is too young is no peace, whatever the payment.
      final young = atWar(s, 'a', 'b', since: 28);
      final peace = DiplomacyModule.prognosis(young, 'a', 'b', ProposalKind.peace,
          profile: medium, terms: const DealTerms(give: {ResourceType.iron: 300}));
      expect(peace.yes, isFalse);
      expect(peace.vetoed, isTrue);
      // They cannot pay what is asked.
      final broke = s.updatePlayerResources('a', ResourcesCollection.empty());
      expect(DiplomacyModule.prognosis(broke, 'a', 'b', ProposalKind.deal,
              profile: medium, terms: const DealTerms(get: {ResourceType.iron: 10})).why,
          'they cannot pay that');
    });

    test('the levels: Very easy takes nothing, Easy only payments, Medium everything', () {
      final s = shortOfFood(world());
      DiplomacyAnswer ask(AiProfile p, ProposalKind k, DealTerms t) =>
          DiplomacyModule.prognosis(k == ProposalKind.peace ? atWar(s, 'a', 'b') : s, 'a', 'b', k, profile: p, terms: t);
      const gift = DealTerms(give: {ResourceType.iron: 100});
      expect(ask(AiDifficulty.veryEasy.profile, ProposalKind.deal, gift).why, 'this AI makes no deals');
      expect(ask(easy, ProposalKind.deal, gift).yes, isTrue);
      expect(ask(easy, ProposalKind.deal, tradeIronForFood).why, 'this AI only takes simple payments');
      expect(ask(medium, ProposalKind.deal, tradeFoodForIron).yes, isTrue);
      for (final level in [AiDifficulty.mediumEnhanced, AiDifficulty.mediumNext, AiDifficulty.hardRules, AiDifficulty.hard]) {
        expect(level.profile.dealPolicy.offers, isTrue, reason: level.name);
      }
      expect(easy.dealPolicy.offers, isFalse);
    });

    GameState play(GameState s, AiProfile profile, {String me = 'a'}) {
      final session = AgentSession(s, me);
      DiplomacyModule(session, AiMemory(), profile).run();
      return session.state;
    }

    test('it answers an offered deal at the end of the round, by the same sum', () {
      final offered = ok(shortOfFood(world()), Propose('b', 'a', ProposalKind.deal, tradeFoodForIron));
      expect(play(offered, medium).diplomacy.deals, hasLength(1));
      expect(play(offered, AiDifficulty.veryEasy.profile).diplomacy.deals, isEmpty);
    });

    test('a losing AI asks for peace with a tribute; Easy does not', () {
      // a is losing: b has far more soldiers; the war is old enough.
      final s = atWar(world(soldiers: {'a': 2, 'b': 12}), 'a', 'b', since: 5);
      final after = play(s, medium);
      final offer = after.diplomacy.proposals.singleWhere((p) => p.kind == ProposalKind.peace);
      expect((offer.from, offer.to, offer.kind), ('a', 'b', ProposalKind.peace));
      expect(offer.terms!.giveTotal, inInclusiveRange(DealWeights.tributeMin, DealRules.maxPayment));
      expect(play(s, easy).diplomacy.proposals.singleWhere((p) => p.kind == ProposalKind.peace).terms, isNull);
      // Not deep: no terms.
      expect(play(s.copyWith(diplomacyDeep: false), medium).diplomacy.proposals.singleWhere((p) => p.kind == ProposalKind.peace).terms, isNull);
    });

    test('the tribute is a tenth of the largest store, past the old fixed cap too', () {
      var s = atWar(world(soldiers: {'a': 2, 'b': 12}), 'a', 'b', since: 5);
      s = s.updatePlayerResources('a', ResourcesCollection.empty().add(ResourceType.iron, 40000));
      final offer = play(s, medium).diplomacy.proposals.singleWhere((p) => p.kind == ProposalKind.peace);
      expect(offer.terms!.give, {ResourceType.iron: 4000});
      expect(DealRules.check(s, 'a', 'b', ProposalKind.peace, offer.terms!), isNull);
    });

    test('it offers shared sight to an ally and a trade to a friend, not twice', () {
      var s = world(turn: 30);
      // a has plenty of iron and little food.
      s = s.updatePlayerResources('a', s.getPlayerResources('a').subtract(ResourceType.food, 400));
      s = s.copyWith(diplomacy: s.diplomacy.withRelation('a', 'b', const Relation(DiplomaticStatus.alliance, since: 1)));
      s = friends(s).copyWith(diplomacy: s.diplomacy.copyWith(incidents: [
        for (var i = 0; i < 3; i++) Incident(IncidentKind.sharedWar, 'a', 'c', 30),
      ]));
      final first = play(s, medium);
      final offers = first.diplomacy.proposals.where((p) => p.from == 'a' && p.kind == ProposalKind.deal).toList();
      expect(offers.single.to, 'b');
      expect(offers.single.terms!.sight, isTrue);
      // The same round again: it does not repeat itself.
      final again = play(first, medium);
      expect(again.diplomacy.proposals.where((p) => p.from == 'a' && p.to == 'b'), hasLength(1));
      // c is a friend: a trade of a surplus for a need, and always one that passes the rules.
      // (Its pact offers are not what is looked at here.)
      final onlyDeals = first.copyWith(
          turn: 31,
          diplomacy: first.diplomacy.copyWith(proposals: [for (final p in first.diplomacy.proposals) if (p.kind == ProposalKind.deal) p]));
      // (With a pact in place no pact offer takes its turn.)
      final next = play(
          onlyDeals.copyWith(diplomacy: onlyDeals.diplomacy.withRelation('a', 'c', const Relation(DiplomaticStatus.pact, since: 29))),
          medium);
      final toC = next.diplomacy.proposals.where((p) => p.from == 'a' && p.to == 'c' && p.kind == ProposalKind.deal).toList();
      expect(toC, hasLength(1));
      expect(toC.single.terms!.hasTrade, isTrue);
      expect(DealRules.check(first, 'a', 'c', ProposalKind.deal, toC.single.terms!), isNull);
      // Very easy and Easy offer nothing.
      expect(play(s, easy).diplomacy.proposals.where((p) => p.kind == ProposalKind.deal), isEmpty);
    });
  });

  group('land competition', () {
    test('close cities weigh on the opinion, far ones do not', () {
      GameState close(int gap) => world().copyWith(
          buildings: [
            Building.create(BuildingType.cityCenter, pos(0, 100), ownerID: 'a'),
            Building.create(BuildingType.cityCenter, pos(gap, 100), ownerID: 'b'),
          ]);
      List<String> labels(GameState s) => DiplomacyOpinion.of(s, 'a', 'b').factors.map((f) => f.label).toList();
      expect(labels(close(60)), isNot(contains('Cities close together')));
      expect(labels(close(60)), isNot(contains('Crowded land')));
      final near = DiplomacyOpinion.of(close(6), 'a', 'b').factors.firstWhere((f) => f.label == 'Cities close together');
      final nearer = DiplomacyOpinion.of(close(3), 'a', 'b').factors.firstWhere((f) => f.label == 'Cities close together');
      expect(near.value, -DiplomacyOpinion.landCloseMax * (1 - 6 / DiplomacyOpinion.landReference));
      expect(nearer.value, lessThan(near.value));
      expect(labels(close(14)), contains('Crowded land'));
      expect(labels(close(14)), isNot(contains('Cities close together')));
      // Very easy and Easy do not weigh the situation.
      expect(DiplomacyOpinion.of(close(3), 'a', 'b', memory: easy.diplomacyMemory).factors, isEmpty);
    });

    test('the closeness is measured against the game city gap when it is set', () {
      GameState at(int d, int cityGap) => world().copyWith(cityGap: cityGap, buildings: [
            Building.create(BuildingType.cityCenter, pos(0, 100), ownerID: 'a'),
            Building.create(BuildingType.cityCenter, pos(d, 100), ownerID: 'b'),
          ]);
      List<String> labels(GameState s) => DiplomacyOpinion.of(s, 'a', 'b').factors.map((f) => f.label).toList();
      expect(DiplomacyOpinion.referenceGap(at(10, 0)), 12);
      expect(DiplomacyOpinion.referenceGap(at(10, 16)), 16);
      // 14 tiles apart: not close against 12, close against a gap of 16.
      expect(labels(at(14, 0)), isNot(contains('Cities close together')));
      final f = DiplomacyOpinion.of(at(14, 16), 'a', 'b').factors.firstWhere((f) => f.label == 'Cities close together');
      expect(f.value, -DiplomacyOpinion.landCloseMax * (1 - 14 / 16));
    });
  });

  group('what they say', () {
    test('every personality has a sentence for every occasion, and the same one every time', () {
      for (final d in Doctrine.values) {
        for (final o in SayOccasion.values) {
          final text = DiplomacyTexts.say(d, o, 40, 'a');
          expect(text, isNotEmpty, reason: '${d.name} ${o.name}');
          expect(DiplomacyTexts.say(d, o, 40, 'a'), text);
        }
      }
      expect(DiplomacyTexts.say(null, SayOccasion.thanks, 3, 'a'), DiplomacyTexts.say(Doctrine.balanced, SayOccasion.thanks, 3, 'a'));
      expect(DiplomacyTexts.personality(Doctrine.rusher), 'Warlord');
      final seen = {for (var t = 0; t < 10; t++) DiplomacyTexts.say(Doctrine.turtle, SayOccasion.refuse, t, 'b')};
      expect(seen.length, 2);
    });
  });

  group('games', () {
    (GameState, List<int>, int) run(int seed, int turns, {bool deep = true}) {
      TurnOrchestrator.verbose = false;
      GameRng.seed(seed);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 3, distance: StartDistance.near);
      final notifier = c.read(gameStateProvider.notifier);
      final ctl = c.read(gameControllerProvider);
      notifier.setDiplomacyDeep(deep);
      final level = AiDifficulty.medium;
      for (final id in c.read(gameStateProvider).playerManager.playerIds.toList()) {
        notifier.setAiPlayerProfile(id, level.profile);
        notifier.updateState(AiHandicap.applyAtStart(c.read(gameStateProvider), id, level.profile.handicap));
      }
      final sums = <int>[];
      var deals = 0, lastDeals = 0;
      for (var t = 0; t < turns; t++) {
        if (c.read(gameStateProvider).isGameOver) break;
        ctl.endTurn();
        final s = c.read(gameStateProvider);
        sums.add(GameRecorder.checksum(s));
        // Count a deal when it appears (the same one stays a few rounds).
        if (s.diplomacy.deals.length > lastDeals) deals += s.diplomacy.deals.length - lastDeals;
        lastDeals = s.diplomacy.deals.length;
      }
      return (c.read(gameStateProvider), sums, deals);
    }

    test('a deep game with deals is the same game twice', () {
      final a = run(52, 150), b = run(52, 150);
      expect(a.$2, b.$2);
      expect(a.$1.diplomacy.deals, b.$1.diplomacy.deals);
      expect(a.$3, b.$3);
    });

    test('smoke: three Medium players, deep, 150 rounds: deals come about and nothing breaks', () {
      var made = 0;
      for (final seed in [52, 11, 3]) {
        final (end, sums, deals) = run(seed, 150);
        made += deals;
        // ignore: avoid_print
        print('seed $seed: rounds ${sums.length}, deals made $deals, incidents ${end.diplomacy.incidents.length}');
      }
      expect(made, greaterThan(0));
    });

    test('a classic game makes no deals', () {
      final (end, _, deals) = run(52, 150, deep: false);
      expect(deals, 0);
      expect(end.diplomacy.deals, isEmpty);
    });
  });
}
