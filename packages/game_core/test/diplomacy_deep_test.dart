import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_memory.dart';
import 'package:game_core/src/agents/rule_based/diplomacy_module.dart';
import 'package:game_core/src/models/game/player.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

/// Players a (the AI), b, c, d, each with a city and some soldiers.
GameState world({bool deep = true, Map<String, int> soldiers = const {}, int turn = 30}) {
  final ids = ['a', 'b', 'c', 'd'];
  return GameState.empty().copyWith(
    diplomacyDeep: deep,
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

GameState withIncidents(GameState s, List<Incident> list) =>
    s.copyWith(diplomacy: s.diplomacy.copyWith(incidents: [...s.diplomacy.incidents, ...list]));

GameState at(GameState s, DiplomaticStatus st, String x, String y, {int since = 0, int lock = 0}) => s.copyWith(
    diplomacy: s.diplomacy.withRelation(x, y, Relation(st, since: since, lockUntil: lock)));

GameState later(GameState s, int rounds) => s.copyWith(turn: s.turn + rounds);

final easy = AiDifficulty.easy.profile;
final medium = AiDifficulty.medium.profile;

GameState play(GameState s, AiProfile profile, {String me = 'a', AiMemory? memory}) {
  final session = AgentSession(s, me);
  DiplomacyModule(session, memory ?? AiMemory(), profile).run();
  return session.state;
}

void main() {
  setUp(() => GameRng.seed(1));

  group('recording', () {
    test('a classic game records nothing', () {
      var s = world(deep: false);
      s = DiplomacyRules.declareWar(s, 'a', 'b').state;
      s = CombatRules.captureBuilding(s, s.buildings.firstWhere((b) => b.ownerID == 'b'), 'a');
      s = DiplomacyRules.endOfRound(s.copyWith(units: [
        for (var n = 0; n < 4; n++) UnitFactory.createUnit(UnitType.soldierTroop, pos(100 + n, 107), ownerID: 'c'),
      ]));
      expect(s.diplomacy.incidents, isEmpty);
      expect(s.diplomacy.toJson().containsKey('incidents'), isFalse);
      expect(s.toJson().containsKey('diplomacyDeep'), isFalse);
    });

    test('taking a city, a declaration of war and a refused peace are written down', () {
      var s = world();
      s = DiplomacyRules.declareWar(s, 'a', 'b').state;
      expect(s.diplomacy.incidents.map((i) => i.kind), [IncidentKind.warDeclared]);
      s = CombatRules.captureBuilding(s, s.buildings.firstWhere((b) => b.ownerID == 'b'), 'a');
      expect(s.diplomacy.incidents.last, Incident(IncidentKind.cityTaken, 'a', 'b', 30));
      s = DiplomacyRules.propose(s, 'a', 'b', ProposalKind.peace).state;
      s = DiplomacyRules.respond(s, 'b', 'a', false).state;
      expect(s.diplomacy.incidents.last.kind, IncidentKind.peaceRefused);
      expect(s.diplomacy.incidents.last.actor, 'b');
    });

    test('a war soon after a peace treaty breaks it, a reason halves the cost', () {
      var s = world();
      s = at(s, DiplomaticStatus.peace, 'a', 'b', since: 20, lock: 22);
      final broken = DiplomacyRules.declareWar(s, 'a', 'b').state;
      expect(broken.diplomacy.incidents.map((i) => i.kind), [IncidentKind.warDeclared, IncidentKind.treatyBroken]);
      expect(broken.diplomacy.incidents.every((i) => !i.justified), isTrue);
      // b had troops on a's land lately: a reason.
      final cause = withIncidents(s, [Incident(IncidentKind.borderViolation, 'b', 'a', 25)]);
      final justified = DiplomacyRules.declareWar(cause, 'a', 'b').state;
      expect(justified.diplomacy.incidents.where((i) => i.kind == IncidentKind.treatyBroken).single.justified, isTrue);
      expect(WarOutlook.of(cause, 'a', 'b').reputationChange, WarOutlook.of(s, 'a', 'b').reputationChange / 2);
      // Old treaties and plain wars cost no reputation.
      expect(WarOutlook.of(world(), 'a', 'b').reputationChange, 0);
      expect(WarOutlook.of(later(s, 40), 'a', 'b').reputationChange, 0);
    });

    // The land of b: its city at (100,100) holds the tiles up to 5 away. [n] units below it, the first two tiles from the land
    // ([y] 107); every one of the first four within two tiles of it.
    const spots = [(0, 0), (0, -1), (1, -1), (-1, -1)];
    GameState walk(GameState s, int n, {int y = 107, int x = 100, String owner = 'a', UnitType type = UnitType.soldierTroop}) =>
        s.copyWith(units: [
          ...s.units,
          for (var i = 0; i < n; i++) UnitFactory.createUnit(type, pos(x + spots[i].$1, y + spots[i].$2), ownerID: owner),
        ]);

    test('troops at the border of a player at peace are one incident in a while, and only with a few soldiers', () {
      final s = world();
      expect(DiplomacyRules.endOfRound(walk(s, 1)).diplomacy.incidents, isEmpty);
      final one = DiplomacyRules.endOfRound(walk(s, 3));
      expect(one.diplomacy.incidents.map((i) => (i.kind, i.actor, i.victim)), [(IncidentKind.borderTension, 'a', 'b')]);
      // The next round: still there, but not again so soon.
      expect(DiplomacyRules.endOfRound(later(one, 1)).diplomacy.incidents, hasLength(1));
      expect(DiplomacyRules.endOfRound(later(one, DiplomacyRules.borderCooldown)).diplomacy.incidents, hasLength(2));
      // At war and among allies it is no tension; a pact is as peace.
      for (final status in [DiplomaticStatus.war, DiplomaticStatus.alliance]) {
        expect(DiplomacyRules.endOfRound(at(walk(s, 3), status, 'a', 'b')).diplomacy.incidents.where((i) => i.kind == IncidentKind.borderTension),
            isEmpty, reason: status.name);
      }
      expect(DiplomacyRules.endOfRound(at(walk(s, 3), DiplomaticStatus.pact, 'a', 'b', since: 25)).diplomacy.incidents
          .map((i) => i.kind), [IncidentKind.borderTension]);
    });

    test('not further than two tiles from the land, not commanders, not passengers, not units that were just moved out', () {
      final s = world();
      expect(DiplomacyRules.endOfRound(walk(s, 3, y: 109)).diplomacy.incidents, isEmpty, reason: 'three tiles from the land');
      expect(DiplomacyRules.endOfRound(walk(s, 3, type: UnitType.commander)).diplomacy.incidents, isEmpty);
      final boat = UnitFactory.createUnit(UnitType.galleon, pos(110, 130), ownerID: 'a');
      final walking = walk(s, 3);
      final aboard = walking.copyWith(
          units: [...walking.units, boat], cargo: {boat.id: [for (final u in walking.units.where((u) => u.ownerID == 'a')) u.id]});
      expect(DiplomacyRules.endOfRound(aboard).diplomacy.incidents, isEmpty);
      // Inside the land (they have no right to be there): moved out at once, and not counted for it.
      final inside = DiplomacyRules.endOfRound(walk(s, 3, y: 102));
      expect(inside.events.expulsions, hasLength(3));
      expect(inside.diplomacy.incidents, isEmpty);
    });

    test('both sides at each other\'s border: one incident for the pair, for either side', () {
      // The soldiers of a stand at the border of b, and the soldiers of b at the border of a (its city at (0,100)).
      final s = walk(walk(world(), 3), 3, x: 0, owner: 'b');
      final one = DiplomacyRules.endOfRound(s);
      expect(one.diplomacy.incidents.where((i) => i.kind == IncidentKind.borderTension), hasLength(1));
      // It counts for both sides: each thinks less of the other.
      expect(DiplomacyOpinion.of(one, 'a', 'b').value, lessThan(0));
      expect(DiplomacyOpinion.of(one, 'b', 'a').value, lessThan(0));
      // The cooldown holds for troops of either side: b's troops alone, a round later, add nothing within it.
      final later1 = later(one.copyWith(units: walk(world(), 3, x: 0, owner: 'b').units), 1);
      expect(DiplomacyRules.endOfRound(later1).diplomacy.incidents.where((i) => i.kind == IncidentKind.borderTension), hasLength(1));
    });

    test('a tower or a city of the owner, a garrison and an enclave count like anything standing at the border', () {
      final s = world();
      // Units that stand on land of their own (inside the countryside of their own city) near a foreign enclave: b has a wall
      // 8 tiles from its city, in the land of nobody; a's troops stand next to it.
      final enclave = Building.create(BuildingType.wall, pos(100, 120), ownerID: 'b');
      final next = DiplomacyRules.endOfRound(walk(s, 3, y: 122).copyWith(buildings: [...s.buildings, enclave]));
      expect(next.diplomacy.incidents.map((i) => i.kind), [IncidentKind.borderTension], reason: 'the tile of a wall is land of its owner');
    });

    test('a classic game moves units out of foreign land, and records nothing', () {
      // Not deep, nothing ever said between the players: units inside foreign land are still moved out.
      final classic = DiplomacyRules.endOfRound(walk(world(deep: false), 3, y: 102));
      expect(classic.events.expulsions, hasLength(3));
      expect(classic.diplomacy.incidents, isEmpty);
    });

    test('units moved out by a command during the round just played are no tension either', () {
      final s = walk(world(), 3, y: 102);
      // A peace treaty that ended a war moves the troops out at once (executeCommand): they stand at the border for it.
      final war = at(s, DiplomaticStatus.war, 'a', 'b');
      final peace = war.copyWith(diplomacy: war.diplomacy.copyWith(proposals: [Proposal('b', 'a', ProposalKind.peace, s.turn)]));
      final signed = executeCommand(peace, const Respond('a', 'b', true)).state;
      expect(signed.events.expulsions, hasLength(3));
      expect(DiplomacyRules.endOfRound(later(signed, 1)).diplomacy.incidents.where((i) => i.kind == IncidentKind.borderTension), isEmpty);
    });

    test('a long peace and a common war are good incidents', () {
      var s = world(turn: 50);
      s = at(s, DiplomaticStatus.alliance, 'a', 'b', since: 10);
      s = at(s, DiplomaticStatus.war, 'a', 'c', since: 40);
      s = at(s, DiplomaticStatus.war, 'b', 'c', since: 40);
      final kinds = DiplomacyRules.endOfRound(s).diplomacy.incidents.map((i) => i.kind).toSet();
      expect(kinds, {IncidentKind.peaceKept, IncidentKind.sharedWar});
    });

    test('faded incidents go', () {
      final s = withIncidents(world(turn: 100), [Incident(IncidentKind.cityTaken, 'a', 'b', 30)]);
      expect(DiplomacyRules.endOfRound(s).diplomacy.incidents, isEmpty);
    });

    test('leaving an alliance is an incident against each ally, and still makes a traitor', () {
      var s = world(turn: 40);
      s = at(s, DiplomaticStatus.alliance, 'a', 'b', since: 1);
      s = DiplomacyRules.leaveAlliance(s, 'a').state;
      expect(s.diplomacy.traitors, {'a'});
      expect(s.diplomacy.incidents.single, Incident(IncidentKind.allianceLeft, 'a', 'b', 40));
    });
  });

  group('opinion', () {
    test('a conquest lowers the opinion and fades over its rounds', () {
      const only = DiplomacyMemory({IncidentKind.cityTaken});
      final s = withIncidents(world(), [Incident(IncidentKind.cityTaken, 'a', 'b', 30)]);
      double op(GameState s) => DiplomacyOpinion.of(s, 'b', 'a', memory: only).value;
      expect(op(s), -25);
      expect(op(later(s, 30)), -12.5);
      expect(op(later(s, 59)), closeTo(-25 / 60, 1e-9));
      expect(op(later(s, 60)), 0);
      // The one who did it does not hold it against the other.
      expect(DiplomacyOpinion.of(s, 'a', 'b', memory: only).value, 0);
    });

    test('the opinion stays between -100 and 100', () {
      final s = withIncidents(world(), [for (var i = 0; i < 9; i++) Incident(IncidentKind.cityTaken, 'a', 'b', 30)]);
      expect(DiplomacyOpinion.of(s, 'b', 'a').value, -100);
    });

    test('a broken treaty or a left alliance lowers the reputation with everybody', () {
      final s = withIncidents(world(), [
        Incident(IncidentKind.allianceLeft, 'a', 'b', 30),
        Incident(IncidentKind.treatyBroken, 'a', 'b', 30),
      ]);
      double rep(String who) => DiplomacyOpinion.of(s, who, 'a').factors
          .where((f) => f.label == 'Reputation')
          .fold(0.0, (x, f) => x + f.value);
      // c and d were not hurt, and still think the less of a.
      expect(rep('c'), -30);
      expect(rep('d'), -30);
      // b feels it in its own opinion; the reputation counts what a did to the rest.
      expect(rep('b'), 0);
      expect(DiplomacyOpinion.of(s, 'b', 'a').value, lessThan(-45));
      // It fades slowly.
      expect(DiplomacyOpinion.reputationOf(later(s, 80), 'a'), closeTo(-10 * (1 - 80 / 120) - 20 * (1 - 80 / 160), 1e-9));
      expect(DiplomacyOpinion.reputationOf(later(s, 120), 'a'), closeTo(-20 * (1 - 120 / 160), 1e-9));
      expect(DiplomacyOpinion.reputationOf(later(s, 160), 'a'), 0);
      expect(DiplomacyOpinion.reputationOf(world(), 'a'), 0);
    });

    test('Easy remembers conquests and betrayal, not troops on its land; Medium does', () {
      final s = withIncidents(world(), [
        Incident(IncidentKind.borderViolation, 'b', 'a', 30),
        Incident(IncidentKind.cityTaken, 'c', 'a', 30),
      ]);
      DiplomacyOpinion seen(AiProfile p, String about) =>
          DiplomacyOpinion.of(s, 'a', about, memory: p.diplomacyMemory);
      expect(seen(easy, 'b').factors, isEmpty);
      expect(seen(medium, 'b').factors.map((f) => f.label), contains(IncidentKind.borderViolation.label));
      // c took a city from a: Easy holds that against c, Very easy forgets it.
      expect(seen(easy, 'c').value, -25);
      expect(seen(AiDifficulty.veryEasy.profile, 'c').factors, isEmpty);
    });

    test('the table of memory by level', () {
      expect(AiDifficulty.veryEasy.profile.diplomacyMemory.isNone, isTrue);
      expect(AiDifficulty.easy.profile.diplomacyMemory.kinds, {IncidentKind.cityTaken, IncidentKind.allianceLeft});
      for (final level in [
        AiDifficulty.medium,
        AiDifficulty.mediumEnhanced,
        AiDifficulty.mediumNext,
        AiDifficulty.hardRules,
        AiDifficulty.hard,
      ]) {
        expect(level.profile.diplomacyMemory.kinds, IncidentKind.values.toSet(), reason: level.name);
        expect(level.profile.diplomacyMemory.situation, isTrue);
      }
    });
  });

  group('answers', () {
    final hated = [
      Incident(IncidentKind.cityTaken, 'b', 'a', 29),
      Incident(IncidentKind.warDeclared, 'b', 'a', 29),
      Incident(IncidentKind.borderViolation, 'b', 'a', 29),
    ];

    test('a pact is turned down by an AI that holds a grudge, and accepted without', () {
      final calm = world();
      final grudge = withIncidents(calm, hated);
      expect(DiplomacyModule.prognosis(calm, 'a', 'b', ProposalKind.pact, profile: medium).yes, isTrue);
      final p = DiplomacyModule.prognosis(grudge, 'a', 'b', ProposalKind.pact, profile: medium);
      expect(p.yes, isFalse);
      expect(p.why, 'they think badly of you');
      expect(p.factors.map((f) => f.label), contains('Opinion of you'));
      // Very easy keeps no grudge (and makes no pacts anyway); a classic game has no incidents to hold.
      expect(DiplomacyModule.prognosis(grudge.copyWith(diplomacyDeep: false), 'a', 'b', ProposalKind.pact, profile: medium).yes, isTrue);
    });

    test('a veto stays a veto at the best opinion', () {
      final friends = withIncidents(world(), [
        for (var i = 0; i < 6; i++) Incident(IncidentKind.peaceKept, 'a', 'b', 30),
        for (var i = 0; i < 6; i++) Incident(IncidentKind.sharedWar, 'a', 'b', 30),
      ]);
      expect(DiplomacyOpinion.of(friends, 'a', 'b').value, greaterThan(60));
      final traitor = friends.copyWith(diplomacy: friends.diplomacy.copyWith(traitors: {'b'}));
      final p = DiplomacyModule.prognosis(traitor, 'a', 'b', ProposalKind.pact, profile: medium);
      expect(p.yes, isFalse);
      expect(p.vetoed, isTrue);
      expect(p.why, 'you left an alliance');
      // A war that is only a few rounds old: no peace, whatever they think.
      final young = at(friends, DiplomaticStatus.war, 'a', 'b', since: 27);
      final peace = DiplomacyModule.prognosis(young, 'a', 'b', ProposalKind.peace, profile: medium);
      expect(peace.yes, isFalse);
      expect(peace.vetoed, isTrue);
    });

    test('an AI answers an AI by the same opinion', () {
      final grudge = withIncidents(world(), hated);
      // b offers a pact to a: a answers at the end of the round, by what it thinks of b.
      final offered = DiplomacyRules.propose(grudge, 'b', 'a', ProposalKind.pact).state;
      expect(play(offered, medium).diplomacy.status('a', 'b'), DiplomaticStatus.peace);
      final calm = DiplomacyRules.propose(world(), 'b', 'a', ProposalKind.pact).state;
      expect(play(calm, medium).diplomacy.status('a', 'b'), DiplomaticStatus.pact);
    });

    test('the one it hates is the one it goes to war with, at a smaller edge', () {
      // a is a little stronger than c (not enough for the usual 1.2).
      final base = world(turn: 40, soldiers: {'a': 10, 'b': 14, 'c': 9, 'd': 14});
      final grudge = withIncidents(base, [
        Incident(IncidentKind.cityTaken, 'c', 'a', 39),
        Incident(IncidentKind.cityTaken, 'c', 'a', 39),
        Incident(IncidentKind.warDeclared, 'c', 'a', 39),
        Incident(IncidentKind.borderViolation, 'c', 'a', 39),
      ]);
      expect(DiplomacyOpinion.of(grudge, 'a', 'c', memory: medium.diplomacyMemory).value, lessThan(DiplomacyOpinion.hostile));
      expect(play(grudge.copyWith(diplomacyDeep: false), medium).diplomacy.status('a', 'c'), DiplomaticStatus.peace);
      expect(play(grudge, medium).diplomacy.status('a', 'c'), DiplomaticStatus.war);
      // Nobody it dislikes: no war.
      expect(play(base, medium).diplomacy.status('a', 'c'), DiplomaticStatus.peace);
    });

    test('it offers pacts first to those it likes', () {
      var s = world(turn: 30, soldiers: {'a': 5, 'b': 5, 'c': 5, 'd': 5});
      // b is the nearest; but d has been a friend.
      s = withIncidents(s, [for (var i = 0; i < 3; i++) Incident(IncidentKind.sharedWar, 'a', 'd', 30)]);
      s = at(s, DiplomaticStatus.war, 'a', 'c', since: 5); // busy at war: it wants a pact
      final after = play(s, medium);
      final offered = after.diplomacy.proposals.where((p) => p.from == 'a').map((p) => p.to).toList();
      expect(offered, isNotEmpty);
      expect(offered.first, 'd');
    });

    test('with a bad reputation an AI keeps its alliance instead of betraying', () {
      GameState allied(List<Incident> extra) {
        var s = world(turn: 40, soldiers: {'a': 30, 'b': 5, 'c': 0, 'd': 0});
        s = at(s, DiplomaticStatus.alliance, 'a', 'b', since: 1);
        return withIncidents(s, extra);
      }

      expect(play(allied(const []), medium).diplomacy.status('a', 'b'), DiplomaticStatus.peace); // betrays
      final mark = [Incident(IncidentKind.treatyBroken, 'a', 'c', 38)];
      expect(play(allied(mark), medium).diplomacy.status('a', 'b'), DiplomaticStatus.alliance);
    });

    test('classic answers do not look at incidents at all', () {
      final grudge = withIncidents(world(deep: false), hated);
      final calm = world(deep: false);
      for (final kind in ProposalKind.values) {
        final a = DiplomacyModule.prognosis(grudge, 'a', 'b', kind, profile: medium);
        final b = DiplomacyModule.prognosis(calm, 'a', 'b', kind, profile: medium);
        expect((a.yes, a.why, a.sum), (b.yes, b.why, b.sum));
      }
    });
  });

  group('saves', () {
    test('incidents and the option make the round trip, and old saves load', () {
      var s = world();
      s = DiplomacyRules.declareWar(s, 'a', 'b').state;
      final back = GameState.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);
      expect(back.diplomacyDeep, isTrue);
      expect(back.diplomacy.incidents, s.diplomacy.incidents);
      final plain = world(deep: false);
      final json = jsonDecode(jsonEncode(plain.toJson())) as Map<String, dynamic>;
      expect((json['diplomacy'] as Map).containsKey('incidents'), isFalse);
      expect(json.containsKey('diplomacyDeep'), isFalse);
      final old = GameState.fromJson(json);
      expect(old.diplomacyDeep, isFalse);
      expect(old.diplomacy.incidents, isEmpty);
    });

    test('an unknown kind of incident is skipped', () {
      final d = Diplomacy.fromJson({
        'incidents': [
          {'kind': 'cityTaken', 'actor': 'a', 'victim': 'b', 'turn': 3},
          {'kind': 'aKindOfTheFuture', 'actor': 'a', 'victim': 'b', 'turn': 3},
        ],
      });
      expect(d.incidents, hasLength(1));
    });

    test('the setup carries the option', () {
      expect(const GameSetup().diplomacy, DiplomacyMode.classic);
      expect(const GameSetup().toJson().containsKey('diplomacy'), isFalse);
      final deep = const GameSetup().copyWith(diplomacy: DiplomacyMode.deep);
      expect(GameSetup.fromJson(deep.toJson()).diplomacy, DiplomacyMode.deep);
      expect(GameSetup.fromJson(const {'levels': ['easy']}).diplomacy, DiplomacyMode.classic);
    });
  });

  group('games', () {
    /// Plays [turns] rounds of an all-AI game; returns the final state and the checksum of every round.
    (GameState, List<int>) run(int seed, int players, List<String> levels, int turns, {bool deep = true}) {
      TurnOrchestrator.verbose = false;
      GameRng.seed(seed);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: players, distance: StartDistance.near);
      final notifier = c.read(gameStateProvider.notifier);
      final ctl = c.read(gameControllerProvider);
      notifier.setDiplomacyDeep(deep);
      final ids = c.read(gameStateProvider).playerManager.playerIds.toList();
      for (var i = 0; i < ids.length; i++) {
        final level = AiDifficulty.byName(levels[i % levels.length])!;
        notifier.setAiPlayerProfile(ids[i], level.profile);
        if (!level.profile.handicap.isNone) {
          notifier.updateState(AiHandicap.applyAtStart(c.read(gameStateProvider), ids[i], level.profile.handicap));
        }
      }
      final sums = <int>[];
      for (var t = 0; t < turns; t++) {
        if (c.read(gameStateProvider).isGameOver) break;
        ctl.endTurn();
        sums.add(GameRecorder.checksum(c.read(gameStateProvider)));
      }
      return (c.read(gameStateProvider), sums);
    }

    test('a deep game is the same game twice', () {
      final a = run(11, 3, ['medium', 'hardRules', 'easy'], 120);
      final b = run(11, 3, ['medium', 'hardRules', 'easy'], 120);
      expect(a.$2, b.$2);
      expect(a.$1.diplomacy.incidents, b.$1.diplomacy.incidents);
    });

    test('smoke: three Medium players in a deep game, 150 rounds, and things are remembered', () {
      final (end, sums) = run(52, 3, ['medium'], 150);
      expect(sums, isNotEmpty);
      final seen = {for (final i in end.diplomacy.incidents) i.kind};
      // ignore: avoid_print
      print('rounds ${sums.length}, incidents kept ${end.diplomacy.incidents.length}, kinds $seen');
      expect(end.diplomacy.incidents, isNotEmpty);
      expect(end.diplomacyDeep, isTrue);
    });

    test('a classic game records nothing', () {
      final (end, _) = run(52, 3, ['medium'], 150, deep: false);
      expect(end.diplomacy.incidents, isEmpty);
      expect(end.diplomacyDeep, isFalse);
    });
  });
}
