import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// Players a, b, c and d. d is far ahead: eight cities against three each. Everybody has ten soldiers.
GameState world({
  Map<String, int> cities = const {},
  Map<String, int> soldiers = const {},
  int turn = 50,
  bool coalitions = true,
  List<String> ids = const ['a', 'b', 'c', 'd'],
  Set<String> humans = const {},
}) {
  final count = {'a': 3, 'b': 3, 'c': 3, 'd': 8, ...cities};
  return GameState.empty().copyWith(
    coalitions: coalitions,
    playerManager: PlayerManager(players: {
      for (final id in ids)
        id: humans.contains(id)
            ? Player.human(id: id, name: id, resources: ResourcesCollection.initial())
            : Player.ai(id: id, name: id, resources: ResourcesCollection.initial()),
    }),
    currentPlayerId: ids.first,
    turn: turn,
    buildings: [
      for (var i = 0; i < ids.length; i++)
        for (var n = 0; n < count[ids[i]]!; n++)
          Building.create(BuildingType.cityCenter, Position(x: i * 100, y: 100 + n * 20), ownerID: ids[i]),
    ],
    units: [
      for (var i = 0; i < ids.length; i++)
        for (var n = 0; n < (soldiers[ids[i]] ?? 10); n++)
          UnitFactory.createUnit(UnitType.soldierTroop, Position(x: i * 100 + n, y: 60), ownerID: ids[i]),
    ],
  );
}

GameState step(GameState s, GameCommand c) {
  final r = executeCommand(s, c);
  expect(r.ok, isTrue, reason: '${c.type}: ${r.error}');
  return r.state;
}

GameState play(GameState s, String me, AiProfile profile, {AiMemory? memory}) {
  final session = AgentSession(s, me);
  DiplomacyModule(session, memory ?? AiMemory(), profile).run();
  return session.state;
}

/// [s] with [a] and [b] at war since round [since].
GameState war(GameState s, String a, String b, {int since = 40}) =>
    s.copyWith(diplomacy: s.diplomacy.withRelation(a, b, Relation(DiplomaticStatus.war, since: since)));

/// [s] with [a] and [b] both pledged against d in round [since].
GameState pledged(GameState s, {int since = 50, List<String> members = const ['a', 'b']}) => s.copyWith(
    diplomacy: s.diplomacy.copyWith(pledges: [for (final m in members) CoalitionPledge(m, 'd', since)]));

final medium = AiDifficulty.medium.profile;
final hard = AiDifficulty.hardRules.profile;

void main() {
  setUp(() => GameRng.seed(1));

  group('the rules', () {
    test('a player who is far ahead can be pledged against, once', () {
      final s = step(world(), const JoinCoalition('a', 'd'));
      expect(s.diplomacy.pledges, [const CoalitionPledge('a', 'd', 50)]);
      expect(executeCommand(s, const JoinCoalition('a', 'd')).error, ActionError.alreadyProposed);
    });

    test('no pledge without the option, early in the game, between two players or against an ally', () {
      expect(executeCommand(world(coalitions: false), const JoinCoalition('a', 'd')).ok, isFalse);
      expect(executeCommand(world(turn: CoalitionRules.fromRound - 1), const JoinCoalition('a', 'd')).ok, isFalse);
      expect(executeCommand(world(ids: ['a', 'd']), const JoinCoalition('a', 'd')).ok, isFalse);
      final allied = world();
      final s = allied.copyWith(
          diplomacy: allied.diplomacy.withRelation('a', 'd', const Relation(DiplomaticStatus.alliance)));
      expect(executeCommand(s, const JoinCoalition('a', 'd')).ok, isFalse);
    });

    test('no pledge against a lead that is small, or shared with a second player', () {
      expect(executeCommand(world(cities: {'d': 5}), const JoinCoalition('a', 'd')).ok, isFalse);
      // d is far ahead of a, but b is right behind d: a race, not a runaway.
      expect(executeCommand(world(cities: {'b': 7}), const JoinCoalition('a', 'd')).ok, isFalse);
      expect(executeCommand(world(cities: {'b': 6}), const JoinCoalition('a', 'd')).ok, isTrue);
      // Where everybody holds many cities, two more are not enough.
      expect(executeCommand(world(cities: {'b': 9, 'd': 11}), const JoinCoalition('a', 'd')).ok, isFalse);
      expect(executeCommand(world(cities: {'b': 9, 'd': 12}), const JoinCoalition('a', 'd')).ok, isTrue);
    });

    test('a pledge ends when the leader is no longer ahead, at the end of the round', () {
      final s = pledged(world());
      expect(DiplomacyRules.endOfRound(s).diplomacy.pledges, hasLength(2));
      // a caught up: its pledge goes, that of b stays.
      final caughtUp = pledged(world(cities: {'a': 7}));
      expect(DiplomacyRules.endOfRound(caughtUp).diplomacy.pledges.map((p) => p.member), ['b']);
      // Somebody else is ahead now: nobody stands against d any more.
      expect(DiplomacyRules.endOfRound(pledged(world(cities: {'c': 9}))).diplomacy.pledges, isEmpty);
      expect(SetupOptions.coalitions(s, false).diplomacy.pledges, isEmpty);
    });

    test('pledges and the option survive saving; a game without them has no new keys', () {
      final back = GameState.fromJson(pledged(world()).toJson());
      expect(back.coalitions, isTrue);
      expect(back.diplomacy.pledges, pledged(world()).diplomacy.pledges);
      final plain = world(coalitions: false).toJson();
      expect(plain.containsKey('coalitions'), isFalse);
      expect((plain['diplomacy'] as Map).containsKey('pledges'), isFalse);
    });

    test('the command survives the codec', () {
      final back = CommandCodec.fromJson(CommandCodec.toJson(const JoinCoalition('a', 'd')));
      expect(back, isA<JoinCoalition>().having((c) => c.playerId, 'player', 'a').having((c) => c.target, 'target', 'd'));
    });
  });

  group('the computer players', () {
    test('the levels from Hard on join coalitions', () {
      expect({for (final d in AiDifficulty.values.where((d) => d.available)) d: d.profile.coalitions}, {
        AiDifficulty.veryEasy: false,
        AiDifficulty.easy: false,
        AiDifficulty.medium: false,
        AiDifficulty.hardRules: true,
        AiDifficulty.mediumEnhanced: true,
        if (AiDifficulty.hard.available) AiDifficulty.hard: true,
      });
    });

    test('Hard pledges against a runaway, Medium does not, nobody with the option off', () {
      expect(play(world(), 'a', hard).diplomacy.pledgeOf('a')?.target, 'd');
      expect(play(world(), 'a', medium).diplomacy.pledges, isEmpty);
      expect(play(world(coalitions: false), 'a', hard).diplomacy.pledges, isEmpty);
    });

    test('Hard does not pledge against a friend', () {
      final s = world();
      final friends = s.copyWith(
          diplomacy: s.diplomacy.copyWith(
              incidents: [for (var i = 0; i < 8; i++) const Incident(IncidentKind.sharedWar, 'a', 'd', 50)]));
      expect(play(friends, 'a', hard).diplomacy.pledges, isEmpty);
    });

    test('two who pledged ally with each other', () {
      var s = play(world(), 'a', hard);
      s = play(s, 'b', hard); // pledges and offers a an alliance
      expect(s.diplomacy.proposals.any((p) => p.from == 'b' && p.to == 'a' && p.kind == ProposalKind.alliance), isTrue);
      s = play(s, 'a', hard);
      expect(DiplomacyRules.statusOf(s, 'a', 'b'), DiplomaticStatus.alliance);
    });

    test('a human who trails the leader is invited', () {
      final s = play(pledged(world(humans: {'c'}), members: ['a']), 'a', hard);
      expect(s.diplomacy.proposals.any((p) => p.from == 'a' && p.to == 'c' && p.kind == ProposalKind.alliance), isTrue);
    });

    test('they give the leader no pact, no alliance and no deal', () {
      for (final kind in [ProposalKind.pact, ProposalKind.alliance]) {
        final s = step(pledged(world()), Propose('d', 'a', kind));
        expect(DiplomacyRules.statusOf(play(s, 'a', hard), 'a', 'd'), DiplomaticStatus.peace, reason: kind.name);
        final why = DiplomacyModule.prognosis(pledged(world()), 'a', 'd', kind, profile: hard);
        expect(why.yes, isFalse, reason: kind.name);
        expect(why.why, 'they stand with others against you', reason: kind.name);
      }
    });

    test('war on the leader only after the warning', () {
      final early = pledged(world(turn: 54), since: 50);
      expect(DiplomacyRules.statusOf(play(early, 'a', hard), 'a', 'd'), DiplomaticStatus.peace);
      final due = pledged(world(turn: 56), since: 50);
      expect(DiplomacyRules.statusOf(play(due, 'a', hard), 'a', 'd'), DiplomaticStatus.war);
    });

    test('nobody goes to war for the coalition alone, or when together they are far too weak', () {
      final alone = pledged(world(turn: 56), members: ['a']);
      expect(DiplomacyRules.statusOf(play(alone, 'a', hard), 'a', 'd'), DiplomaticStatus.peace);
      final weak = pledged(world(turn: 56, soldiers: {'d': 60}));
      expect(DiplomacyRules.statusOf(play(weak, 'a', hard), 'a', 'd'), DiplomaticStatus.peace);
    });

    test('a member stays in the war unless it is losing: its own army gone, or all of them far weaker', () {
      DiplomaticStatus after(Map<String, int> soldiers) {
        final s = war(pledged(world(turn: 70, soldiers: soldiers)), 'a', 'd', since: 56);
        final offered = step(s, const Propose('d', 'a', ProposalKind.peace));
        return DiplomacyRules.statusOf(play(offered, 'a', hard), 'a', 'd');
      }

      expect(after(const {}), DiplomaticStatus.war);
      // Weaker than the leader alone, but not with b beside it: no reason to leave.
      expect(after(const {'a': 6}), DiplomaticStatus.war);
      expect(after(const {'a': 2}), DiplomaticStatus.peace);
      expect(after(const {'a': 12, 'b': 12, 'd': 40}), DiplomaticStatus.peace);
    });

    test('a member does not go straight back into a war it has just given up', () {
      final s = pledged(world(turn: 70));
      final peace = s.copyWith(
          diplomacy: s.diplomacy.withRelation('a', 'd', const Relation(DiplomaticStatus.peace, since: 60)));
      final memory = AiMemory()..lastWarTurn = 59;
      expect(DiplomacyRules.statusOf(play(peace, 'a', hard, memory: memory), 'a', 'd'), DiplomaticStatus.peace);
    });

    test('a war with somebody who hardly counts does not keep a member from the leader', () {
      final s = war(pledged(world(turn: 56, soldiers: {'c': 2})), 'a', 'c');
      expect(DiplomacyRules.statusOf(play(s, 'a', hard), 'a', 'd'), DiplomaticStatus.war);
    });

    test('a member seeks peace with another enemy that does count, and fights the leader afterwards', () {
      final s = war(pledged(world(turn: 56)), 'a', 'c');
      final next = play(s, 'a', hard);
      expect(next.diplomacy.proposals.any((p) => p.from == 'a' && p.to == 'c' && p.kind == ProposalKind.peace), isTrue);
      expect(DiplomacyRules.statusOf(next, 'a', 'd'), DiplomaticStatus.peace);
    });

    test('two who pledged while at war with each other make peace at once', () {
      var s = war(pledged(world(turn: 56)), 'a', 'b', since: 55);
      s = play(s, 'a', hard);
      s = play(s, 'b', hard);
      expect(DiplomacyRules.statusOf(s, 'a', 'b'), isNot(DiplomaticStatus.war));
    });
  });
}
