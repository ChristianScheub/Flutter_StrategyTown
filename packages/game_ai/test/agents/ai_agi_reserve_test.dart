import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:game_core/testing/covert.dart' as fixture;
import 'package:game_core/testing/cyber.dart' show me, world;
import 'package:test/test.dart';

import '../support/covert.dart' as fixture;
import '../support/cyber.dart' show planOf, turn;

/// Exercise the purchase policy installed by the real turn pipeline, before
/// the first module can change the treasury or the set of available trainers.
/// A session that asks the policy about [requests] at the first command it is in force for; the answers go to
/// [decisions].
PlayerSession _purchaseProbe(GameState state, List<GameCommand> requests, List<bool> decisions) =>
    PlayerSession(state, me, permits: (session, command) {
      if (decisions.isEmpty) {
        final check = session.allowsPurchase;
        if (check != null) {
          for (final request in requests) {
            decisions.add(check(request, null));
          }
        }
      }
      return PlayerSession.usualPermits(session, command);
    });

void main() {
  final ordinary = TechTree.standard.technologies.where((t) => t.era == 6 && t.tradable).map((t) => t.id).toSet();
  test('all purchase paths guard the active chapter during a complete Hard turn', () {
    GameRng.seed(39);
    final all = {for (final t in TechTree.standard.technologies) if (t.tradable) t.id};
    final architect = UnitFactory.createUnit(UnitType.architect, const Position(x: 0, y: 1), ownerID: me);
    final base = world(mine: all, stock: 10000, turn: 320, peace: true, units: [architect]);
    final trainers = {
      BuildingType.barracks: UnitType.tank,
      BuildingType.airfield: UnitType.fighter,
      BuildingType.harbour: UnitType.cruiser,
      BuildingType.missileSilo: UnitType.v2Rocket,
    };
    final sites = [for (final (i, type) in trainers.keys.indexed)
      Building.create(type, Position(x: 1, y: i), ownerID: me)];
    final state = base.copyWith(buildings: [...base.buildings, ...sites]);
    final requests = [
      for (final site in sites) TrainUnit(me, site.id, trainers[site.type]!),
      UpgradeBuilding(me, sites.first.id),
      BuildWithUnit(me, architect.id, BuildingType.defensiveTower),
      const BuildAt(me, BuildingType.wall, Position(x: 3, y: 1)),
      BuildOnWater(me, architect.id, BuildingType.dam, const Position(x: 0, y: 2)),
    ];
    final agent = RuleBasedAgent(profile: AiDifficulty.hardRules.profile);
    final decisions = <bool>[];
    final session = _purchaseProbe(state, requests, decisions);
    agent.playTurn(session, AiDirective.free);
    expect(agent.lastPhase, isNot(AiPhase.defend));
    expect(decisions, List.filled(requests.length, false));
    expect(session.allowsPurchase, isNull);
    for (final resource in TechTree.standard.byId('agi_1')!.cost.keys) {
      expect(session.real.getPlayerResources(me).getAmount(resource), greaterThanOrEqualTo(10000), reason: resource.name);
    }
    final defence = fixture.planOf(fixture.recording(state, me), ArsenalSkill.advanced, phase: AiPhase.defend);
    expect(defence.canSpend(AiView(state, me), const {ResourceType.wood: 20}), isTrue);
  });

  test('without research victory, keep normal research and military spending even with chapter funds', () {
    final ordinary = {for (final t in TechTree.standard.technologies) if (t.tradable) t.id};
    for (final techs in [ordinary, {...ordinary, 'agi_1'}, {...ordinary}..remove('main_battle_tank')]) {
      final state = world(mine: techs, stock: 3000000, turn: 320).copyWith(researchVictory: false);
      final memory = AiMemory();
      final session = PlayerSession(state, me);
      final plan = planOf(state, AiDifficulty.hardRules, memory);
      final view = AiView(state, me);
      expect(AiPlan.agiReserve(view, plan.profile), isEmpty);
      expect(plan.canSpend(view, const {ResourceType.iron: 2500000}), isTrue);
      if (techs.contains('main_battle_tank')) {
        final chapter = techs.contains('agi_1') ? 'agi_2' : 'agi_1';
        expect(ResearchRules.available(state, me).map((t) => t.id), contains(chapter));
      }
      ResearchModule(TurnContext.forPlan(session, memory, plan)).run();
      final started = session.real.researchOf(me).active.values.map((r) => r.techId);
      if (identical(techs, ordinary)) expect(started, contains('agi_1'));
      expect(started, isNot(contains('agi_2')));
      if (!techs.contains('main_battle_tank')) expect(started, contains('main_battle_tank'));
    }
  });

  test('a funded Hard economy researches both chapters and wins without a scripted purchase', () {
    final all = {for (final t in TechTree.standard.technologies) if (t.tradable) t.id};
    var state = world(mine: all, stock: 3000000, turn: 320);
    final memory = AiMemory();
    for (final id in ['agi_1', 'agi_2']) {
      final session = PlayerSession(state, me);
      ResearchModule(TurnContext.forPlan(session, memory, planOf(state, AiDifficulty.hardRules, memory))).run();
      state = session.state;
      expect(state.researchOf(me).active.values.map((a) => a.techId), contains(id));
      for (var i = 0; i < 18 && !state.researchOf(me).completed.contains(id); i++) {
        state = ResearchRules.advance(state).copyWith(turn: state.turn + 1);
      }
      expect(state.researchOf(me).completed, contains(id));
    }
    expect(state.victoryKind, VictoryKind.research);
    expect(state.winnerIds, [me]);
  });

  test('AGI reserves are derived, released on payment, and absent on Easy', () {
    final s = world(mine: ordinary, stock: 10000);
    final v = AiView(s, me);
    expect(AiPlan.agiReserve(v, AiDifficulty.easy.profile), isEmpty);
    expect(AiPlan.agiReserve(v, AiDifficulty.medium.profile), TechTree.standard.byId('agi_1')!.cost);
    final paid = s.copyWith(research: {me: PlayerResearch(completed: ordinary, active: const {'u': ActiveResearch('agi_1', 3)})});
    expect(AiPlan.agiReserve(AiView(paid, me), AiDifficulty.hard.profile), isEmpty);
    final second = world(mine: {...ordinary, 'agi_1'}, stock: 10000, theirs: const {'foe': {'agi_1'}});
    final view = AiView(second, me);
    final plan = planOf(second, AiDifficulty.hard);
    expect(AiPlan.agiReserve(view, plan.profile), TechTree.standard.byId('agi_2')!.cost);
    expect(plan.canSpend(view, const {ResourceType.wood: 20}), isFalse);
    expect(plan.canSpend(view, const {ResourceType.food: 20}), isTrue);
    expect(plan.canSpend(view, const {ResourceType.wood: 20}, against: 'foe'), isTrue);
    expect(AiPlan.agiReserve(AiView(second.copyWith(researchVictory: false), me), plan.profile), isEmpty);
  });

  test('hunt and siege favour a known final chapter rival only at war', () {
    final base = world();
    final id = base.researchOf('other').active.keys.first;
    final s = base.copyWith(research: {
      ...base.research,
      'other': PlayerResearch(completed: const {'agi_1'}, active: {id: const ActiveResearch('agi_2', 4)}),
    });
    final sites = AiPlan.researchSites(AiView(s, me), 'other', const Position(x: 100, y: 2));
    expect(sites.first.type, BuildingType.library);
    expect(sites.where((b) => b.type == BuildingType.university), hasLength(2));
    final goals = s.buildings.where((b) => b.type == BuildingType.cityCenter && b.ownerID != me).toList();
    expect(goals, hasLength(2));
    final off = s.copyWith(researchVictory: false);
    expect(planOf(off, AiDifficulty.hardRules).raceTargets(AiView(off, me), goals), goals);
    final plan = planOf(s, AiDifficulty.medium);
    expect(plan.raceTargets(AiView(s, me), goals).single.ownerID, 'other');
    expect(planOf(s, AiDifficulty.easy).raceTargets(AiView(s, me), goals), goals);
    expect(plan.raceTargets(AiView(s.copyWith(diplomacy: Diplomacy().copyWith(defaultStatus: DiplomaticStatus.peace)), me), goals), goals);
    expect(plan.raceTargets(AiView(s, me), [goals.first]), [goals.first]);
  });

  test('Hard pays for a hack and missile below its reserve against an AGI II rival', () {
    final base = world(mine: {...ordinary, 'agi_1', 'liquid_rockets'}, stock: 500000,
        theirs: const {'foe': {'agi_1'}}, turn: 41);
    final silo = Building.create(BuildingType.missileSilo, const Position(x: 54, y: 0), ownerID: me);
    final university = base.researchOf('foe').active.keys.first;
    final s = base.copyWith(buildings: [...base.buildings, silo], research: {
      ...base.research,
      'foe': PlayerResearch(completed: const {'networks', 'agi_1'}, active: {university: const ActiveResearch('agi_2', 4)}),
    });
    final plan = planOf(s, AiDifficulty.hard);
    expect(plan.canSpend(AiView(s, me), CyberRules.priceOf()), isFalse);
    expect(CyberRules.check(s, me, 'foe'), isNull);
    final session = turn(s, AiDifficulty.hard);
    expect(session.state.researchOf('foe').hackedUntil, greaterThan(s.turn));
    StrikeModule(TurnContext.forPlan(session, AiMemory(), plan)).run();
    expect(session.state.units.where((u) => u.ownerID == me && u.spec.expendable), hasLength(1));
  });

  test('surplus food covers a chapter deficit even above ordinary market targets', () {
    final s = world(mine: ordinary, stock: 10000);
    final market = Building.create(BuildingType.market, const Position(x: 0, y: 1), ownerID: me);
    final session = PlayerSession(s.copyWith(buildings: [...s.buildings, market]), me);
    TradeModule(TurnContext(session, AiMemory(), AiProfile.balanced), reserve: TechTree.standard.byId('agi_1')!.cost).run();
    expect(session.state.getPlayerResources(me).getAmount(ResourceType.wood), greaterThan(10000));
    for (final t in [ResourceType.iron, ResourceType.stone]) {
      expect(session.state.getPlayerResources(me).getAmount(t), greaterThanOrEqualTo(10000));
    }
  });

  test('the market sells surplus without selling the next AGI payment', () {
    final s = world(mine: ordinary, stock: 0);
    final cost = TechTree.standard.byId('agi_1')!.cost;
    final wood = cost[ResourceType.wood]!;
    final market = Building.create(BuildingType.market, const Position(x: 0, y: 1), ownerID: me);
    final state = s.copyWith(buildings: [...s.buildings, market]).updatePlayerResources(
        me, ResourcesCollection.empty().add(ResourceType.wood, wood + 2000));
    final session = PlayerSession(state, me);
    TradeModule(TurnContext(session, AiMemory(), AiProfile.balanced), reserve: cost).run();
    expect(session.state.getPlayerResources(me).getAmount(ResourceType.wood), inInclusiveRange(wood, wood + 1999));
  });

  test('a recent alliance is binding until AGI II starts, then Hard leaves and declares war', () {
    final base = world(peace: true, turn: 41);
    final allied = base.copyWith(diplomacy: base.diplomacy.withRelation(me, 'foe', const Relation(DiplomaticStatus.alliance, since: 40)));
    expect(DiplomacyRules.leaveAlliance(allied, me).error, ActionError.allianceLocked);
    final racing = allied.copyWith(research: {...allied.research,
      'foe': const PlayerResearch(completed: {'agi_1'}, active: {'u': ActiveResearch('agi_2', 4)})});
    expect(DiplomacyRules.leaveAlliance(racing, me).ok, isTrue);
    expect(DiplomacyRules.leaveAlliance(racing.copyWith(researchVictory: false), me).error, ActionError.allianceLocked);
    final off = PlayerSession(racing.copyWith(researchVictory: false), me);
    DiplomacyModule(TurnContext(off, AiMemory(), AiDifficulty.hardRules.profile)).run();
    expect(DiplomacyRules.atWar(off.state, me, 'foe'), isFalse);
    expect(off.state.diplomacy.relation(me, 'foe').status, DiplomaticStatus.alliance);
    final session = PlayerSession(racing, me);
    DiplomacyModule(TurnContext(session, AiMemory(), AiDifficulty.hard.profile)).run();
    expect(DiplomacyRules.atWar(session.state, me, 'foe'), isTrue);
    final finished = racing.copyWith(research: {'foe': const PlayerResearch(completed: {'agi_1','agi_2'})});
    expect(finished.winnerIds, ['foe']);
  });
}
