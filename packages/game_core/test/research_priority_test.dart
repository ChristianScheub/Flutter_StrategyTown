import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/research_module.dart';
import 'package:test/test.dart';

/// The research choice of the computer players with the technologies of the arsenal concept (K-20, N-08): every technology of the tree has
/// an entry in `ResearchModule.priority` or a place on the written list of those left to the default, and a player of Medium or higher
/// researches the economy of era VI in the order of the list. Written relative to what is merged: every stage appends its ids.

/// The technologies that have **no** entry in `priority` on purpose, and so are researched last, the cheapest first (the score of
/// 1000 plus the cost): the dam (it comes with the flood response), the sea barriers, the mines and the minesweeper and the cruiser (the
/// comment of `ResearchModule.priority`: not researched on purpose), the flak cruiser and the patrol bomber. A new technology is not
/// added here to silence the test: it gets an entry in `priority` in a sensible place, or a reason here.
const leftToDefault = <String>{
  'agi_1', 'agi_2', // Capstones are the last picks, with payment protected by AiPlan.
  'hydraulics', // researched when a flood is announced or a river is near (`EventResponse`), else as a late one
  'harbour_defences',
  'naval_mines',
  'minesweeping',
  'steel_hulls',
  'submarines', // stage 2: the AI weights it and `sonar` when it has seen a stealth unit (PR 2.4); until then both come last
  'sonar',
  'air_defence_at_sea',
  'maritime_patrol',
  'jet_engines', // Stage 13 leaves jet research to the standard fallback.
  'strategic_bombing',
  'nuclear_weapons', // Strategic preferences are applied only for the corresponding arsenal skills.
  'intercontinental_missiles',
  'submarine_launched_missiles',
};

/// The order of the ten technologies of stage 3 in `priority`: the economy first (computers opens the era), then the science, then the army.
const eraSixOrder = [
  'computers', 'automation', 'precision_agriculture', 'smart_grid', 'smart_logistics', 'additive_manufacturing',
  'vertical_farming', 'networks', 'artificial_intelligence', 'robotics',
];

/// The order of the three technologies of the cyber branch (stage 4) in `priority`: `cryptography`, `cyber_warfare`, `firewalls`.
const cyberOrder = ['cryptography', 'cyber_warfare', 'firewalls'];

Position pos(int x, int y) => Position(x: x, y: y);
const me = 'ai_player';
const foe = 'player';

Set<String> upToEra(int era) => {for (final t in TechTree.standard.technologies) if (t.era <= era) t.id};

/// 'ai_player' with a city, a library, [universities] universities and plenty of everything; [done] researched.
GameState world({required Set<String> done, int universities = 1}) {
  var s = GameState.empty().withEveryoneAtWar().copyWith(
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: me,
    turn: 400,
    buildings: [
      Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: me),
      Building.create(BuildingType.cityCenter, pos(60, 0), ownerID: foe),
      Building.create(BuildingType.farm, pos(-3, 5), ownerID: me),
      Building.create(BuildingType.lumberCamp, pos(-4, 5), ownerID: me),
      Building.create(BuildingType.mine, pos(-5, 5), ownerID: me),
      Building.create(BuildingType.library, pos(-2, -2), ownerID: me),
      for (var i = 0; i < universities; i++) Building.create(BuildingType.university, pos(-3 - i, -2), ownerID: me),
    ],
    research: {me: PlayerResearch(completed: done)},
  );
  var res = s.getPlayerResources(me);
  for (final t in ResourceType.values) {
    res = res.add(t, 900000000);
  }
  return s.updatePlayerResources(me, res);
}

/// The technology that the module starts first for a player of [level] in [s] (null when it starts none).
String? firstPick(GameState s, AiDifficulty level) {
  final session = AgentSession(s, me);
  final mem = AiMemory();
  ResearchModule(session, mem, AiPlan.decide(AiView(session.state, me), mem, level.profile)).run();
  final active = session.state.researchOf(me).active.values.map((a) => a.techId).toList();
  return active.isEmpty ? null : active.first;
}

void main() {
  setUp(() => GameRng.seed(1));
  final tree = TechTree.standard;
  const priority = ResearchModule.priority;

  test('a player that plays to win leaves mastery alone in the last era while technologies are open', () {
    GameState at() {
      final s = world(done: {...upToEra(5), 'computers'}, universities: 2);
      return s.copyWith(researchVictory: true, units: [
        for (var i = 0; i < 6; i++) UnitFactory.createUnit(UnitType.soldierTroop, pos(-8, i), ownerID: me),
      ]);
    }

    int mastery(AiDifficulty level) {
      final s = at();
      expect(EraRules.eraOf(s, me), 6);
      final session = AgentSession(s, me);
      final mem = AiMemory();
      ResearchModule(session, mem, AiPlan.decide(AiView(session.state, me), mem, level.profile)).run();
      return session.state.researchOf(me).masteryActive.length;
    }

    expect(mastery(AiDifficulty.hardRules), 0);
    expect(mastery(AiDifficulty.medium), greaterThan(0), reason: 'Medium does not race');
    AiExperiment.offFor['raceFocus'] = {me};
    addTearDown(AiExperiment.offFor.clear);
    expect(mastery(AiDifficulty.hardRules), greaterThan(0));
  });

  group('the list', () {
    test('every entry is a technology of the tree, once', () {
      expect(priority.toSet().length, priority.length, reason: 'an id twice in the list');
      for (final id in priority) {
        expect(tree.byId(id), isNotNull, reason: id);
      }
    });

    test('a technology is on the list or on the written list of those left to the default: a new one cannot be forgotten', () {
      final unlisted = {for (final t in tree.technologies) if (!priority.contains(t.id)) t.id};
      expect(unlisted.difference(leftToDefault), isEmpty,
          reason: 'a technology of the tree has no entry in ResearchModule.priority and is not on the list of those left to the default: '
              'add it to the priority in a sensible place (K-20)');
      for (final id in leftToDefault) {
        expect(tree.byId(id), isNotNull, reason: id);
        expect(priority, isNot(contains(id)), reason: '$id is on the list and on the written list of those left to the default');
      }
    });

    test('the cyber branch of stage 4 comes after the ten of stage 3: the defence, then the attack, then the second wall', () {
      int at(String id) => priority.indexOf(id);
      for (final id in cyberOrder) {
        expect(at(id), isNonNegative, reason: id);
        expect(at(id), greaterThan(at('robotics')), reason: id);
      }
      for (var i = 1; i < cyberOrder.length; i++) {
        expect(at(cyberOrder[i]), greaterThan(at(cyberOrder[i - 1])), reason: '${cyberOrder[i - 1]} before ${cyberOrder[i]}');
      }
    });

    test('era VI: the economy first, then the science that builds on it, then the army; computers opens everything', () {
      int at(String id) => priority.indexOf(id);
      final order = eraSixOrder;
      for (final id in order) {
        expect(at(id), isNonNegative, reason: id);
      }
      for (var i = 1; i < order.length; i++) {
        expect(at(order[i]), greaterThan(at(order[i - 1])), reason: '${order[i - 1]} before ${order[i]}');
      }
      // Every technology of the economy branch of era VI is ranked before the first of the science branch beyond computers.
      for (final t in tree.technologies) {
        if (t.era == 6 && t.branch == TechBranch.economy) expect(at(t.id), lessThan(at('networks')), reason: t.id);
      }
    });
  });

  group('what a player of Medium or higher researches in era VI', () {
    final levels = {
      'Medium': AiDifficulty.medium,
      'Hard': AiDifficulty.hardRules,
      'Very hard': AiDifficulty.mediumEnhanced,
    };

    for (final e in levels.entries) {
      test('${e.key}: computers first, then the economy before networks, whatever else is open', () {
        // The player has everything of eras I to V: era VI is open and only `computers` is available there.
        var done = upToEra(5);
        var s = world(done: done);
        expect(firstPick(s, e.value), 'computers');
        // The order the list asks for, taking each pick as done in turn (the module starts one research per idle university).
        final picks = <String>[];
        for (var i = 0; i < 10; i++) {
          s = world(done: done);
          final id = firstPick(s, e.value)!;
          picks.add(id);
          done = {...done, id};
        }
        expect(picks.toSet().length, picks.length, reason: 'no technology twice');
        // The levels that hack (stage 4) take `cyber_warfare` before `robotics`: it is their tenth pick (`CyberModule.researchBonus`).
        expect(picks, e.value.profile.arsenal.hacks ? [...eraSixOrder.take(9), 'cyber_warfare'] : eraSixOrder);
      });
    }

    test('a player that cannot pay starts nothing: the research waits for the money', () {
      var s = world(done: upToEra(5));
      // Nothing left but a little: not even computers is affordable (the module never starts what it cannot pay).
      var res = s.getPlayerResources(me);
      s = s.updatePlayerResources(me, res.subtractMultiple({for (final t in ResourceType.values) t: res.getAmount(t) - 100}));
      expect(firstPick(s, AiDifficulty.hardRules), isNull);
    });
  });
}
