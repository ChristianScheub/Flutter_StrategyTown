import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/agent_session.dart';
import 'package:game_core/src/agents/rule_based/ai_memory.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/ai_profile.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/agents/rule_based/strike_module.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

import 'missile_strike_test.dart' show at, battery, silo, unit, world;
import '../tool/counter_matrix_strikes.dart';

void main() {
  setUp(() => GameRng.seed(8));

  test('the Manhattan Project is a unique landmark and gates training only',
      () {
    final launcher = silo('a', 1);
    final city = CityCenter.create(at(0), ownerID: 'a').copyWith(level: 10);
    final project =
        Building.create(BuildingType.manhattanProject, at(2), ownerID: 'a');
    var state = world([], [city, launcher]).copyWith(research: {
      'a': PlayerResearch(completed: {'liquid_rockets', 'nuclear_weapons'}),
    });
    final riches = state
        .getPlayerResources('a')
        .add(ResourceType.food, 5000)
        .add(ResourceType.iron, 5000);
    state = state.updatePlayerResources('a', riches);

    ActionResult train(GameState s) =>
        TrainingRules.trainUnit(s, 'a', launcher.id, UnitType.nuclearWarhead);
    expect(train(state).error, ActionError.wonderMissing);
    expect(BuildRules.zoneError(state, 'a', project.type, at(2)), isNull);

    final built = state.copyWith(buildings: [city, launcher, project]);
    expect(BuildRules.zoneError(built, 'a', project.type, at(3)),
        ActionError.alreadyBuilt);
    final restored = GameState.fromJson(built.toJson());
    expect(restored.buildings.last.type, BuildingType.manhattanProject);
    final trained = train(restored);
    expect(trained.ok, isTrue);
    final stockpiled = trained.state;
    final warhead = stockpiled.units.single;
    final lostProject = stockpiled.withoutBuilding(project);
    expect(train(lostProject).error, ActionError.wonderMissing);
    expect(executeCommand(lostProject, Attack('a', warhead.id, at(25))).ok,
        isTrue);
  });

  test(
      'flat blast rounds health down for every side and records world reaction',
      () {
    final warhead = unit(UnitType.nuclearWarhead, 'a', 0);
    Unit hurt(String owner, int x, int health) {
      final tank = unit(UnitType.tank, owner, x);
      return tank.copyWith(
          combatCapability:
              tank.combatCapability!.copyWith(currentHealth: health));
    }

    final atNine = hurt('b', 6, 9);
    final atTen = hurt('a', 8, 10);
    final outside = hurt('b', 10, 10);
    final missile = unit(UnitType.icbm, 'b', 8);
    final civilian = unit(UnitType.farmer, 'b', 7);
    final city =
        CityCenter.create(at(7), ownerID: 'b').copyWith(currentHealth: 3);
    final state = world(
      [warhead, atNine, atTen, outside, civilian, missile],
      [silo('a', 0), city, battery(1), battery(-1), silo('b', 8)],
    ).copyWith(
      diplomacyDeep: true,
      diplomacy: Diplomacy().copyWith(defaultStatus: DiplomaticStatus.peace),
    );

    ActionResult strike(GameState s) =>
        executeCommand(s, Attack('a', warhead.id, at(7)));
    final hit = strike(state);
    expect(hit.ok, isTrue);
    final after = hit.state;
    expect(after.units.map((u) => (u.id, u.currentHealth)),
        [(atTen.id, 1), (outside.id, 10), (civilian.id, 5)]);
    expect(after.buildings.map((b) => b.id), state.buildings.map((b) => b.id));
    expect(after.buildings[1].currentHealth, 1);
    expect(after.toJson().keys.toSet(), state.toJson().keys.toSet());
    expect(after.diplomacy.incidents.map((i) => (i.actor, i.victim)),
        [('a', 'a'), ('a', 'b')]);
    expect(
        DiplomacyOpinion.of(after, 'b', 'a', memory: DiplomacyMemory.none)
            .value,
        -70);
    expect(
        DiplomacyOpinion.of(after, 'observer', 'a',
                memory: DiplomacyMemory.none)
            .value,
        -30);
    expect(
        strike(state.copyWith(diplomacyDeep: false)).state.diplomacy.incidents,
        isEmpty);
    final replay = strike(GameState.fromJson(state.toJson()));
    expect(GameRecorder.checksum(replay.state), GameRecorder.checksum(after));
    expect(GameState.fromJson(after.toJson()).units.last.currentHealth, 5);
  });

  test('implicit tile selection cannot launch a warhead', () {
    final warhead = unit(UnitType.nuclearWarhead, 'a', 0);
    final target = CityCenter.create(at(8), ownerID: 'b');
    final state = world([warhead], [silo('a', 0), target]);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(gameStateProvider.notifier);
    notifier.updateState(state);
    notifier.selectUnit(warhead.id);
    notifier.selectTile(target.position);
    expect(container.read(gameStateProvider).units, [warhead]);
    expect(container.read(gameStateProvider).buildings.last.currentHealth,
        target.currentHealth);
    expect(
        notifier.dispatch(Attack('a', warhead.id, target.position)).ok, isTrue);
  });

  test('ICBM reaches 49 tiles from its silo and is intercepted as ballistic',
      () {
    final missile = unit(UnitType.icbm, 'a', 0);
    final city = CityCenter.create(at(49), ownerID: 'b');
    final far = CityCenter.create(at(51), ownerID: 'b');
    final battery = CityBuilding.create(BuildingType.missileDefence, at(49, 1),
        ownerID: 'b');
    final state = world([missile], [silo('a', 0), city, far, battery]);
    expect(missile.spec.nuclearBlast, isFalse);
    expect(StrikeRules.interceptionFactor(state, city.position, missile, 'b'),
        0.85);
    expect(CombatRules.canAttack(state, missile, far.position), isFalse);
    expect(
        CombatRules.canAttack(
            state.copyWith(buildings: [city]), missile, city.position),
        isFalse);
    final shot = executeCommand(state, Attack('a', missile.id, city.position));
    expect(shot.ok, isTrue);
    expect(shot.state.units, isEmpty);
    expect(shot.state.buildings[1].currentHealth, lessThan(city.currentHealth));
    expect(shot.state.buildings[2].currentHealth, far.currentHealth);
    expect(strikeRows(5760).where((r) => r['unit'] == 'icbm'), hasLength(10));
  });

  test(
      'missile submarine can strike ships and cities at 12 and remains exposed',
      () {
    final sub = unit(UnitType.missileSubmarine, 'a', 0);
    final ship = unit(UnitType.cruiser, 'b', 12);
    final city = CityCenter.create(at(12), ownerID: 'b');
    final destroyer = unit(UnitType.destroyer, 'b', 2);
    final batteries = [
      for (final y in [-1, 1])
        CityBuilding.create(BuildingType.missileDefence, at(12, y),
            ownerID: 'b'),
    ];

    final sea = world([sub, ship, destroyer], batteries).copyWith(turn: 5);
    expect(sub.spec.capacity, 0);
    expect(sub.spec.nuclearBlast, isFalse);
    expect(StrikeRules.interceptionFactor(sea, ship.position, sub, 'b'),
        closeTo(0.4225, 0.00001));
    final strike = executeCommand(sea, Attack('a', sub.id, ship.position));
    expect(strike.ok, isTrue);
    final fired = strike.state.units.first;
    expect(fired.combatCapability!.exposedRound, sea.turn + 2);
    expect(
        StealthRules.isExposed(strike.state.copyWith(turn: 6), fired), isTrue);
    expect(
        StealthRules.isExposed(strike.state.copyWith(turn: 7), fired), isFalse);
    expect(
        CombatRules.canAttack(strike.state, destroyer, sub.position), isTrue);
    expect(strike.state.units.firstWhere((u) => u.id == ship.id).currentHealth,
        lessThan(ship.currentHealth));
    final shore =
        sea.copyWith(units: [sub, destroyer], buildings: [city, ...batteries]);
    final hit = executeCommand(shore, Attack('a', sub.id, city.position));
    expect(hit.ok, isTrue);
    expect(
        hit.state.buildings.first.currentHealth, lessThan(city.currentHealth));
  });

  test('only an advanced AI currently at war retaliates against a prior strike',
      () {
    final warhead = unit(UnitType.nuclearWarhead, 'a', 0);
    final city = CityCenter.create(at(10), ownerID: 'b');
    final firstStrike =
        world([warhead], [silo('a', 0), city]).copyWith(diplomacyDeep: true);
    final retaliate = firstStrike.copyWith(
        diplomacy: firstStrike.diplomacy.copyWith(incidents: [
      Incident(IncidentKind.nuclearStrike, 'b', 'a', 1),
    ]));
    final peace = retaliate.copyWith(
        diplomacy: retaliate.diplomacy
            .copyWith(defaultStatus: DiplomaticStatus.peace));
    int attacks(GameState state, ArsenalSkill skill) {
      final session = AgentSession(state, 'a');
      final profile = AiProfile.balanced.copyWith(arsenal: skill);
      final plan =
          AiPlan.decide(AiView(session.state, 'a'), AiMemory(), profile);
      StrikeModule(session, plan).run();
      return session.accepted['attack'] ?? 0;
    }

    expect(attacks(firstStrike, ArsenalSkill.advanced), 0);
    expect(attacks(retaliate, ArsenalSkill.basic), 0);
    expect(attacks(peace, ArsenalSkill.advanced), 0);
    expect(attacks(retaliate, ArsenalSkill.advanced), 1);
  });
}
