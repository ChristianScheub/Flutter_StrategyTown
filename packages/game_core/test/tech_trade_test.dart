import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_memory.dart';
import 'package:game_core/src/agents/rule_based/deal_policy.dart';
import 'package:game_core/src/agents/rule_based/diplomacy_module.dart';
import 'package:game_core/src/models/game/player.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

Set<String> upToEra(int era) => {for (final t in TechTree.standard.technologies) if (t.era <= era) t.id};

/// 'h' is a person, 'a', 'b' and 'c' are computer players; everybody has a city and a library, a
/// lot of resources (so that the caps of payments do not matter) and
/// the technologies of the first two eras (the third era is open to them).
GameState world({int turn = 100, Map<String, Set<String>> research = const {}}) {
  final ids = ['h', 'a', 'b', 'c'];
  final rich = ResourcesCollection.initial()
      .add(ResourceType.wood, 500000)
      .add(ResourceType.stone, 500000)
      .add(ResourceType.iron, 500000)
      .add(ResourceType.food, 500000);
  return GameState.empty().copyWith(
    diplomacyDeep: true,
    playerManager: PlayerManager(players: {
      'h': Player.human(id: 'h', name: 'h', resources: rich),
      for (final id in ids.skip(1)) id: Player.ai(id: id, name: id, resources: rich),
    }),
    currentPlayerId: 'h',
    turn: turn,
    buildings: [
      for (var i = 0; i < ids.length; i++) ...[
        Building.create(BuildingType.cityCenter, pos(i * 100, 100), ownerID: ids[i]),
        Building.create(BuildingType.library, pos(i * 100 + 1, 100), ownerID: ids[i]),
      ],
    ],
    units: [
      for (var i = 0; i < ids.length; i++)
        for (var n = 0; n < 5; n++) UnitFactory.createUnit(UnitType.soldierTroop, pos(i * 100 + n, 90), ownerID: ids[i]),
    ],
    research: {
      for (final id in ids) id: PlayerResearch(completed: research[id] ?? upToEra(2)),
    },
  );
}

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

/// [from] proposes [terms] to [to], who accepts.
GameState agreed(GameState s, String from, String to, DealTerms terms) {
  s = ok(s, Propose(from, to, ProposalKind.deal, terms));
  return ok(s, Respond(to, from, true));
}

/// One technology that [a] has and [b] lacks, of era III (open to the one who has era I and II).
const gunpowder = 'gunpowder';
const pay = {ResourceType.wood: 1000};

void main() {
  setUp(() => GameRng.seed(1));
  final medium = AiDifficulty.medium.profile;
  final easy = AiDifficulty.easy.profile;

  group('the terms', () {
    test('they survive JSON and mirror, and an empty deal is empty', () {
      const t = DealTerms(techGet: 'milling', give: {ResourceType.wood: 5});
      expect(DealTerms.fromJson(jsonDecode(jsonEncode(t.toJson())) as Map<String, dynamic>), t);
      expect(t.hasTech, isTrue);
      expect(t.isEmpty, isFalse);
      expect(const DealTerms(techGive: 'milling').isEmpty, isFalse);
      expect(t.mirrored.techGive, 'milling');
      expect(t.mirrored.techGet, isNull);
      expect(t.mirrored.mirrored, t);
      expect(t.lastingPart.hasTech, isFalse);
      // Written only when there is one.
      expect(const DealTerms(give: {ResourceType.wood: 5}).toJson().containsKey('tech'), isFalse);
      final d = Diplomacy(techTransfers: const [TechTransfer(3, 'a', 'b', 'milling')]);
      expect(Diplomacy.fromJson(jsonDecode(jsonEncode(d.toJson())) as Map<String, dynamic>).techTransfers, d.techTransfers);
      expect(const Diplomacy().toJson().containsKey('techTransfers'), isFalse);
    });

    test('the value of a technology grows with its time and its era', () {
      final tree = TechTree.standard;
      final tools = tree.byId('tools')!, gun = tree.byId(gunpowder)!, radar = tree.byId('radar')!;
      expect(EraRules.valueOf(tools), tools.turns * 1 * EraRules.valuePerRoundAndFactor);
      expect(EraRules.valueOf(gun), gun.turns * 20 * EraRules.valuePerRoundAndFactor);
      expect(EraRules.valueOf(radar), radar.turns * 150 * EraRules.valuePerRoundAndFactor);
      expect(EraRules.valueOf(tools), lessThan(EraRules.valueOf(gun)));
      expect(EraRules.valueOf(gun), lessThan(EraRules.valueOf(radar)));
    });
  });

  group('the rules of a technology deal', () {
    final base = world(research: {
      'a': {...upToEra(2), gunpowder},
    });

    test('a person buys a technology a computer player has: it changes hands at once, and the payment too', () {
      final s = agreed(base, 'h', 'a', const DealTerms(techGet: gunpowder, give: pay));
      expect(s.researchOf('h').completed, contains(gunpowder));
      expect(s.researchOf('a').completed, contains(gunpowder));
      expect(base.getPlayerResources('h').getAmount(ResourceType.wood) - s.getPlayerResources('h').getAmount(ResourceType.wood), 1000);
      expect(s.getPlayerResources('a').getAmount(ResourceType.wood) - base.getPlayerResources('a').getAmount(ResourceType.wood), 1000);
      expect(s.diplomacy.techTransfers.single, TechTransfer(100, 'a', 'h', gunpowder));
      expect(s.diplomacy.deals, isEmpty, reason: 'a technology is no running deal');
      // Nothing happens before the answer.
      final offered = ok(base, const Propose('h', 'a', ProposalKind.deal, DealTerms(techGet: gunpowder, give: pay)));
      expect(offered.researchOf('h').completed, isNot(contains(gunpowder)));
    });

    test('selling works the same way round, and the sides count alike (mirrored terms, same result)', () {
      final sold = agreed(base, 'a', 'h', const DealTerms(techGive: gunpowder, get: pay));
      final bought = agreed(base, 'h', 'a', const DealTerms(techGet: gunpowder, give: pay));
      expect(sold.researchOf('h').completed, bought.researchOf('h').completed);
      expect(sold.getPlayerResources('h'), bought.getPlayerResources('h'));
      expect(sold.getPlayerResources('a'), bought.getPlayerResources('a'));
      expect(sold.diplomacy.techTransfers, bought.diplomacy.techTransfers);
      // The check does not care who proposes.
      const t = DealTerms(techGet: gunpowder);
      expect(TechTradeRules.problem(base, 'h', 'a', t), isNull);
      expect(TechTradeRules.problem(base, 'a', 'h', t.mirrored), isNull);
      final known = base.copyWith(research: {...base.research, 'h': PlayerResearch(completed: {...upToEra(2), gunpowder})});
      expect(TechTradeRules.problem(known, 'h', 'a', t)!.rule, TechTradeRule.alreadyKnown);
      expect(TechTradeRules.problem(known, 'a', 'h', t.mirrored)!.rule, TechTradeRule.alreadyKnown);
    });

    test('only what the giver has and the receiver lacks, and one technology per deal', () {
      expect(fails(base, const Propose('h', 'a', ProposalKind.deal, DealTerms(techGet: 'milling', give: pay))), ActionError.techTradeInvalid,
          reason: 'the receiver has it');
      expect(fails(base, const Propose('h', 'a', ProposalKind.deal, DealTerms(techGet: 'flight', give: pay))), ActionError.techTradeInvalid,
          reason: 'the giver lacks it');
      for (final id in ['agi_1', 'agi_2']) {
        final terms = DealTerms(techGet: id, give: pay);
        expect(TechTradeRules.problem(base, 'h', 'a', terms)!.rule, TechTradeRule.notTradable);
        expect(fails(base, Propose('h', 'a', ProposalKind.deal, terms)), ActionError.techTradeInvalid);
      }
      expect(fails(base, const Propose('h', 'a', ProposalKind.deal, DealTerms(techGet: 'nonsense', give: pay))), ActionError.techTradeInvalid);
      expect(fails(base, const Propose('h', 'a', ProposalKind.deal, DealTerms(techGet: gunpowder, techGive: 'milling'))),
          ActionError.techTradeInvalid);
      expect(TechTradeRules.problem(base, 'h', 'a', const DealTerms(techGet: 'milling', techGive: gunpowder))!.rule, TechTradeRule.oneOnly);
      // Another kind of proposal carries none.
      final war = base.copyWith(diplomacy: base.diplomacy.withRelation('h', 'a', const Relation(DiplomaticStatus.war)));
      expect(fails(war, const Propose('h', 'a', ProposalKind.peace, DealTerms(techGet: gunpowder))), ActionError.diplomacyInvalid);
      // The one who gets it needs a library to keep it.
      final noLibrary = base.copyWith(buildings: [for (final b in base.buildings) if (!(b.ownerID == 'h' && b.type == BuildingType.library)) b]);
      expect(TechTradeRules.problem(noLibrary, 'h', 'a', const DealTerms(techGet: gunpowder))!.rule, TechTradeRule.noLibrary);
      // Not while it is under research.
      final busy = base.copyWith(research: {
        ...base.research,
        'h': PlayerResearch(completed: upToEra(2), active: {'u': ActiveResearch(gunpowder, 3)}),
      });
      expect(TechTradeRules.problem(busy, 'h', 'a', const DealTerms(techGet: gunpowder))!.rule, TechTradeRule.alreadyKnown);
    });

    test('only the receiver\'s era or an earlier one', () {
      // Radar is of era V; h stands in era III.
      final far = world(research: {
        'a': {...upToEra(5)},
      });
      expect(EraRules.eraOf(far, 'h'), 3);
      final p = TechTradeRules.problem(far, 'h', 'a', const DealTerms(techGet: 'radar'));
      expect(p!.rule, TechTradeRule.eraTooHigh);
      expect(p.reason, contains('era too high'));
      expect(fails(far, const Propose('h', 'a', ProposalKind.deal, DealTerms(techGet: 'radar', give: pay))), ActionError.techTradeInvalid);
      // Era III is fine, era IV not yet (its key technology and 60% of era III are missing).
      expect(TechTradeRules.problem(far, 'h', 'a', const DealTerms(techGet: gunpowder)), isNull);
      expect(TechTradeRules.problem(far, 'h', 'a', const DealTerms(techGet: 'electricity'))!.rule, TechTradeRule.eraTooHigh);
      // The same era as the receiver's counts.
      final eraIV = far.copyWith(research: {...far.research, 'h': PlayerResearch(completed: upToEra(3))});
      expect(EraRules.eraOf(eraIV, 'h'), 4);
      expect(TechTradeRules.problem(eraIV, 'h', 'a', const DealTerms(techGet: 'combustion')), isNull);
    });

    test('between two computer players one technology in ten rounds for each of them, with a person one in three for the pair', () {
      var s = world(research: {
        'a': {...upToEra(2), gunpowder, 'artillery'},
        'b': upToEra(2),
        'c': upToEra(2),
      });
      s = agreed(s, 'b', 'a', const DealTerms(techGet: gunpowder, give: pay));
      expect(s.researchOf('b').completed, contains(gunpowder));
      // b and a are done for ten rounds, whoever gives or takes.
      const again = DealTerms(techGet: 'artillery', give: pay);
      expect(fails(s, const Propose('b', 'a', ProposalKind.deal, again)), ActionError.techTradeInvalid);
      expect(fails(s, const Propose('c', 'a', ProposalKind.deal, again)), ActionError.techTradeInvalid, reason: 'a has had its one');
      expect(TechTradeRules.problem(s, 'c', 'a', again)!.reason, contains('time window not over yet'));
      expect(TechTradeRules.problem(s, 'c', 'b', const DealTerms(techGet: gunpowder))!.rule, TechTradeRule.window, reason: 'b has had its one');
      expect(TechTradeRules.windowLeft(s, 'a', 'c'), 10);
      // After nine rounds still no, in the tenth yes.
      expect(TechTradeRules.problem(s.copyWith(turn: 109), 'c', 'a', again)!.rule, TechTradeRule.window);
      expect(TechTradeRules.problem(s.copyWith(turn: 110), 'c', 'a', again), isNull);
      // A person is not held by the computer players' ten rounds, but by three with the same partner.
      expect(TechTradeRules.problem(s, 'h', 'a', again), isNull);
      final withPerson = agreed(s, 'h', 'a', again);
      expect(withPerson.researchOf('h').completed, contains('artillery'));
      const noMore = DealTerms(techGet: 'trade', give: pay);
      final s2 = withPerson.copyWith(research: {...withPerson.research, 'a': PlayerResearch(completed: {...upToEra(2), 'trade'})});
      expect(TechTradeRules.problem(s2.copyWith(turn: 102), 'h', 'a', noMore)!.rule, TechTradeRule.window);
      expect(TechTradeRules.problem(s2.copyWith(turn: 103), 'h', 'a', noMore), isNull);
      // And the person's trades with the computer players do not use up the ten rounds of those two.
      final s3 = agreed(world(research: {'a': {...upToEra(2), gunpowder}, 'b': upToEra(2)}), 'h', 'a', const DealTerms(techGet: gunpowder, give: pay));
      expect(TechTradeRules.problem(s3, 'b', 'a', const DealTerms(techGet: gunpowder, give: pay)), isNull);
    });

    test('a technology that was bought cannot be sold on for 20 rounds', () {
      var s = world(research: {'a': {...upToEra(2), gunpowder}, 'b': upToEra(2), 'c': upToEra(2)});
      s = agreed(s, 'h', 'a', const DealTerms(techGet: gunpowder, give: pay));
      // h could sell it to b (h is a person, so only three rounds count)... not yet:
      const sell = DealTerms(techGet: gunpowder, give: pay);
      expect(TechTradeRules.problem(s.copyWith(turn: 110), 'b', 'h', sell)!.rule, TechTradeRule.resale);
      expect(TechTradeRules.problem(s.copyWith(turn: 119), 'b', 'h', sell)!.reason, contains('1 more rounds'));
      expect(TechTradeRules.problem(s.copyWith(turn: 120), 'b', 'h', sell), isNull);
      // The one who sold it may sell it on again at once (it was researched).
      expect(TechTradeRules.problem(s.copyWith(turn: 104), 'c', 'a', sell), isNull);
    });

    test('old records are dropped when a new one is made', () {
      var s = world(research: {'a': {...upToEra(2), gunpowder, 'artillery'}});
      s = agreed(s, 'h', 'a', const DealTerms(techGet: gunpowder, give: pay));
      s = agreed(s.copyWith(turn: 150), 'h', 'a', const DealTerms(techGet: 'artillery', give: pay));
      expect(s.diplomacy.techTransfers.map((t) => t.techId), ['artillery']);
    });

    test('the answer is checked again when it comes (the window may have closed since)', () {
      var s = world(research: {'a': {...upToEra(2), gunpowder, 'artillery'}, 'b': upToEra(2)});
      s = ok(s, const Propose('b', 'a', ProposalKind.deal, DealTerms(techGet: 'artillery', give: pay)));
      // Meanwhile a trade between the same two: c is not involved, so it is b and a again.
      s = s.copyWith(diplomacy: s.diplomacy.copyWith(techTransfers: const [TechTransfer(100, 'a', 'b', gunpowder)]));
      expect(executeCommand(s, const Respond('a', 'b', true)).error, ActionError.techTradeInvalid);
    });
  });

  group('what a computer player makes of it', () {
    final base = world(research: {
      'a': {...upToEra(2), gunpowder},
    });
    DiplomacyAnswer ask(GameState s, DealTerms t, {String ai = 'a', String from = 'h', AiProfile? profile}) =>
        DiplomacyModule.prognosis(s, ai, from, ProposalKind.deal, profile: profile ?? medium, terms: t);
    final value = EraRules.valueOf(TechTree.standard.byId(gunpowder)!);

    test('it sells at a price and says "price too low" below it', () {
      final cheap = ask(base, const DealTerms(techGet: gunpowder, give: {ResourceType.wood: 100}));
      expect(cheap.yes, isFalse);
      expect(cheap.why, contains('price too low'));
      expect(cheap.factors.map((f) => f.label), contains('Technology from them'));
      // About what it wants: 1.5 times the value, paid over a few resources (the cap of a payment is 10% of the store).
      final dear = (value * DealWeights.techSellFactor * 1.1).ceil();
      final each = {ResourceType.wood: dear ~/ 2, ResourceType.stone: dear - dear ~/ 2};
      final yes = ask(base, DealTerms(techGet: gunpowder, give: each));
      expect(yes.yes, isTrue, reason: '${yes.why} ${yes.factors.map((f) => '${f.label} ${f.value}')}');
      // Below the price by a little: no. A no says how much would turn it into a yes.
      final low = (value * DealWeights.techSellFactor * 0.9).floor();
      final no = ask(base, DealTerms(techGet: gunpowder, give: {ResourceType.wood: low ~/ 2, ResourceType.stone: low - low ~/ 2}));
      expect(no.yes, isFalse);
      expect(no.paymentUnits, isNotNull);
    });

    test('it buys for what is above the value of the technology', () {
      final s = world(research: {'a': upToEra(2), 'h': {...upToEra(2), gunpowder}});
      final fair = ask(s, DealTerms(techGive: gunpowder, get: {ResourceType.wood: value ~/ 2}), ai: 'a');
      expect(fair.factors.map((f) => f.label), contains('Technology to them'));
      // Giving it away for nothing is a gift: yes.
      expect(ask(s, const DealTerms(techGive: gunpowder), ai: 'a').yes, isTrue);
    });

    test('vetoes with their reasons: window, already known, era too high', () {
      final withDear = DealTerms(techGet: gunpowder, give: {ResourceType.wood: 40000, ResourceType.stone: 40000});
      final windowed = base.copyWith(
          research: {...base.research, 'b': PlayerResearch(completed: upToEra(2))},
          diplomacy: base.diplomacy.copyWith(techTransfers: const [TechTransfer(95, 'a', 'c', 'artillery')]));
      // a and c are computer players; a had its one five rounds ago. b asks.
      final w = ask(windowed, withDear, from: 'b');
      expect(w.yes, isFalse);
      expect(w.why, contains('time window not over yet'));
      expect(w.vetoes, isNotEmpty);
      // The person is not held by that window.
      expect(ask(windowed, withDear).yes, isTrue);
      final known = base.copyWith(research: {...base.research, 'h': PlayerResearch(completed: {...upToEra(2), gunpowder})});
      expect(ask(known, withDear).why, contains('already known'));
      final high = world(research: {'a': upToEra(5)});
      expect(ask(high, const DealTerms(techGet: 'radar', give: {ResourceType.wood: 1})).why, contains('era too high'));
    });

    test('easy computer players do not trade technologies at all', () {
      final a = ask(base, const DealTerms(techGet: gunpowder, give: {ResourceType.wood: 100000}), profile: easy);
      expect(a.yes, isFalse);
      expect(a.why, 'this computer player does not trade technologies');
    });

    /// With pacts in place, so that no pact offer takes the turn of a deal offer.
    GameState pacts(GameState s) {
      var d = s.diplomacy;
      for (final x in ['a', 'b', 'c', 'h']) {
        for (final y in ['a', 'b', 'c', 'h']) {
          if (x.compareTo(y) < 0) d = d.withRelation(x, y, const Relation(DiplomaticStatus.pact, since: 90));
        }
      }
      return s.copyWith(diplomacy: d);
    }

    GameState play(GameState s, {String me = 'a', AiMemory? mem}) {
      final session = AgentSession(s, me);
      DiplomacyModule(session, mem ?? AiMemory(), medium).run();
      return session.state;
    }

    test('it offers to buy a technology it sees another player has, at a price it would take itself, and not twice', () {
      var s = pacts(world(research: {'a': upToEra(2), 'b': {...upToEra(2), gunpowder}, 'c': upToEra(2)}));
      final mem = AiMemory();
      final after = play(s, mem: mem);
      final offers = after.diplomacy.proposals.where((p) => p.from == 'a' && p.terms?.hasTech == true).toList();
      expect(offers, hasLength(1));
      expect(offers.single.to, 'b');
      expect(offers.single.terms!.techGet, gunpowder);
      expect(offers.single.terms!.giveTotal, (gunValue() * DealWeights.techBuyPrice).ceil());
      expect(DealRules.check(s, 'a', 'b', ProposalKind.deal, offers.single.terms!), isNull);
      // The offer is answered by the other computer player by the same sum: b wants 1.5 times, gets 1.6.
      final answer = ask(s, offers.single.terms!, ai: 'b', from: 'a');
      expect(answer.yes, isTrue, reason: '${answer.why} ${answer.factors.map((f) => '${f.label} ${f.value}')}');
      // The same round again: no second offer; and after a no, not before the cooldown is over.
      expect(play(after).diplomacy.proposals.where((p) => p.from == 'a' && p.terms?.hasTech == true), hasLength(1));
      final refused = ok(after, const Respond('b', 'a', false));
      final later = play(refused.copyWith(turn: refused.turn + 5), mem: mem);
      expect(later.diplomacy.proposals.where((p) => p.from == 'a' && p.terms?.hasTech == true), isEmpty);
      // After a no the wait is twice as long.
      final soon = play(refused.copyWith(turn: refused.turn + DealWeights.techOfferEvery), mem: mem);
      expect(soon.diplomacy.proposals.where((p) => p.from == 'a' && p.terms?.hasTech == true), isEmpty);
      final muchLater = play(refused.copyWith(turn: refused.turn + 2 * DealWeights.techOfferEvery), mem: mem);
      expect(muchLater.diplomacy.proposals.where((p) => p.from == 'a' && p.terms?.hasTech == true), hasLength(1));
    });

    test('computer players do not trade among themselves more than once in ten rounds', () {
      var s = pacts(world(research: {'a': upToEra(2), 'b': {...upToEra(2), gunpowder, 'artillery'}, 'c': upToEra(2)}));
      final offered = play(s);
      final proposal = offered.diplomacy.proposals.firstWhere((p) => p.from == 'a' && p.terms?.hasTech == true);
      s = ok(offered.copyWith(turn: s.turn), Respond('b', 'a', true));
      expect(s.researchOf('a').completed, contains(proposal.terms!.techGet));
      // For the next ten rounds a and b are done: nothing more is offered, whoever has what.
      final mem = AiMemory();
      final during = play(s.copyWith(turn: 109), mem: mem);
      expect(during.diplomacy.proposals.where((p) => p.from == 'a' && p.terms?.hasTech == true), isEmpty);
      // In the tenth round it may buy the other technology.
      final after = play(s.copyWith(turn: 110), mem: mem);
      expect(after.diplomacy.proposals.where((p) => p.from == 'a' && p.terms?.hasTech == true), hasLength(1));
    });

    test('it makes no offers in a classic game, and none before its time', () {
      final classic = world(research: {'a': upToEra(2), 'b': {...upToEra(2), gunpowder}}).copyWith(diplomacyDeep: false);
      expect(play(classic).diplomacy.proposals.where((p) => p.terms?.hasTech == true), isEmpty);
      final early = world(turn: 12, research: {'a': upToEra(2), 'b': {...upToEra(2), gunpowder}});
      expect(play(early).diplomacy.proposals.where((p) => p.terms?.hasTech == true), isEmpty);
    });
  });
}

int gunValue() => EraRules.valueOf(TechTree.standard.byId('gunpowder')!);
