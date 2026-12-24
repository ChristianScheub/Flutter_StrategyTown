import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_memory.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/agents/rule_based/capital_module.dart';
import 'package:game_core/src/agents/rule_based/diplomacy_module.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:game_core/src/models/game/scenario_state.dart';
import 'package:game_core/src/models/game/objective_state.dart';
import 'package:game_core/src/services/game/turn_service.dart';
import 'package:test/test.dart';

/// The capital rule (docs/concept/capital): countdown, escape, allies, the
/// passing of a realm, price and what is not allowed meanwhile.
Position pos(int x, int y) => Position(x: x, y: y);

const me = 'player', foe = 'ai_player', third = 'ai_2', friend = 'ai_3';

GameState world({required List<Building> buildings, List<Unit> units = const [], Map<String, String> capitals = const {}, int turn = 20}) {
  var map = TileMap(seed: 1);
  for (var x = -30; x <= 30; x++) {
    for (var y = -15; y <= 15; y++) {
      final p = pos(x, y);
      map = map.withTile(Tile(position: p, type: TileType.grass, hasBuilding: buildings.any((b) => b.position == p)));
    }
  }
  var players = PlayerManager.withDefaultPlayersAndAI();
  players = players.addAIPlayer(name: 'Third', id: third).addAIPlayer(name: 'Friend', id: friend);
  var s = GameState.empty().withEveryoneAtWar().copyWith(
        map: map,
        units: units,
        buildings: buildings,
        playerManager: players,
        currentPlayerId: me,
        capitals: capitals,
        turn: turn,
      );
  for (final id in [me, foe, third, friend]) {
    var res = ResourcesCollection.empty();
    for (final t in ResourceType.values) {
      res = res.add(t, 1000);
    }
    s = s.updatePlayerResources(id, res);
  }
  return s;
}

Building city(int x, int y, {required String owner, int level = 1}) =>
    Building.create(BuildingType.cityCenter, pos(x, y), ownerID: owner).copyWith(level: level);

Unit soldier(int x, int y, {required String owner}) =>
    UnitFactory.createUnit(UnitType.soldierTroop, pos(x, y), ownerID: owner);

/// Four players, each with a capital and a second city, and a soldier each.
GameState four() {
  final capitals = {
    me: city(0, 0, owner: me, level: 4),
    foe: city(20, 0, owner: foe, level: 3),
    third: city(-20, 0, owner: third),
    friend: city(0, 12, owner: friend),
  };
  final others = [city(8, 0, owner: me), city(28, 0, owner: foe), city(-28, 0, owner: third), city(8, 12, owner: friend)];
  return world(
    buildings: [...capitals.values, ...others],
    units: [soldier(1, 3, owner: me), soldier(19, 3, owner: foe), soldier(-19, 3, owner: third), soldier(1, 10, owner: friend)],
    capitals: {for (final e in capitals.entries) e.key: e.value.id},
  );
}

Building at(GameState s, int x, int y) => s.buildings.firstWhere((b) => b.position == pos(x, y));

GameState take(GameState s, int x, int y, String taker) => CombatRules.captureBuilding(s, at(s, x, y), taker);

/// The end of [n] rounds, with no computer players.
GameState rounds(GameState s, int n) {
  for (var i = 0; i < n; i++) {
    s = TurnService.finishRound(s);
  }
  return s;
}

int stock(GameState s, String id, [ResourceType t = ResourceType.wood]) => s.getPlayerResources(id).getAmount(t);

GameState allied(GameState s, String a, String b) => s.copyWith(
    diplomacy: s.diplomacy.withRelation(a, b, Relation(DiplomaticStatus.alliance, since: s.turn)));

void main() {
  setUp(() => GameRng.seed(1));

  group('a capital from the start', () {
    test('the first city a player founds is its capital, a later one is not', () {
      var s = world(buildings: []);
      final a = UnitFactory.createUnit(UnitType.settler, pos(0, 0), ownerID: me);
      final b = UnitFactory.createUnit(UnitType.settler, pos(12, 0), ownerID: me);
      s = s.copyWith(units: [a, b]);
      s = BuildRules.foundCity(s, me, a.id).state;
      final first = at(s, 0, 0);
      expect(s.capitals[me], first.id);
      s = BuildRules.foundCity(s, me, b.id).state;
      expect(s.capitals[me], first.id);
    });

    test('the first city taken is the capital of a player that founded none', () {
      var s = world(buildings: [city(0, 0, owner: foe), city(10, 0, owner: foe)], capitals: {});
      s = s.copyWith(capitals: {foe: at(s, 10, 0).id});
      s = take(s, 0, 0, me);
      expect(s.capitals[me], at(s, 0, 0).id);
      expect(s.capitalClaims, isEmpty);
    });

    test('the end of a round gives a player with a city its capital', () {
      var s = world(buildings: [city(0, 0, owner: me), city(20, 0, owner: foe)]);
      s = rounds(s, 1);
      expect(s.capitals[me], at(s, 0, 0).id);
      expect(s.capitals[foe], at(s, 20, 0).id);
    });
  });

  group('the countdown', () {
    test('starts when a capital is taken, not when another city is', () {
      var s = four();
      final other = take(s, 8, 0, foe);
      expect(other.capitalClaims, isEmpty);
      expect(other.capitals[me], at(s, 0, 0).id);
      s = take(s, 0, 0, foe);
      final claim = s.capitalClaims.single;
      expect(claim.loser, me);
      expect(claim.holder, foe);
      expect(claim.lastRound, 20 + 15);
      expect(CapitalRules.roundsLeft(s, claim), 16, reason: 'the round of the capture and 15 more');
      expect(s.capitals[me], isNull);
      expect(s.capitalsLost[me], 1);
      expect(s.events.capitalNews.single.kind, CapitalNewsKind.taken);
    });

    test('runs out: cities, buildings and stores pass to the holder, the soldiers vanish', () {
      var s = take(four(), 0, 0, foe);
      s = s.copyWith(buildings: [...s.buildings, Building.create(BuildingType.barracks, pos(4, 5), ownerID: me)]);
      s = rounds(s, 15);
      expect(s.turn, 35);
      expect(s.capitalClaims, hasLength(1), reason: 'the last round is still to be played');
      expect(s.isEliminated(me), isFalse);
      final mine = stock(s, me), theirs = stock(s, foe);
      s = rounds(s, 1);
      expect(s.capitalClaims, isEmpty);
      expect(s.buildings.where((b) => b.ownerID == me), isEmpty);
      expect(s.units.where((u) => u.ownerID == me), isEmpty);
      expect(at(s, 8, 0).ownerID, foe);
      expect(at(s, 4, 5).ownerID, foe);
      expect(stock(s, me), 0);
      expect(stock(s, foe), greaterThanOrEqualTo(theirs + mine));
      expect(s.isEliminated(me), isTrue);
      expect(s.events.capitalNews.last.kind, CapitalNewsKind.fell);
    });

    test('ends when the loser takes the city back', () {
      var s = take(four(), 0, 0, foe);
      s = take(s, 0, 0, me);
      expect(s.capitalClaims, isEmpty);
      expect(s.capitals[me], at(s, 0, 0).id);
      expect(s.capitalsLost[me], 1, reason: 'every capture counts');
      s = rounds(s, 20);
      expect(s.isEliminated(me), isFalse);
      expect(at(s, 8, 0).ownerID, me);
    });

    test('ends when the loser names another capital and pays, without waiting', () {
      var s = take(four(), 0, 0, foe).copyWith(capitalMoved: {me: 19});
      final next = at(s, 8, 0);
      final wood = stock(s, me), iron = stock(s, me, ResourceType.iron), food = stock(s, me, ResourceType.food);
      expect(BuildRules.moveCapitalError(s, me, next.id), isNull, reason: 'no pause after a capture');
      s = BuildRules.moveCapital(s, me, next.id).state;
      expect(s.capitalClaims, isEmpty);
      expect(s.capitals[me], next.id);
      expect(stock(s, me), wood - 500);
      expect(stock(s, me, ResourceType.iron), iron - 500);
      expect(stock(s, me, ResourceType.food), food, reason: 'food is not part of the price');
      expect(s.events.capitalNews.last.kind, CapitalNewsKind.moved);
    });

    test('a new holder has five rounds to keep it, the end never moves earlier', () {
      final start = take(four(), 0, 0, foe); // ends after round 35
      final early = take(start.copyWith(turn: 23), 0, 0, third);
      expect(early.capitalClaims.single.holder, third);
      expect(early.capitalClaims.single.lastRound, 35);
      final late = take(start.copyWith(turn: 34), 0, 0, third);
      expect(late.capitalClaims.single.lastRound, 39);
      final again = take(late.copyWith(turn: 38), 0, 0, foe);
      expect(again.capitalClaims.single.lastRound, 43);
    });

    test('an ally that takes it gives it back, with the buildings around it', () {
      var s = take(four(), 0, 0, foe);
      s = s.copyWith(buildings: [...s.buildings, Building.create(BuildingType.farm, pos(1, 0), ownerID: foe)]);
      s = allied(s, me, friend);
      s = take(s, 0, 0, friend);
      expect(s.capitalClaims, isEmpty);
      expect(at(s, 0, 0).ownerID, me);
      expect(at(s, 1, 0).ownerID, me);
      expect(s.capitals[me], at(s, 0, 0).id);
      expect(s.events.capitalNews.last.kind, CapitalNewsKind.regained);
    });

    test('a loser with nothing left is out at once, unless an ally could take the city back', () {
      GameState alone() {
        var s = four();
        s = s.copyWith(
            buildings: s.buildings.where((b) => b.position != pos(8, 0)).toList(),
            units: s.units.where((u) => u.ownerID != me).toList());
        return take(s, 0, 0, foe);
      }

      var s = alone();
      expect(s.isEliminated(me), isTrue);
      s = rounds(s, 1);
      expect(s.capitalClaims, isEmpty);
      expect(at(s, 0, 0).ownerID, foe);
      expect(stock(s, me), 0);

      var helped = allied(alone(), me, friend);
      expect(helped.isEliminated(me), isFalse);
      helped = rounds(helped, 5);
      expect(helped.capitalClaims, hasLength(1));
      helped = rounds(helped, 11);
      expect(helped.capitalClaims, isEmpty);
      expect(helped.isEliminated(me), isTrue);
    });

    test('a loser without city and settler stays until the countdown ends', () {
      var s = four();
      s = s.copyWith(buildings: s.buildings.where((b) => b.position != pos(8, 0)).toList());
      s = take(s, 0, 0, foe);
      s = rounds(s.copyWith(turn: 20), 1);
      expect(s.roundsToTakeCity(me), 15);
      // The new holder moves the end out, and the homeless count with it.
      s = take(s.copyWith(turn: 34), 0, 0, third);
      expect(s.capitalClaims.single.lastRound, 39);
      s = rounds(s, 4);
      expect(s.turn, 38);
      expect(s.isEliminated(me), isFalse);
      s = rounds(s, 2);
      expect(s.isEliminated(me), isTrue);
      expect(s.buildings.where((b) => b.ownerID == me), isEmpty);
    });

    test('two countdowns of the same round are settled in the order of the captures', () {
      // The third player takes mine after I took its capital: mine was captured second.
      var s = four();
      s = take(s, -20, 0, me);
      s = take(s, 0, 0, third);
      expect([for (final c in s.capitalClaims) c.loser], [third, me]);
      s = rounds(s, 16);
      expect(s.isEliminated(third), isTrue, reason: 'the older countdown is settled first');
      expect(s.isEliminated(me), isFalse);
      expect(at(s, 0, 0).ownerID, me, reason: 'the realm of the third player brought my capital home');
      expect(s.capitals[me], at(s, 0, 0).id);
      expect(s.capitalClaims, isEmpty);
    });

    test('a realm that passes on brings a held capital to a new holder, who needs five rounds', () {
      var s = take(four(), 20, 0, third); // third holds foe's, ends after round 35
      s = take(s.copyWith(turn: 22), 0, 0, foe); // foe holds mine, ends after round 37
      s = rounds(s, 14);
      expect(s.turn, 36);
      expect(s.isEliminated(foe), isTrue);
      final mine = s.capitalClaims.single;
      expect((mine.loser, mine.holder, mine.lastRound), (me, third, 40), reason: 'five rounds from round 35 on');
      s = rounds(s, 4);
      expect(s.isEliminated(me), isFalse);
      s = rounds(s, 1);
      expect(s.isEliminated(me), isTrue);
      expect(at(s, 8, 0).ownerID, third);
    });

    test('running trades of the loser end with the capture, without counting as broken', () {
      var s = four().copyWith(diplomacy: const Diplomacy());
      const terms = DealTerms(
          tradeGive: ResourceType.wood, tradeGet: ResourceType.stone, tradeGiveAmount: 20, tradeGetAmount: 20, rounds: 30);
      s = DealRules.accept(s, Proposal(me, third, ProposalKind.deal, s.turn, terms)).state;
      expect(s.diplomacy.deals, hasLength(1));
      s = take(s, 0, 0, foe);
      expect(s.diplomacy.deals, isEmpty);
      expect(s.diplomacy.incidents.where((i) => i.kind == IncidentKind.dealEnded), isEmpty);
    });

    test('a realm that passes to an ally of the loser brings the capital home', () {
      var s = four();
      s = take(s, 20, 0, third); // third holds foe's capital (older)
      s = take(s, 0, 0, foe); // foe holds mine
      s = allied(s, me, third);
      s = rounds(s, 16);
      expect(s.isEliminated(foe), isTrue);
      expect(at(s, 0, 0).ownerID, me);
      expect(s.capitals[me], at(s, 0, 0).id);
      expect(s.capitalClaims, isEmpty);
      expect(s.isEliminated(me), isFalse);
    });
  });

  group('the price', () {
    test('follows the era and doubles from the second lost capital on', () {
      final s = four();
      expect(CapitalRules.moveCost(s, me)[ResourceType.stone], 500);
      expect(CapitalRules.moveCost(s.copyWith(capitalsLost: {me: 1}), me)[ResourceType.stone], 500);
      expect(CapitalRules.moveCost(s.copyWith(capitalsLost: {me: 2}), me)[ResourceType.stone], 1000);
      expect(CapitalRules.moveCost(s.copyWith(capitalsLost: {me: 3}), me)[ResourceType.stone], 2000);
      for (final (era, price) in [(2, 4000), (3, 15000), (4, 30000), (5, 60000), (6, 400000)]) {
        expect(CapitalRules.moveCost(s.copyWith(capitalEra: {me: era}), me), {
          ResourceType.wood: price,
          ResourceType.stone: price,
          ResourceType.iron: price,
        });
      }
    });
  });

  group('not allowed', () {
    test('tearing down a capital, or anything while the own one is taken', () {
      var s = four();
      final architect = UnitFactory.createUnit(UnitType.architect, pos(0, 0), ownerID: me);
      s = s.copyWith(units: [...s.units, architect]);
      expect(BuildRules.demolish(s, me, architect.id).error, ActionError.capitalStands);
      final taken = take(s, 0, 0, foe);
      final other = UnitFactory.createUnit(UnitType.architect, pos(8, 0), ownerID: me);
      expect(BuildRules.demolish(taken.copyWith(units: [other]), me, other.id).error, ActionError.capitalClaim);
      final holder = UnitFactory.createUnit(UnitType.architect, pos(0, 0), ownerID: foe);
      expect(BuildRules.demolish(taken.copyWith(units: [holder]), foe, holder.id).error, ActionError.capitalStands);
    });

    test('the holder naming the old capital its own, and an alliance with the holder', () {
      final s = take(four(), 0, 0, foe);
      expect(BuildRules.moveCapitalError(s, foe, at(s, 0, 0).id), ActionError.capitalClaim);
      final peace = s.copyWith(diplomacy: const Diplomacy());
      expect(DiplomacyRules.propose(peace, me, foe, ProposalKind.alliance).error, ActionError.capitalClaim);
      expect(DiplomacyRules.propose(peace, me, third, ProposalKind.alliance).ok, isTrue);
    });

    test('a lost capital is not replaced by growing a city', () {
      var s = take(four(), 0, 0, foe);
      final other = at(s, 8, 0);
      s = s.copyWith(buildings: [
        for (final b in s.buildings) b.id == other.id ? b.copyWith(level: 7) : b,
        for (var i = 9; i <= 12; i++) Building.create(BuildingType.housing, pos(i, 0), ownerID: me).copyWith(level: 3),
      ]);
      expect(BuildRules.upgradeBuilding(s, me, other.id).error, ActionError.capitalTaken);
    });

    test('giving resources away while the own capital is taken', () {
      final s = take(four(), 0, 0, foe).copyWith(diplomacy: const Diplomacy());
      final gift = DealRules.check(s, me, third, ProposalKind.deal, const DealTerms(give: {ResourceType.wood: 100}));
      expect(gift, ActionError.capitalClaim);
      final asked = DealRules.check(s, third, me, ProposalKind.deal, const DealTerms(get: {ResourceType.wood: 100}));
      expect(asked, ActionError.capitalClaim);
      final taking = DealRules.check(s, me, third, ProposalKind.deal, const DealTerms(get: {ResourceType.wood: 100}));
      expect(taking, isNull);
    });
  });

  test('the countdown, the losses and the era are saved with the game', () {
    var s = take(four(), 0, 0, foe).copyWith(capitalEra: {me: 3});
    final loaded = GameState.fromJson(s.toJson());
    expect(loaded.capitalClaims, s.capitalClaims);
    expect(loaded.capitalsLost, s.capitalsLost);
    expect(loaded.capitalEra, s.capitalEra);
    expect(loaded.events.capitalNews, s.events.capitalNews);
  });

  test('a mission keeps the old rules', () {
    final s = four().copyWith(
        scenario: const ScenarioState(id: 'mission', objectives: ObjectiveState(side: me, stage: 'one')));
    expect(CapitalRules.applies(s), isFalse);
    expect(CapitalRules.moveCost(s, me), CityArea.moveCapitalCost);
    final taken = take(s, 0, 0, foe);
    expect(taken.capitalClaims, isEmpty);
    expect(taken.capitalsLost, isEmpty);
  });

  group('ways around the rule', () {
    test('an ally with no capital that wins one back does not take it for its own', () {
      var s = take(four(), 0, 0, foe);
      // The ally never had a city.
      s = s.copyWith(
          buildings: s.buildings.where((b) => b.ownerID != friend).toList(), capitals: {...s.capitals}..remove(friend));
      s = allied(s, me, friend);
      s = take(s, 0, 0, friend);
      expect(at(s, 0, 0).ownerID, me);
      expect(s.capitals[friend], isNull);
      s = s.copyWith(buildings: [...s.buildings, city(0, -12, owner: friend)]);
      s = rounds(s, 1);
      expect(s.capitals[friend], at(s, 0, -12).id);
    });

    test('an offer made before the capture cannot give resources away after it', () {
      final peace = four().copyWith(diplomacy: const Diplomacy());
      for (final terms in const [
        DealTerms(give: {ResourceType.wood: 300}),
        DealTerms(
            tradeGive: ResourceType.wood,
            tradeGet: ResourceType.stone,
            tradeGiveAmount: 20,
            tradeGetAmount: 20,
            rounds: 30),
      ]) {
        final offer = Proposal(me, third, ProposalKind.deal, peace.turn, terms);
        expect(DealRules.accept(peace, offer).ok, isTrue, reason: 'fine before the capture');
        final answer = DealRules.accept(take(peace, 0, 0, foe).copyWith(diplomacy: const Diplomacy()), offer);
        expect(answer.error, ActionError.capitalClaim);
      }
    });

    test('the old capital of another does not grow into the holder\'s', () {
      var s = take(four(), 0, 0, foe);
      final old = at(s, 0, 0);
      s = s.copyWith(
          capitals: {...s.capitals}..remove(foe),
          buildings: [
            for (final b in s.buildings) b.id == old.id ? b.copyWith(level: 7) : b,
            for (var i = 1; i <= 4; i++) Building.create(BuildingType.housing, pos(i, 0), ownerID: foe).copyWith(level: 3),
          ]);
      expect(BuildRules.upgradeBuilding(s, foe, old.id).error, ActionError.capitalClaim);
    });

    test('the holder is told when the loser names another capital, or an ally brings the old one home', () {
      final s = take(four(), 0, 0, foe);
      final moved = BuildRules.moveCapital(s, me, at(s, 8, 0).id).state.events.capitalNews.last;
      expect((moved.kind, moved.holder), (CapitalNewsKind.moved, foe));
      final back = take(allied(s, me, friend), 0, 0, friend).events.capitalNews.last;
      expect((back.kind, back.holder, back.former), (CapitalNewsKind.regained, friend, foe));
      final on = take(s, 0, 0, third).events.capitalNews.last;
      expect((on.kind, on.holder, on.former), (CapitalNewsKind.passedOn, third, foe));
      expect(CapitalNews.fromJson(on.toJson()), on);
    });
  });

  group('the computer player', () {
    /// The computer player `foe` without its capital, which `player` holds.
    GameState lost() => take(four(), 20, 0, me);

    GameState broke(GameState s) =>
        s.updatePlayerResources(foe, ResourcesCollection.empty().add(ResourceType.food, 500));

    test('names another city its capital as soon as it can pay', () {
      final session = AgentSession(lost().copyWith(currentPlayerId: foe), foe);
      CapitalModule(session).run();
      expect(session.state.capitalClaims, isEmpty);
      expect(session.state.capitals[foe], at(session.state, 28, 0).id);
    });

    test('passes over an old capital it holds, however safe it looks', () {
      // Each holds the other's capital; the one foe holds is far from every fighter and the biggest.
      var s = take(lost(), 0, 0, foe);
      s = s.copyWith(
          units: [soldier(26, 3, owner: me)], // by its own city, far from the old capital of the other
          buildings: [for (final b in s.buildings) b.position == pos(0, 0) ? b.copyWith(level: 7) : b],
          currentPlayerId: foe);
      final session = AgentSession(s, foe);
      CapitalModule(session).run();
      expect(session.state.capitals[foe], at(session.state, 28, 0).id);
      expect(session.state.capitalClaims.map((c) => c.loser), [me]);
    });

    test('holds the price back while it can pay, or its income brings it in time', () {
      expect(CapitalRules.reserve(lost(), foe)[ResourceType.wood], 500);
      expect(CapitalRules.reserve(broke(lost()), foe), isEmpty, reason: 'no income to speak of');
      expect(CapitalRules.reserve(lost(), me), isEmpty);
      // A little short of the price: nothing comes in without workshops, with them it does.
      var short = ResourcesCollection.empty();
      for (final t in [ResourceType.wood, ResourceType.stone, ResourceType.iron]) {
        short = short.add(t, 480);
      }
      final idle = lost().updatePlayerResources(foe, short);
      expect(CapitalRules.reserve(idle, foe), isEmpty);
      final working = idle.copyWith(buildings: [
        ...idle.buildings,
        Building.create(BuildingType.lumberCamp, pos(28, 3), ownerID: foe),
        Building.create(BuildingType.mine, pos(28, 4), ownerID: foe),
      ]);
      expect(working.getPlayerResources(foe).hasEnoughMultiple(CapitalRules.moveCost(working, foe)), isFalse);
      expect(CapitalRules.reserve(working, foe)[ResourceType.iron], 500);
    });

    test('holds nothing back with no city to name and no settler to found one', () {
      final s = lost().copyWith(buildings: lost().buildings.where((b) => b.position != pos(28, 0)).toList());
      expect(CapitalRules.reserve(s, foe), isEmpty);
      final settler = UnitFactory.createUnit(UnitType.settler, pos(27, 0), ownerID: foe);
      expect(CapitalRules.reserve(s.copyWith(units: [...s.units, settler]), foe), isNotEmpty);
    });

    test('fights the holder when it cannot pay, and makes no peace with them', () {
      final s = broke(lost()).copyWith(diplomacy: const Diplomacy(), currentPlayerId: foe);
      final session = AgentSession(s, foe);
      DiplomacyModule(session, AiMemory(), AiDifficulty.medium.profile).run();
      expect(DiplomacyRules.atWar(session.state, foe, me), isTrue);
      final asked = DiplomacyModule.prognosis(session.state.copyWith(turn: 40), foe, me, ProposalKind.peace,
          profile: AiDifficulty.medium.profile, memory: AiMemory());
      expect(asked.yes, isFalse);
      expect(asked.why, 'you hold their capital');
    });

    /// [s] with [n] more soldiers for [owner] from (x, y) on.
    GameState armed(GameState s, String owner, int n, int x, int y) =>
        s.copyWith(units: [...s.units, for (var i = 0; i < n; i++) soldier(x + i % 6, y + i ~/ 6, owner: owner)]);

    String? targetOf(GameState s) =>
        AiPlan.decide(AiView(s, me, planning: true), AiMemory(), AiDifficulty.hardRules.profile).targetOwner;

    test('its plan marches on the holder while they are at war, however well defended', () {
      var s = armed(four(), me, 12, 2, 5);
      s = s.copyWith(buildings: [
        ...s.buildings,
        for (var i = 0; i < 6; i++) Building.create(BuildingType.defensiveTower, pos(19 + i, 1), ownerID: foe),
      ]);
      expect(targetOf(s), isNot(foe), reason: 'without a countdown a weaker neighbour is the target');
      expect(targetOf(take(s, 0, 0, foe)), foe);
    });

    test('a holder across the water is left while another enemy can be walked to', () {
      // My capital lies across the water, next to the cities of the holder; an island of a world, so that the way is known.
      final capital = city(20, -8, owner: me, level: 4);
      var s = world(
        buildings: [city(0, 0, owner: me), city(8, 0, owner: me), capital, city(24, 0, owner: foe), city(-20, 0, owner: third)],
        capitals: {me: capital.id},
      );
      var map = s.map;
      for (var x = -31; x <= 31; x++) {
        for (var y = -16; y <= 16; y++) {
          if (x == 14 || x.abs() == 31 || y.abs() == 16) map = map.withTile(Tile(position: pos(x, y), type: TileType.water));
        }
      }
      s = take(armed(s.copyWith(map: map), me, 12, 2, 5), 20, -8, foe);
      expect(s.capitalClaims.single.holder, foe);
      expect(targetOf(s), third);
    });

    test('an enemy capital counts as nearer than it is', () {
      final s = four();
      final far = at(s, 28, 0);
      final named = s.copyWith(capitals: {...s.capitals, foe: far.id});
      final plain = s.copyWith(capitals: {...s.capitals}..remove(foe));
      Position? goal(GameState g) => AiPlan.campaignTargetOf(AiView(g, me, planning: true), foe);
      expect(goal(plain), pos(20, 0));
      expect(goal(named), far.position);
    });

    test('goes for the taken capital before any nearer city', () {
      final s = take(four(), 0, 0, foe);
      final view = AiView(s, me);
      expect(view.attackTargetOf(foe, pos(28, 0)), at(s, 0, 0).position);
    });
  });
}
