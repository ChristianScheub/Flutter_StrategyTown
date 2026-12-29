import 'package:game_core/game_core.dart';
import 'package:test/test.dart';
import 'package:game_ai/internals.dart';

/// Players a, b, c and d. d is far ahead: eight cities against three each. Everybody has ten soldiers.
GameState world({
  Map<String, int> cities = const {},
  Map<String, int> soldiers = const {},
  int turn = 50,
  List<String> ids = const ['a', 'b', 'c', 'd'],
}) {
  final count = {'a': 3, 'b': 3, 'c': 3, 'd': 8, ...cities};
  return GameState.empty().copyWith(
    playerManager: PlayerManager(players: {
      for (final id in ids) id: Player.ai(id: id, name: id, resources: ResourcesCollection.initial()),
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

GameState play(GameState s, String me, AiProfile profile, {AiMemory? memory}) {
  final session = PlayerSession(s, me);
  DiplomacyModule(TurnContext(session, memory ?? AiMemory(), profile)).run();
  return session.state;
}

GameState relation(GameState s, String a, String b, DiplomaticStatus status, int since) =>
    s.copyWith(diplomacy: s.diplomacy.withRelation(a, b, Relation(status, since: since)));

GameState allied(GameState s, {int since = 40}) => relation(s, 'a', 'b', DiplomaticStatus.alliance, since);

/// The memory of a computer player that has stood against d since round [since].
AiMemory against([int since = 40]) => AiMemory()..standsAgainst = ('d', since);

const sideAgainst = 'you are too far ahead: they side against you';

final medium = AiDifficulty.medium.profile;
final hard = AiDifficulty.hardRules.profile;

/// Whether [a] treats d as the runaway to stand against: what it answers when d asks for a pact says so.
bool standsAgainstD(GameState s, {AiProfile? profile, AiMemory? memory}) =>
    DiplomacyModule.prognosis(s, 'a', 'd', ProposalKind.pact, profile: profile ?? hard, memory: memory).why ==
    sideAgainst;

void main() {
  setUp(() => GameRng.seed(1));

  group('who is a runaway', () {
    test('the levels from Hard on stand against one', () {
      expect({for (final d in AiDifficulty.values.where((d) => d.available)) d: d.profile.coalitions}, {
        AiDifficulty.veryEasy: false,
        AiDifficulty.easy: false,
        AiDifficulty.medium: false,
        AiDifficulty.hardRules: true,
        AiDifficulty.mediumEnhanced: true,
        if (AiDifficulty.hard.available) AiDifficulty.hard: true,
      });
      expect(standsAgainstD(world()), isTrue);
      expect(standsAgainstD(world(), profile: medium), isFalse);
    });

    test('not early in the game, not between two players, not an ally and not a friend', () {
      expect(standsAgainstD(world(turn: DiplomacyModule.coalitionFrom - 1)), isFalse);
      expect(standsAgainstD(world(ids: ['a', 'd'])), isFalse);
      expect(standsAgainstD(relation(world(), 'a', 'd', DiplomaticStatus.alliance, 10)), isFalse);
      final s = world();
      final friends = s.copyWith(
          diplomacy: s.diplomacy.copyWith(
              incidents: [for (var i = 0; i < 8; i++) const Incident(IncidentKind.sharedWar, 'a', 'd', 50)]));
      expect(standsAgainstD(friends), isFalse);
    });

    test('not for a lead that is small, or shared with a second player', () {
      expect(standsAgainstD(world(cities: {'d': 5})), isFalse);
      // d is far ahead of a, but b is right behind d: a race, not a runaway.
      expect(standsAgainstD(world(cities: {'b': 7})), isFalse);
      expect(standsAgainstD(world(cities: {'b': 6})), isTrue);
      // Where everybody holds many cities, two more are not enough.
      expect(standsAgainstD(world(cities: {'b': 9, 'd': 11})), isFalse);
      expect(standsAgainstD(world(cities: {'b': 9, 'd': 12})), isTrue);
    });

    test('it goes on while most of the lead is there, and stops when that is gone', () {
      expect(standsAgainstD(world(cities: {'a': 6})), isFalse);
      expect(standsAgainstD(world(cities: {'a': 6}), memory: against()), isTrue);
      expect(standsAgainstD(world(cities: {'a': 7}), memory: against()), isFalse);
    });
  });

  group('standing against it', () {
    test('the leader gets no pact, no alliance and no deal', () {
      for (final kind in [ProposalKind.pact, ProposalKind.alliance]) {
        final asked = executeCommand(world(), Propose('d', 'a', kind)).state;
        expect(DiplomacyRules.statusOf(play(asked, 'a', hard), 'a', 'd'), DiplomaticStatus.peace, reason: kind.name);
        final answer = DiplomacyModule.prognosis(world(), 'a', 'd', kind, profile: hard);
        expect(answer.why, sideAgainst, reason: kind.name);
      }
    });

    test('two who trail it ally', () {
      var s = play(world(), 'a', hard);
      final offer = s.diplomacy.proposals.singleWhere((p) => p.from == 'a' && p.kind == ProposalKind.alliance);
      expect(offer.to, isNot('d'));
      s = play(s, offer.to, hard);
      expect(DiplomacyRules.statusOf(s, 'a', offer.to), DiplomaticStatus.alliance);
    });

    test('war comes only once the alliance against the leader has stood for a while', () {
      DiplomaticStatus after(int allianceSince, AiMemory memory) {
        final s = allied(world(turn: 60), since: allianceSince);
        return DiplomacyRules.statusOf(play(s, 'a', hard, memory: memory), 'a', 'd');
      }

      expect(after(56, against()), DiplomaticStatus.peace);
      expect(after(54, against()), DiplomaticStatus.war);
      // It has only just turned against d (or was loaded from a save): it waits its own notice too.
      expect(after(40, AiMemory()), DiplomaticStatus.peace);
    });

    test('nobody goes to war alone, or when together they are far too weak', () {
      final alone = play(world(turn: 60), 'a', hard, memory: against());
      expect(DiplomacyRules.statusOf(alone, 'a', 'd'), DiplomaticStatus.peace);
      final weak = play(allied(world(turn: 60, soldiers: {'d': 60})), 'a', hard, memory: against());
      expect(DiplomacyRules.statusOf(weak, 'a', 'd'), DiplomaticStatus.peace);
    });

    test('it stays in the war unless it is losing: its own army gone, or all of them far weaker', () {
      DiplomaticStatus after(Map<String, int> soldiers) {
        final s = relation(allied(world(turn: 70, soldiers: soldiers)), 'a', 'd', DiplomaticStatus.war, 56);
        final offered = executeCommand(s, const Propose('d', 'a', ProposalKind.peace)).state;
        return DiplomacyRules.statusOf(play(offered, 'a', hard, memory: against()), 'a', 'd');
      }

      expect(after(const {}), DiplomaticStatus.war);
      // Weaker than the leader alone, but not with b beside it: no reason to leave.
      expect(after(const {'a': 6}), DiplomaticStatus.war);
      expect(after(const {'a': 2}), DiplomaticStatus.peace);
      expect(after(const {'a': 12, 'b': 12, 'd': 40}), DiplomaticStatus.peace);
    });

    test('it does not go straight back into a war it has just given up', () {
      final peace = relation(allied(world(turn: 70)), 'a', 'd', DiplomaticStatus.peace, 60);
      final memory = against()..lastWarTurn = 59;
      expect(DiplomacyRules.statusOf(play(peace, 'a', hard, memory: memory), 'a', 'd'), DiplomaticStatus.peace);
    });

    test('a war with somebody who hardly counts does not keep it from the leader', () {
      final s = relation(allied(world(turn: 60, soldiers: {'c': 2})), 'a', 'c', DiplomaticStatus.war, 40);
      expect(DiplomacyRules.statusOf(play(s, 'a', hard, memory: against()), 'a', 'd'), DiplomaticStatus.war);
    });

    test('it seeks peace with another enemy that does count, and fights the leader afterwards', () {
      final s = relation(allied(world(turn: 60)), 'a', 'c', DiplomaticStatus.war, 40);
      final next = play(s, 'a', hard, memory: against());
      expect(next.diplomacy.proposals.any((p) => p.from == 'a' && p.to == 'c' && p.kind == ProposalKind.peace), isTrue);
      expect(DiplomacyRules.statusOf(next, 'a', 'd'), DiplomaticStatus.peace);
    });

    test('it starts no war on another who trails the same leader', () {
      final base = world(turn: 70, soldiers: {'a': 30, 'b': 10});
      // b has taken cities of a: reason enough for a war on it, but for the runaway.
      final hated = base.copyWith(
          diplomacy: base.diplomacy.copyWith(
              incidents: [for (var i = 0; i < 4; i++) const Incident(IncidentKind.cityTaken, 'b', 'a', 65)]));
      final alone = play(hated, 'a', hard.copyWith(coalitions: false));
      expect(DiplomacyRules.statusOf(alone, 'a', 'b'), DiplomaticStatus.war);
      expect(DiplomacyRules.statusOf(play(hated, 'a', hard, memory: against()), 'a', 'b'), DiplomaticStatus.peace);
    });

    test('two who trail it and are at war with each other make peace at once', () {
      var s = relation(world(turn: 56), 'a', 'b', DiplomaticStatus.war, 55);
      s = play(s, 'a', hard);
      s = play(s, 'b', hard);
      expect(DiplomacyRules.statusOf(s, 'a', 'b'), isNot(DiplomaticStatus.war));
    });
  });
}
