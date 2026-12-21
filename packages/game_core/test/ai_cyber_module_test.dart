import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/ai_threat.dart' show Posture;
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/agents/rule_based/cyber_module.dart';
import 'package:game_core/src/agents/rule_based/research_module.dart';
import 'package:test/test.dart';

/// What the computer players do with the hack (arsenal concept 6.5, stage 4): `CyberModule` hacks at `advanced` only, at the enemy that
/// leads in research, once a round and not within the cooldown; `cryptography` comes first at `basic` and up once a rival can hack; the data
/// centre is one more project of the architect of the research side.

Position pos(int x, int y) => Position(x: x, y: y);
const me = 'ai_player';
const known = {'computers', 'networks', 'cyber_warfare'};

Set<String> upToEra(int era) => {for (final t in TechTree.standard.technologies) if (t.era <= era) t.id};

/// The player 'ai_player' (a city, a library, two universities, a data centre when [dataCentre], the technologies [mine]) and the rivals
/// 'foe' and 'other' (cities far away, a library each, the technologies in [theirs], two universities researching for each of them), every
/// player at war with every other unless [peace]; round [turn].
GameState world({
  Set<String> mine = known,
  Map<String, Set<String>> theirs = const {'foe': {'networks'}, 'other': {'networks'}},
  bool dataCentre = true,
  bool peace = false,
  int turn = 40,
  List<Unit> units = const [],
  int stock = 100000000,
  Map<String, bool> idle = const {},
}) {
  final ids = [me, ...theirs.keys];
  final others = [for (var i = 0; i < theirs.length; i++) theirs.keys.elementAt(i)];
  final unis = {
    for (var i = 0; i < others.length; i++)
      others[i]: [for (var k = 0; k < 2; k++) Building.create(BuildingType.university, pos(60 + i * 40 + k, 3), ownerID: others[i])],
  };
  var s = GameState.empty().copyWith(
    playerManager: PlayerManager(players: {
      for (final id in ids) id: Player.ai(id: id, name: id, resources: ResourcesCollection.initial()),
    }),
    currentPlayerId: me,
    turn: turn,
    units: units,
    buildings: [
      Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: me),
      Building.create(BuildingType.library, pos(-2, -2), ownerID: me),
      Building.create(BuildingType.university, pos(-3, -2), ownerID: me),
      Building.create(BuildingType.university, pos(-4, -2), ownerID: me),
      Building.create(BuildingType.farm, pos(-3, 5), ownerID: me),
      Building.create(BuildingType.lumberCamp, pos(-4, 5), ownerID: me),
      Building.create(BuildingType.mine, pos(-5, 5), ownerID: me),
      if (dataCentre) Building.create(BuildingType.dataCentre, pos(2, -2), ownerID: me),
      for (var i = 0; i < others.length; i++) ...[
        Building.create(BuildingType.cityCenter, pos(60 + i * 40, 0), ownerID: others[i]),
        Building.create(BuildingType.library, pos(60 + i * 40, 2), ownerID: others[i]),
        ...unis[others[i]]!,
      ],
    ],
    research: {
      me: PlayerResearch(completed: mine),
      for (final o in others)
        o: PlayerResearch(
          completed: theirs[o]!,
          active: idle[o] == true ? const {} : {for (final u in unis[o]!) u.id: ActiveResearch('artificial_intelligence', 100)},
        ),
    },
  );
  if (!peace) s = s.withEveryoneAtWar();
  for (final id in ids) {
    var res = ResourcesCollection.empty();
    for (final t in ResourceType.values) {
      res = res.add(t, stock);
    }
    s = s.updatePlayerResources(id, res);
  }
  return s;
}

AiPlan planOf(GameState s, AiDifficulty level, [AiMemory? mem]) => AiPlan.decide(AiView(s, me), mem ?? AiMemory(), level.profile);

/// The module of [level] for one turn on [s]; returns the session (its state is the result).
AgentSession turn(GameState s, AiDifficulty level, {AiMemory? mem}) {
  final session = AgentSession(s, me);
  final memory = mem ?? AiMemory();
  CyberModule(session, planOf(s, level, memory), memory).run();
  return session;
}

int hacks(AgentSession session) => session.accepted['hack'] ?? 0;

/// The research hacked of [id] in [s] (0: not hacked).
int until(AgentSession session, String id) => session.state.researchOf(id).hackedUntil;

void main() {
  setUp(() => GameRng.seed(1));

  group('the dial', () {
    test('only the levels with advanced skill hack, the levels from basic guard their research', () {
      expect([for (final s in ArsenalSkill.values) s.hacks], [false, false, true]);
      expect([for (final s in ArsenalSkill.values) s.guardsResearch], [false, true, true]);
      // The levels of the game: Very easy and Easy none, Medium basic, Hard and up advanced.
      expect([for (final l in AiDifficulty.values) if (l.available) l.profile.arsenal.hacks], [false, false, false, true, true, true]);
      expect([for (final l in AiDifficulty.values) if (l.available) l.profile.arsenal.guardsResearch], [false, false, true, true, true, true]);
    });
  });

  group('the hack: who, when and how often', () {
    test('Very easy, Easy and Medium never hack, Hard and Very hard do', () {
      for (final level in [AiDifficulty.veryEasy, AiDifficulty.easy, AiDifficulty.medium]) {
        expect(hacks(turn(world(), level)), 0, reason: level.name);
      }
      for (final level in [AiDifficulty.hardRules, AiDifficulty.mediumEnhanced]) {
        expect(hacks(turn(world(), level)), 1, reason: level.name);
      }
    });

    test('it hacks the enemy that leads in research: the most technologies, then the lowest id', () {
      var s = world(theirs: {
        'foe': {'networks', 'a', 'b'},
        'other': {'networks', 'a', 'b', 'c', 'd'},
      });
      var session = turn(s, AiDifficulty.hardRules);
      expect(until(session, 'other'), 50, reason: 'the leader is hacked for ten rounds');
      expect(until(session, 'foe'), 0);
      // Equal strength: the lower id.
      s = world(theirs: {
        'other': {'networks', 'a'},
        'foe': {'networks', 'b'},
      });
      session = turn(s, AiDifficulty.hardRules);
      expect(until(session, 'foe'), 50);
      expect(until(session, 'other'), 0);
    });

    test('one hack a round: a second turn of the module in the same round finds the target in its cooldown and the other one is not hacked', () {
      final s = world();
      final mem = AiMemory();
      final session = turn(s, AiDifficulty.hardRules, mem: mem);
      expect(hacks(session), 1);
      CyberModule(session, planOf(session.state, AiDifficulty.hardRules, mem), mem).run();
      expect(hacks(session), 2, reason: 'the module runs once a turn; run twice it hacks the other enemy, never the same one');
      expect([until(session, 'foe'), until(session, 'other')].where((u) => u > 0), hasLength(2));
      CyberModule(session, planOf(session.state, AiDifficulty.hardRules, mem), mem).run();
      expect(hacks(session), 2, reason: 'both are in their cooldown');
    });

    test('the cooldown of eight rounds: again after eight rounds, not before', () {
      var session = turn(world(theirs: const {'foe': {'networks'}}), AiDifficulty.hardRules);
      expect(hacks(session), 1);
      for (final (round, expected) in [(41, 0), (47, 0), (48, 1)]) {
        final next = AgentSession(session.state.copyWith(turn: round), me);
        CyberModule(next, planOf(next.state, AiDifficulty.hardRules), AiMemory()).run();
        expect(hacks(next), expected, reason: 'round $round');
      }
    });

    test('no hack at a player that is not an enemy, that is offline or idle, or that is an ally', () {
      expect(hacks(turn(world(peace: true), AiDifficulty.hardRules)), 0, reason: 'at peace there is no enemy');
      expect(hacks(turn(world(theirs: const {'foe': <String>{}}), AiDifficulty.hardRules)), 0, reason: 'no networks: offline');
      expect(hacks(turn(world(idle: const {'foe': true, 'other': true}), AiDifficulty.hardRules)), 0, reason: 'nothing researches: nothing to slow');
      // An ally is no enemy even at war with everybody else.
      var s = world();
      s = s.copyWith(diplomacy: s.diplomacy.withRelation(me, 'foe', const Relation(DiplomaticStatus.alliance, since: 0)));
      final session = turn(s, AiDifficulty.hardRules);
      expect(until(session, 'foe'), 0);
      expect(until(session, 'other'), 50);
    });

    test('nothing without the data centre, without cyber_warfare, or without the price (and the reserve)', () {
      expect(hacks(turn(world(dataCentre: false), AiDifficulty.hardRules)), 0);
      expect(hacks(turn(world(mine: {'computers', 'networks'}), AiDifficulty.hardRules)), 0);
      final price = CyberRules.priceOf();
      final poor = world(stock: 0);
      for (final lack in price.keys) {
        var res = ResourcesCollection.empty();
        for (final e in price.entries) {
          res = res.add(e.key, e.key == lack ? e.value : e.value + 1000);
        }
        // The price exactly, without the reserve the module keeps back: not enough in any one resource.
        expect(hacks(turn(poor.updatePlayerResources(me, res), AiDifficulty.hardRules)), 0, reason: 'short of the reserve in ${lack.name}');
      }
      var rich = ResourcesCollection.empty();
      for (final e in price.entries) {
        rich = rich.add(e.key, e.value + 1000);
      }
      expect(hacks(turn(poor.updatePlayerResources(me, rich), AiDifficulty.hardRules)), 1);
    });

    test('a player that hacked it and was seen doing so stays an enemy for 30 rounds, at peace too', () {
      // The hack of round 38 runs until 48; the victim has cryptography, which names the author (a default game: no deep diplomacy).
      var s = world(peace: true, theirs: const {'foe': {'networks'}}, mine: {...known, 'cryptography'});
      s = s.copyWith(research: {...s.research, me: s.researchOf(me).copyWith(hackedUntil: 48, hackedBy: 'foe')});
      expect(s.diplomacyDeep, isFalse);
      final mem = AiMemory();
      var session = turn(s, AiDifficulty.hardRules, mem: mem);
      expect(mem.hackedBy, {'foe': 38});
      expect(until(session, 'foe'), 50, reason: 'it hacks back');
      // 30 rounds later the grudge is over (and the hack that named the author has long ended).
      final later = AgentSession(s.copyWith(turn: 38 + CyberModule.grudgeRounds), me);
      CyberModule(later, planOf(later.state, AiDifficulty.hardRules, mem), mem).run();
      expect(hacks(later), 0);
      // Below advanced nothing is written down and nothing happens.
      final basic = AiMemory();
      session = turn(s, AiDifficulty.medium, mem: basic);
      expect(basic.hackedBy, isEmpty);
      expect(hacks(session), 0);
    });

    /// 'foe' hacks the AI in round [at] (the real rule, the real price): a data centre and `cyber_warfare` for foe, the AI with [mine].
    GameState hackedByFoe(Set<String> mine, {int at = 40, bool deep = false}) {
      var s = world(peace: true, theirs: const {'foe': {'networks', 'computers', 'cyber_warfare'}}, mine: mine, turn: at);
      s = s.copyWith(
        diplomacyDeep: deep,
        buildings: [...s.buildings, Building.create(BuildingType.dataCentre, pos(62, 3), ownerID: 'foe')],
      );
      final r = CyberRules.hack(s, 'foe', me);
      expect(r.error, isNull);
      return r.state;
    }

    test('in a default game a hack that it sees with cryptography is written down and answered; the incident is not needed', () {
      final s = hackedByFoe({...known, 'cryptography'});
      expect(s.diplomacy.incidents, isEmpty, reason: 'no deep diplomacy: no incident is recorded');
      final mem = AiMemory();
      final session = turn(s, AiDifficulty.hardRules, mem: mem);
      expect(mem.hackedBy, {'foe': 40});
      expect(until(session, 'foe'), 50, reason: 'at peace with the culprit, it hacks back: a hack is no longer free');
    });

    test('without cryptography it does not see who did it: nothing is written down and there is no answer at peace', () {
      final s = hackedByFoe(known);
      expect(s.researchOf(me).hackedBy, 'foe', reason: 'the rule stores the author');
      final mem = AiMemory();
      final session = turn(s, AiDifficulty.hardRules, mem: mem);
      expect(mem.hackedBy, isEmpty);
      expect(hacks(session), 0);
    });

    test('the same hack in a deep game leaves the incident as well, and the answer is the same', () {
      final s = hackedByFoe({...known, 'cryptography'}, deep: true);
      expect(s.diplomacy.incidents.where((i) => i.kind == IncidentKind.cyberAttack), hasLength(1));
      final mem = AiMemory();
      expect(until(turn(s, AiDifficulty.hardRules, mem: mem), 'foe'), 50);
      expect(mem.hackedBy, {'foe': 40});
    });

    test('the author of a hack that is over is not written down: the AI is told while the hack runs', () {
      final s = hackedByFoe({...known, 'cryptography'});
      final over = s.copyWith(turn: 50);
      final mem = AiMemory();
      turn(over, AiDifficulty.hardRules, mem: mem);
      expect(mem.hackedBy, isEmpty, reason: 'the hack ended in round 50: the AI was not told in time');
    });

    test('it hacks only rivals it knows: with fog of war those in sight, the research of the others is not looked at', () {
      final fog = world().copyWith(fogOfWar: true);
      expect(hacks(turn(fog, AiDifficulty.hardRules)), 0, reason: 'the rivals stand 60 and 100 tiles away: nobody is in sight');
      // A unit of 'other' stands within sight of the capital: only that player is known, and it is the one that is hacked.
      final scout = UnitFactory.createUnit(UnitType.architect, pos(5, 0), ownerID: 'other');
      final seen = fog.copyWith(units: [...fog.units, scout]);
      final session = turn(seen, AiDifficulty.hardRules);
      expect(until(session, 'other'), 50);
      expect(until(session, 'foe'), 0, reason: 'foe leads in research here, but it is not in sight');
      // The same world without fog: both are known and the leader is picked.
      expect(until(turn(world(theirs: {'foe': {'networks', 'a', 'b'}, 'other': {'networks'}}), AiDifficulty.hardRules), 'foe'), 50);
      expect(until(turn(world(theirs: {'foe': {'networks', 'a', 'b'}, 'other': {'networks'}}).copyWith(fogOfWar: true, units: [scout]), AiDifficulty.hardRules), 'foe'), 0);
    });

    test('a rival it has not seen but that hacked it (named by cryptography) is known while the hack runs, and answered', () {
      final s = hackedByFoe({...known, 'cryptography'}).copyWith(fogOfWar: true);
      expect(CyberRules.knownRivals(s, me), {'foe'});
      expect(until(turn(s, AiDifficulty.hardRules), 'foe'), 50);
    });

    group('under threat', () {
      List<Unit> tanks(String owner, int n) =>
          [for (var i = 0; i < n; i++) UnitFactory.createUnit(UnitType.tank, pos(4 + i % 3, 4 + i ~/ 3), ownerID: owner)];

      test('a Hard player with enemy fighters at its city does not pay for a hack: the price is the iron of the defence', () {
        final calm = world(theirs: const {'foe': {'networks'}});
        expect(planOf(calm, AiDifficulty.hardRules).posture, isNot(Posture.defensive));
        expect(hacks(turn(calm, AiDifficulty.hardRules)), 1);
        final threatened = world(theirs: const {'foe': {'networks'}}, units: tanks('foe', 6));
        expect(planOf(threatened, AiDifficulty.hardRules).posture, Posture.defensive, reason: 'the test world is a threat: the AI feels it');
        final session = turn(threatened, AiDifficulty.hardRules);
        expect(hacks(session), 0);
        expect(until(session, 'foe'), 0);
        // Its stores are untouched: nothing was paid.
        expect(session.state.getPlayerResources(me), threatened.getPlayerResources(me));
      });

      test('the grudge is still written down under threat, and the hack comes when the threat is over', () {
        var s = world(theirs: const {'foe': {'networks'}}, mine: {...known, 'cryptography'}, units: tanks('foe', 6));
        s = s.copyWith(research: {...s.research, me: s.researchOf(me).copyWith(hackedUntil: 48, hackedBy: 'foe')});
        final mem = AiMemory();
        expect(hacks(turn(s, AiDifficulty.hardRules, mem: mem)), 0);
        expect(mem.hackedBy, {'foe': 38}, reason: 'it noted who did it, and paid nothing');
        // The same player without the fighters hacks back.
        final quiet = s.copyWith(units: const []);
        expect(until(turn(quiet, AiDifficulty.hardRules, mem: AiMemory()), 'foe'), 50);
      });

      test('Very easy, Easy and Medium still never hack, threatened or not', () {
        final threatened = world(units: tanks('foe', 6));
        for (final level in [AiDifficulty.veryEasy, AiDifficulty.easy, AiDifficulty.medium]) {
          expect(hacks(turn(threatened, level)), 0, reason: level.name);
          expect(hacks(turn(world(), level)), 0, reason: level.name);
        }
      });
    });

    test('a refused hack is no crash: the module asks the rule first', () {
      final s = world();
      final session = AgentSession(s, me);
      final mem = AiMemory();
      CyberModule(session, planOf(s, AiDifficulty.hardRules, mem), mem).run();
      expect(session.rejected.keys.where((k) => k.startsWith('hack')), isEmpty);
    });
  });

  group('the research choice', () {
    GameState researching(Set<String> done, {Map<String, Set<String>> theirs = const {'foe': {'networks'}}}) =>
        world(mine: done, theirs: theirs, dataCentre: false);

    String? firstPick(GameState s, AiDifficulty level) {
      final session = AgentSession(s, me);
      final mem = AiMemory();
      ResearchModule(session, mem, planOf(s, level, mem)).run();
      final active = session.state.researchOf(me).active.values.map((a) => a.techId).toList();
      return active.isEmpty ? null : active.first;
    }

    // A player with everything of eras I to V and the first of era VI, so that only the ones after `networks` are left to pick.
    final base = {...upToEra(5), 'computers', 'networks'};
    final economy = {...base, 'automation', 'precision_agriculture', 'smart_grid', 'smart_logistics', 'additive_manufacturing', 'vertical_farming', 'artificial_intelligence'};

    test('the bonus is 200 for cryptography and 100 for firewalls once a rival can hack, 3 for cyber_warfare at the level that hacks', () {
      final quiet = world(mine: known, theirs: const {'foe': {'networks'}});
      final threat = world(mine: known, theirs: const {'foe': {'networks', 'cyber_warfare'}});
      int bonus(GameState s, ArsenalSkill skill, String id) => CyberModule.researchBonus(s, me, skill, id);
      expect([for (final id in ['cryptography', 'firewalls', 'cyber_warfare', 'robotics']) bonus(quiet, ArsenalSkill.advanced, id)], [0, 0, 3, 0]);
      expect([for (final id in ['cryptography', 'firewalls', 'cyber_warfare', 'robotics']) bonus(threat, ArsenalSkill.advanced, id)], [200, 100, 3, 0]);
      expect([for (final id in ['cryptography', 'firewalls', 'cyber_warfare']) bonus(threat, ArsenalSkill.basic, id)], [200, 100, 0]);
      expect([for (final id in ['cryptography', 'firewalls', 'cyber_warfare']) bonus(threat, ArsenalSkill.none, id)], [0, 0, 0], reason: 'Very easy and Easy choose as before');
    });

    test('a rival with cyber_warfare puts cryptography first from Medium up (Easy follows the list)', () {
      final threatened = researching(economy, theirs: const {'foe': {'networks', 'cyber_warfare'}});
      for (final level in [AiDifficulty.medium, AiDifficulty.hardRules, AiDifficulty.mediumEnhanced]) {
        expect(firstPick(threatened, level), 'cryptography', reason: level.name);
      }
      // Easy follows the list (the bonus is not asked of the level `none`); Very easy does not research at all.
      expect(firstPick(threatened, AiDifficulty.easy), 'robotics');
      expect(firstPick(threatened, AiDifficulty.veryEasy), isNull);
      // Without a rival that can hack, the list decides.
      expect(firstPick(researching(economy), AiDifficulty.medium), 'robotics');
    });

    test('with cryptography done the next of a threatened player is firewalls', () {
      final threatened = researching({...economy, 'cryptography'}, theirs: const {'foe': {'networks', 'cyber_warfare'}});
      expect(firstPick(threatened, AiDifficulty.medium), 'firewalls');
    });

    test('the levels that hack research cyber_warfare before robotics; Medium keeps the list', () {
      expect(firstPick(researching(economy), AiDifficulty.hardRules), 'cyber_warfare');
      expect(firstPick(researching(economy), AiDifficulty.mediumEnhanced), 'cyber_warfare');
      expect(firstPick(researching(economy), AiDifficulty.medium), 'robotics');
      // But never ahead of the economy of the era.
      expect(firstPick(researching(base), AiDifficulty.hardRules), 'automation');
    });
  });

  group('the data centre', () {
    GameState withArchitect({Set<String> mine = known}) =>
        world(mine: mine, dataCentre: false, units: [UnitFactory.createUnit(UnitType.architect, pos(1, -1), ownerID: me)]);

    bool builds(AiDifficulty level, {Set<String> mine = known, int rounds = 8}) {
      var s = withArchitect(mine: mine);
      final session = AgentSession(s, me);
      final mem = AiMemory();
      for (var round = 0; round < rounds; round++) {
        ResearchModule(session, mem, planOf(session.state, level, mem)).run();
        mem.homeBusy.clear();
        session.state = session.state.copyWith(units: session.state.units.map((u) => u.resetActions()).toList());
      }
      return session.state.buildings.any((b) => b.ownerID == me && b.type == BuildingType.dataCentre);
    }

    test('the levels that hack build it once cyber_warfare is done; the others do not, and not before the technology', () {
      expect(builds(AiDifficulty.hardRules), isTrue);
      expect(builds(AiDifficulty.mediumEnhanced), isTrue);
      expect(builds(AiDifficulty.medium), isFalse);
      expect(builds(AiDifficulty.easy), isFalse);
      expect(builds(AiDifficulty.hardRules, mine: {'computers', 'networks'}), isFalse, reason: 'cyber_warfare is not done');
    });

    test('one is enough: with a data centre standing the module wants none, and wantsDataCentre follows the rule', () {
      final s = world(mine: known, dataCentre: true);
      expect(CyberModule.wantsDataCentre(s, me, ArsenalSkill.advanced), isFalse);
      final none = world(mine: known, dataCentre: false);
      expect(CyberModule.wantsDataCentre(none, me, ArsenalSkill.advanced), isTrue);
      expect(CyberModule.wantsDataCentre(none, me, ArsenalSkill.basic), isFalse);
      expect(CyberModule.wantsDataCentre(world(mine: {'cyber_warfare'}, dataCentre: false), me, ArsenalSkill.advanced), isFalse,
          reason: 'computers opens the building');
    });
  });

  group('the whole turn', () {
    test('a Hard player with everything in place hacks in its turn, a Medium player does not', () {
      final s = world();
      for (final (level, expected) in [(AiDifficulty.hardRules, 1), (AiDifficulty.medium, 0), (AiDifficulty.easy, 0)]) {
        final session = AgentSession(s, me);
        RuleBasedAgent(profile: level.profile).playTurn(session);
        expect(hacks(session), expected, reason: level.name);
      }
    });
  });
}
