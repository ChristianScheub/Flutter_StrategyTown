import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

/// Players a (the AI), b, c, d, each with a city and some soldiers.
GameState world({Map<String, int> soldiers = const {}, int turn = 30}) {
  final ids = ['a', 'b', 'c', 'd'];
  return GameState.empty().copyWith(
    playerManager: PlayerManager(players: {
      for (final id in ids) id: Player.ai(id: id, name: id, resources: ResourcesCollection.initial()),
    }),
    currentPlayerId: 'a',
    turn: turn,
    buildings: [
      for (var i = 0; i < ids.length; i++)
        Building.create(BuildingType.cityCenter, pos(i * 100, 100), ownerID: ids[i]),
    ],
    units: [
      for (var i = 0; i < ids.length; i++)
        for (var n = 0; n < (soldiers[ids[i]] ?? 5); n++)
          UnitFactory.createUnit(UnitType.soldierTroop, pos(i * 100 + n, 90), ownerID: ids[i]),
    ],
  );
}

GameState step(GameState s, GameCommand c) {
  final r = executeCommand(s, c);
  expect(r.ok, isTrue, reason: '${c.type}: ${r.error}');
  return r.state;
}

GameState play(GameState s, AiProfile profile) {
  final session = AgentSession(s, 'a');
  DiplomacyModule(session, AiMemory(), profile).run();
  return session.state;
}

final basic = AiDifficulty.veryEasy.profile;
final full = AiDifficulty.easy.profile;
final smart = AiDifficulty.medium.profile;

void main() {
  setUp(() => GameRng.seed(1));

  group('the war target of the planning pass', () {
    /// One turn of the diplomacy of `a` in round [turn]; returns the round its kept target is from.
    int? madeIn(AiMemory mem, int turn, {bool fog = false}) {
      final session = AgentSession(world(soldiers: {'a': 20}, turn: turn).copyWith(fogOfWar: fog), 'a');
      DiplomacyModule(session, mem, smart).run();
      return mem.warPlanTurn;
    }

    test('is worked out in every fourth round and goes on through the three after, no further', () {
      final mem = AiMemory();
      expect(madeIn(mem, 40), 40);
      expect(madeIn(mem, 41), 40);
      expect(madeIn(mem, 43), 40);
      expect(madeIn(mem, 44), 44);
      expect(madeIn(mem, 49), 49);
    });

    test('under fog of war it is worked out in an even round and goes on into the odd one after, no further', () {
      final mem = AiMemory();
      expect(madeIn(mem, 40, fog: true), 40);
      expect(madeIn(mem, 41, fog: true), 40);
      expect(madeIn(mem, 42, fog: true), 42);
      expect(madeIn(mem, 45, fog: true), 45);
    });

    test('a question of the player leaves what the AI keeps as it was', () {
      final mem = AiMemory();
      DiplomacyModule.prognosis(world(soldiers: {'a': 20}, turn: 40), 'a', 'b', ProposalKind.pact,
          profile: smart, memory: mem);
      expect(mem.warPlanTurn, isNull);
    });
  });

  group('the levels', () {
    test('very easy only knows war and peace, easy and medium use pacts and alliances', () {
      expect(AiDifficulty.veryEasy.profile.diplomacy, DiplomacyLevel.basic);
      expect(AiDifficulty.easy.profile.diplomacy, DiplomacyLevel.full);
      expect(AiDifficulty.medium.profile.diplomacy, DiplomacyLevel.smart);
    });
  });

  group('answering offers', () {
    test('very easy turns pacts and alliances down', () {
      var s = step(world(), const Propose('b', 'a', ProposalKind.pact));
      s = play(s, basic);
      expect(DiplomacyRules.statusOf(s, 'a', 'b'), DiplomaticStatus.peace);
      s = step(s, const Propose('b', 'a', ProposalKind.alliance));
      s = play(s, basic);
      expect(DiplomacyRules.statusOf(s, 'a', 'b'), DiplomaticStatus.peace);
    });

    test('easy takes a pact, but not from a traitor', () {
      var s = step(world(), const Propose('b', 'a', ProposalKind.pact));
      expect(DiplomacyRules.statusOf(play(s, full), 'a', 'b'), DiplomaticStatus.pact);

      final traitorWorld = world();
      s = step(traitorWorld.copyWith(diplomacy: traitorWorld.diplomacy.copyWith(traitors: {'c'})),
          const Propose('c', 'a', ProposalKind.pact));
      expect(DiplomacyRules.statusOf(play(s, full), 'a', 'c'), DiplomaticStatus.peace);
    });

    test('easy allies with someone who fights the same enemy, and not with a stranger who is weaker', () {
      var s = world();
      s = step(s, const DeclareWar('a', 'd'));
      s = step(s, const DeclareWar('b', 'd'));
      s = step(s, const Propose('b', 'a', ProposalKind.alliance));
      expect(DiplomacyRules.statusOf(play(s, full), 'a', 'b'), DiplomaticStatus.alliance);

      var t = world(soldiers: {'a': 20, 'c': 3});
      t = step(t, const Propose('c', 'a', ProposalKind.alliance));
      expect(DiplomacyRules.statusOf(play(t, full), 'a', 'c'), DiplomaticStatus.peace);
    });

    test('peace is accepted by a side that is not winning, and refused by one that is', () {
      var s = world(soldiers: {'a': 5, 'b': 20}, turn: 40);
      s = s.copyWith(diplomacy: s.diplomacy.withRelation('a', 'b', const Relation(DiplomaticStatus.war, since: 20)));
      s = step(s, const Propose('b', 'a', ProposalKind.peace));
      expect(DiplomacyRules.statusOf(play(s, basic), 'a', 'b'), DiplomaticStatus.peace);

      var t = world(soldiers: {'a': 30, 'b': 5}, turn: 40);
      t = t.copyWith(diplomacy: t.diplomacy.withRelation('a', 'b', const Relation(DiplomaticStatus.war, since: 20)));
      t = step(t, const Propose('b', 'a', ProposalKind.peace));
      expect(DiplomacyRules.statusOf(play(t, basic), 'a', 'b'), DiplomaticStatus.war);
    });

    test('a war that has only just begun is not ended', () {
      var s = world(soldiers: {'a': 5, 'b': 20}, turn: 40);
      s = s.copyWith(diplomacy: s.diplomacy.withRelation('a', 'b', const Relation(DiplomaticStatus.war, since: 38)));
      s = step(s, const Propose('b', 'a', ProposalKind.peace));
      expect(DiplomacyRules.statusOf(play(s, basic), 'a', 'b'), DiplomaticStatus.war);
    });
  });

  group('offering', () {
    test('the AI that is losing asks for peace', () {
      var s = world(soldiers: {'a': 3, 'b': 20}, turn: 40);
      s = s.copyWith(diplomacy: s.diplomacy.withRelation('a', 'b', const Relation(DiplomaticStatus.war, since: 20)));
      s = play(s, basic);
      expect(s.diplomacy.proposals.any((p) => p.from == 'a' && p.to == 'b' && p.kind == ProposalKind.peace), isTrue);
    });

    test('only easy and up offer pacts, and only to a player who is no traitor', () {
      var s = world(soldiers: {'b': 20, 'c': 20}, turn: 40);
      s = s.copyWith(diplomacy: s.diplomacy.copyWith(traitors: {'b'}));
      final basicResult = play(s, basic);
      expect(basicResult.diplomacy.proposals.where((p) => p.kind != ProposalKind.peace), isEmpty);
      final fullResult = play(s, full);
      final pacts = fullResult.diplomacy.proposals.where((p) => p.from == 'a').toList();
      expect(pacts, isNotEmpty);
      expect(pacts.any((p) => p.to == 'b'), isFalse, reason: 'b is a traitor');
    });

    test('it does not ask again at once', () {
      var s = world(soldiers: {'b': 20}, turn: 40);
      final session = AgentSession(s, 'a');
      final mem = AiMemory();
      DiplomacyModule(session, mem, full).run();
      final first = session.state.diplomacy.proposals.length;
      final before = session.state.diplomacy.proposals.map((p) => '${p.to}|${p.kind.name}').toList();
      DiplomacyModule(session, mem, full).run();
      final after = session.state.diplomacy.proposals.map((p) => '${p.to}|${p.kind.name}').toList();
      // Whatever it asked for the first time it does not ask for again.
      expect(after.where(before.contains).length, before.length);
      expect(after.toSet().length, after.length, reason: 'no proposal twice');
      expect(first, greaterThan(0));
    });
  });

  group('winning', () {
    // Only a and b are left; a is clearly stronger.
    GameState duel() {
      var s = world(soldiers: {'a': 30, 'b': 10}, turn: 60);
      return s.copyWith(
          buildings: s.buildings.where((b) => b.ownerID == 'a' || b.ownerID == 'b').toList(),
          units: s.units.where((u) => u.ownerID == 'a' || u.ownerID == 'b').toList());
    }

    test('the stronger of the last two neither accepts nor offers a pact', () {
      var s = step(duel(), const Propose('b', 'a', ProposalKind.pact));
      s = play(s, full);
      expect(DiplomacyRules.statusOf(s, 'a', 'b'), isNot(DiplomaticStatus.pact));
      final fresh = play(duel(), full);
      expect(fresh.diplomacy.proposals.where((p) => p.from == 'a' && p.kind != ProposalKind.peace), isEmpty);
    });

    test('the last two never make a pact, even when they are about equally strong', () {
      GameState equal() {
        var s = world(soldiers: {'a': 20, 'b': 20}, turn: 60);
        return s.copyWith(
            buildings: s.buildings.where((b) => b.ownerID == 'a' || b.ownerID == 'b').toList(),
            units: s.units.where((u) => u.ownerID == 'a' || u.ownerID == 'b').toList());
      }

      var s = step(equal(), const Propose('b', 'a', ProposalKind.pact));
      s = play(s, full);
      expect(DiplomacyRules.statusOf(s, 'a', 'b'), isNot(DiplomaticStatus.pact));
      // An alliance of the last two is not even possible (it would end the game).
      expect(executeCommand(equal(), const Propose('b', 'a', ProposalKind.alliance)).error, ActionError.allianceEndsGame);
      final fresh = play(equal(), full);
      expect(fresh.diplomacy.proposals.where((p) => p.from == 'a' && p.kind != ProposalKind.peace), isEmpty);
    });

    test('and the weaker of the last two does not ask the stronger for one either', () {
      final session = AgentSession(duel(), 'b');
      DiplomacyModule(session, AiMemory(), full).run();
      // A pact would only stop the game: it plays on, or asks for peace once it is at war.
      expect(session.state.diplomacy.proposals.where((p) => p.from == 'b' && p.kind != ProposalKind.peace), isEmpty);
    });
  });

  group('betrayal', () {
    // a and b are allied; c is out of the game; d is nearly beaten.
    GameState alliedWorld(int since) {
      var s = world(soldiers: {'a': 30, 'b': 5, 'd': 1}, turn: 40);
      s = s.copyWith(
          buildings: s.buildings.where((b) => b.ownerID != 'c').toList(),
          units: s.units.where((u) => u.ownerID != 'c').toList());
      return s.copyWith(
          diplomacy: s.diplomacy.withRelation('a', 'b', Relation(DiplomaticStatus.alliance, since: since)));
    }

    test('medium leaves the alliance once it is free, far stronger, and the rest are nearly beaten', () {
      final s = play(alliedWorld(10), smart);
      expect(DiplomacyRules.statusOf(s, 'a', 'b'), DiplomaticStatus.peace);
      expect(s.diplomacy.traitors, {'a'});
    });

    test('easy never betrays, and medium waits for the fifteen rounds', () {
      expect(DiplomacyRules.statusOf(play(alliedWorld(10), full), 'a', 'b'), DiplomaticStatus.alliance);
      expect(DiplomacyRules.statusOf(play(alliedWorld(35), smart), 'a', 'b'), DiplomaticStatus.alliance);
    });

    test('medium stays when somebody outside is still strong', () {
      var s = alliedWorld(10);
      s = s.copyWith(units: [
        ...s.units,
        for (var n = 0; n < 25; n++) UnitFactory.createUnit(UnitType.soldierTroop, pos(300 + n, 90), ownerID: 'd'),
      ]);
      expect(DiplomacyRules.statusOf(play(s, smart), 'a', 'b'), DiplomaticStatus.alliance);
    });
  });

  group('prognosis (what the player sees before offering)', () {
    // The answer the AI gives at the end of the round to an offer from b.
    bool answer(GameState s, ProposalKind kind, AiProfile profile) {
      final after = play(step(s, Propose('b', 'a', kind)), profile);
      return after.diplomacy.status('a', 'b') != s.diplomacy.status('a', 'b');
    }

    GameState atWar(GameState s, int since) => s.copyWith(
        diplomacy: s.diplomacy.withRelation('a', 'b', Relation(DiplomaticStatus.war, since: since)));

    final cases = <String, (GameState, ProposalKind, AiProfile)>{
      'pact, easy': (world(), ProposalKind.pact, full),
      'pact, very easy': (world(), ProposalKind.pact, basic),
      'alliance, equal strength': (world(), ProposalKind.alliance, full),
      'alliance, b much stronger': (world(soldiers: {'b': 12}), ProposalKind.alliance, full),
      'peace, young war': (atWar(world(), 25), ProposalKind.peace, full),
      'peace, old war, a weaker': (atWar(world(soldiers: {'b': 9}), 10), ProposalKind.peace, full),
      'peace, old war, a stronger': (atWar(world(soldiers: {'a': 9}), 10), ProposalKind.peace, full),
    };
    for (final MapEntry(key: name, value: (s, kind, profile)) in cases.entries) {
      test('$name: the prognosis is the answer', () {
        final p = DiplomacyModule.prognosis(s, 'a', 'b', kind, profile: profile);
        expect(p.yes, answer(s, kind, profile), reason: p.why);
        expect(p.why, isNotEmpty);
      });
    }

    test('the reason speaks to the one who asks', () {
      final young = DiplomacyModule.prognosis(atWar(world(), 25), 'a', 'b', ProposalKind.peace, profile: full);
      expect(young.why, 'the war is only 5 rounds old');
      expect(DiplomacyModule.prognosis(world(), 'a', 'b', ProposalKind.pact, profile: basic).why, 'this AI makes no pacts');
    });
  });
}
