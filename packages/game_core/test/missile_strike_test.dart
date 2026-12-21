import 'package:game_core/game_core.dart';
import 'package:test/test.dart';
import 'package:game_core/src/agents/agent_session.dart';
import 'package:game_core/src/agents/rule_based/ai_memory.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/ai_profile.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/agents/rule_based/strike_module.dart';

import '../tool/counter_matrix_strikes.dart';

Position at(int x, [int y = 0]) => Position(x: x, y: y);

MissileSilo silo(String owner, int x) =>
    MissileSilo(id: 'silo$owner', position: at(x), ownerID: owner);
Unit unit(UnitType type, String owner, int x) =>
    UnitFactory.createUnit(type, at(x), ownerID: owner);
Building battery(int y) =>
    CityBuilding.create(BuildingType.missileDefence, at(7, y), ownerID: 'b');

GameState world(List<Unit> units, List<Building> buildings) =>
    GameState.empty().copyWith(
      diplomacy: Diplomacy().copyWith(defaultStatus: DiplomaticStatus.war),
      playerManager: PlayerManager(players: {
        for (final id in ['a', 'b'])
          id: Player.ai(
              id: id, name: id, resources: ResourcesCollection.initial()),
      }),
      currentPlayerId: 'a',
      units: units,
      buildings: buildings,
    );

void main() {
  setUp(() => GameRng.seed(7));

  for (final (type, factor) in [
    (UnitType.cruiseMissile, 0.4225),
    (UnitType.ballisticMissile, 0.7225),
    (UnitType.v2Rocket, 0.7225)
  ]) {
    test('${type.name} previews and applies two batteries, then is consumed',
        () {
      final shot = unit(type, 'a', 0);
      final tower = DefensiveTower.create(at(7), ownerID: 'b')
          .copyWith(maxHealth: 2000, currentHealth: 2000);
      final state =
          world([shot], [silo('a', 0), tower, battery(1), battery(-1)]);
      expect(
          StrikeRules.interceptionFactor(
              state, tower.position, shot, tower.ownerID),
          closeTo(factor, 1e-10));
      final expected =
          (CombatRules.damageToBuilding(state, shot) * factor).round();
      expect(
          CombatRules.buildingAttackPreview(state, shot, tower.position)
              ?.damage,
          expected);
      final result =
          executeCommand(state, Attack('a', shot.id, tower.position));
      expect(result.ok, isTrue, reason: result.error?.name);
      expect(result.state.units, isEmpty);
      expect(
          result.state.buildings
              .firstWhere((b) => b.id == tower.id)
              .currentHealth,
          tower.currentHealth - expected);

      final tank = unit(UnitType.tank, 'b', 7);
      final unitTarget = state.copyWith(units: [shot, tank]);
      final unitDamage = CombatSystem.attackDamage(unitTarget, shot, tank);
      final clear = unitTarget.copyWith(buildings: [silo('a', 0), tower]);
      expect(unitDamage,
          closeTo(CombatSystem.attackDamage(clear, shot, tank) * factor, 1));
      expect(AttackBreakdown.of(unitTarget, shot, tank).damage, unitDamage);
      final unitResult =
          executeCommand(unitTarget, Attack('a', shot.id, tank.position));
      expect(unitResult.ok, isTrue, reason: unitResult.error?.name);
      expect(unitResult.state.units.single.currentHealth,
          tank.currentHealth - unitDamage);
    });
  }

  test('lasers cover both classes at radius three and share the battery cap',
      () {
    final cruise = unit(UnitType.cruiseMissile, 'a', 0);
    final ballistic = unit(UnitType.ballisticMissile, 'a', 0);
    final aim = at(7);
    final laser =
        CityBuilding.create(BuildingType.laserDefence, at(7, 3), ownerID: 'b');
    final outside =
        CityBuilding.create(BuildingType.laserDefence, at(7, 4), ownerID: 'b');
    final state = world([cruise, ballistic], [laser, outside, battery(0)]);
    expect(StrikeRules.interceptionFactor(state, aim, cruise, 'b'),
        closeTo(0.65 * 0.80, 1e-10));
    expect(StrikeRules.interceptionFactor(state, aim, ballistic, 'b'),
        closeTo(0.85 * 0.90, 1e-10));
    final crowded = state.copyWith(
        buildings: [laser, outside, for (var i = 0; i < 4; i++) battery(i)]);
    expect(StrikeRules.interceptionFactor(crowded, aim, cruise, 'b'),
        closeTo(0.65 * 0.65 * 0.65 * 0.65, 1e-10));
  });

  test(
      'stationary missiles cannot be targeted, moved or fired from a foreign silo',
      () {
    final missile = unit(UnitType.cruiseMissile, 'a', 0);
    final fighter = unit(UnitType.fighter, 'b', 1);
    final flak = FlakTower.create(at(2), ownerID: 'b');
    final state = world([missile, fighter], [silo('b', 0), flak]);
    expect(CombatSystem.canHit(fighter, missile), isFalse);
    expect(
        CombatRules.blockingUnitAt(state, fighter, missile.position), isNull);
    expect(PathFinder.blocked(state, fighter, missile.position), isFalse);
    expect(flak.performAutoAttack(state), same(state));
    expect(MovementRules.validMoves(state, missile), isEmpty);
    expect(
        executeCommand(state, MoveUnit('a', missile.id, at(-1))).ok, isFalse);
    expect(CombatRules.canAttack(state, missile, flak.position), isFalse);
    expect(executeCommand(state, Attack('a', missile.id, flak.position)).ok,
        isFalse);
  });

  test('capture, ram and tower bombardment clear the silo tile', () {
    final target = silo('b', 1).copyWith(currentHealth: 1);
    final missile = unit(UnitType.v2Rocket, 'b', 1);
    final other = unit(UnitType.v2Rocket, 'b', 5);
    final ram = unit(UnitType.ram, 'a', 0);
    final state = world([missile, other, ram], [target, silo('a', 5)]);
    final captured = CombatRules.captureBuilding(state, target, 'a');
    expect(captured.units.map((u) => u.id), [other.id, ram.id]);
    final hit = executeCommand(state, Attack('a', ram.id, target.position));
    expect(hit.ok, isTrue);
    expect(hit.state.units.map((u) => u.id), [other.id, ram.id]);
    final tower = DefensiveTower.create(at(0), ownerID: 'a');
    final fired =
        tower.performAutoAttack(state.copyWith(buildings: [tower, target]));
    expect(fired.units.map((u) => u.id), [other.id, ram.id]);
  });

  test('two silos fit one city; a fifth missile needs another silo', () {
    final city = CityCenter.create(at(0), ownerID: 'a');
    final first = silo('a', 1);
    final second = MissileSilo(id: 'second', position: at(-1), ownerID: 'a');
    final missiles = [
      for (var i = 0; i < 4; i++) unit(UnitType.v2Rocket, 'a', 1)
    ];
    final state = world(missiles, [city, first]).copyWith(
      research: {
        'a': PlayerResearch(completed: {'liquid_rockets'})
      },
    );
    expect(BuildRules.zoneError(state, 'a', BuildingType.missileSilo, at(0, 1)),
        isNull);
    final full =
        TrainingRules.trainUnit(state, 'a', first.id, UnitType.v2Rocket);
    expect(full.error, ActionError.siloLimit);
    final expanded = state.copyWith(buildings: [city, first, second]);
    expect(TrainingRules.hasMissileCapacity(expanded, 'a'), isTrue);
    expect(
        BuildRules.zoneError(expanded, 'a', BuildingType.missileSilo, at(0, 1)),
        ActionError.cityLimit);
  });

  test('city capture clears missiles on transferred silos', () {
    final city = CityCenter.create(at(0), ownerID: 'b');
    final target = silo('b', 1);
    final defender = unit(UnitType.v2Rocket, 'b', 1);
    final state = world([defender], [city, target]);
    final captured = CombatRules.captureBuilding(state, city, 'a');
    expect(captured.units, isEmpty);
    expect(
        captured.buildings.firstWhere((b) => b.id == target.id).ownerID, 'a');
  });

  test('demolition removes missiles from an owned silo', () {
    final architect = unit(UnitType.architect, 'a', 1);
    final missile = unit(UnitType.v2Rocket, 'a', 1);
    final result = BuildRules.demolish(
        world([architect, missile], [silo('a', 1)]), 'a', architect.id);
    expect(result.ok, isTrue);
    expect(result.state.units.single.id, architect.id);
  });

  test('basic AI detects missile threat and launches only at war', () {
    final city = CityCenter.create(at(0), ownerID: 'a');
    final rocket = unit(UnitType.v2Rocket, 'a', 0);
    final enemy = unit(UnitType.v2Rocket, 'b', 7);
    final base = world([rocket, enemy], [city, silo('a', 0), silo('b', 7)]);
    var map = base.map;
    for (var x = -2; x <= 2; x++) {
      for (var y = -2; y <= 2; y++) {
        map = map.withTile(Tile(
            position: at(x, y),
            type: TileType.grass,
            hasBuilding: x == 0 && y == 0));
      }
    }
    final worldAtWar = base.copyWith(map: map, research: {
      'a': PlayerResearch(completed: {'liquid_rockets', 'missile_defence'}),
    });
    final riches = worldAtWar
        .getPlayerResources('a')
        .add(ResourceType.wood, 5000)
        .add(ResourceType.stone, 5000)
        .add(ResourceType.iron, 5000)
        .add(ResourceType.food, 5000);
    final funded = worldAtWar.updatePlayerResources('a', riches);

    AgentSession act(GameState state, ArsenalSkill skill) {
      final session = AgentSession(state, 'a');
      final profile = AiProfile.balanced.copyWith(arsenal: skill);
      final plan =
          AiPlan.decide(AiView(session.state, 'a'), AiMemory(), profile);
      StrikeModule(session, plan).run();
      return session;
    }

    final easy = act(funded, ArsenalSkill.none);
    expect(easy.accepted, isEmpty);
    final peace = funded.copyWith(
        diplomacy: Diplomacy().copyWith(defaultStatus: DiplomaticStatus.peace));
    expect(act(peace, ArsenalSkill.basic).accepted['attack'], isNull);
    final wartime = act(funded, ArsenalSkill.basic);
    expect(wartime.accepted['attack'], 1);
    expect(
        wartime.real.buildings
            .where((b) => b.type == BuildingType.missileDefence),
        hasLength(1));
  });

  test('round trips a silo and replays the same launch checksum', () {
    final missile = unit(UnitType.cruiseMissile, 'a', 0);
    final target = battery(0);
    final state = world([missile], [silo('a', 0), target]);
    final launched =
        executeCommand(state, Attack('a', missile.id, target.position));
    final replayed = executeCommand(GameState.fromJson(state.toJson()),
        Attack('a', missile.id, target.position));
    expect(launched.ok, isTrue);
    expect(replayed.ok, isTrue);
    expect(GameRecorder.checksum(replayed.state),
        GameRecorder.checksum(launched.state));
  });

  test('building-strike table uses actual volley damage and ceiling rounds',
      () {
    final rows = strikeRows(2160);
    final city = rows.where((row) =>
        row['target'] == 'cityCenter' && row['unit'] == 'cruiseMissile');
    final clear = city.first;
    final covered = city.elementAt(2);
    expect(clear['volley'], 960);
    expect(covered['volley'], 405);
    expect(clear['rounds'], ((clear['targetHealth'] as int) / 960).ceil());
    expect(renderStrikeTable(rows), contains('missileSilo'));
  });
}
