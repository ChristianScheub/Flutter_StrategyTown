import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_memory.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/agents/rule_based/defence_module.dart';
import 'package:game_core/src/agents/rule_based/upgrade_module.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);
const me = 'ai_player';

Building level(BuildingType t, int l, int x, int y) {
  var b = Building.create(t, pos(x, y), ownerID: me);
  while (b.level < l) {
    b = b.upgrade();
  }
  return b;
}

GameState world({List<Building> buildings = const [], List<Unit> units = const [], int turn = 60}) {
  var s = GameState.empty().withEveryoneAtWar().copyWith(
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: me,
    turn: turn,
    buildings: [
      Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: me),
      Building.create(BuildingType.cityCenter, pos(80, 80), ownerID: 'player'),
      // The economy the AI needs before it builds anything else.
      Building.create(BuildingType.farm, pos(-3, 5), ownerID: me),
      Building.create(BuildingType.lumberCamp, pos(-4, 5), ownerID: me),
      Building.create(BuildingType.mine, pos(-5, 5), ownerID: me),
      ...buildings,
    ],
    units: [
      UnitFactory.createUnit(UnitType.soldierTroop, pos(80, 79), ownerID: 'player'),
      ...units,
    ],
  );
  var res = s.getPlayerResources(me);
  for (final t in ResourceType.values) {
    res = res.add(t, 5000);
  }
  return s.updatePlayerResources(me, res);
}

AiPlan planOf(GameState s) => AiPlan.decide(AiView(s, me), AiMemory(), AiDifficulty.medium.profile);

void main() {
  setUp(() => GameRng.seed(1));

  group('upgrades by payback', () {
    test('a Medium player upgrades producers far beyond level 3', () {
      final farm = level(BuildingType.farm, 8, 3, 0);
      final mine = level(BuildingType.mine, 6, 4, 0);
      final s = world(buildings: [farm, mine]);
      final session = AgentSession(s, me);
      UpgradeModule(session, planOf(s)).run();
      final after = session.state.buildings;
      expect(after.firstWhere((b) => b.id == farm.id).level, greaterThan(8));
      expect(after.firstWhere((b) => b.id == mine.id).level, greaterThan(6));
    });

    test('the other levels keep to level 3', () {
      final farm = level(BuildingType.farm, 3, 3, 0);
      final s = world(buildings: [farm]);
      final session = AgentSession(s, me);
      // Very easy plays through the agent; one turn of it does not upgrade past 3.
      RuleBasedAgent(profile: AiDifficulty.veryEasy.profile).playTurn(session);
      expect(session.state.buildings.firstWhere((b) => b.id == farm.id).level, 3);
    });

    test('it leaves what soldiers and the next round need', () {
      final farm = level(BuildingType.farm, 12, 3, 0);
      var s = world(buildings: [farm]);
      var res = s.getPlayerResources(me);
      res = res.subtractMultiple({ResourceType.food: res.getAmount(ResourceType.food) - 150});
      s = s.updatePlayerResources(me, res);
      final session = AgentSession(s, me);
      UpgradeModule(session, planOf(s)).run();
      expect(session.state.getPlayerResources(me).getAmount(ResourceType.food), greaterThanOrEqualTo(100));
    });

    test('damaged walls are repaired, towers are upgraded when the AI is wary', () {
      final wall = Building.create(BuildingType.wall, pos(5, 0), ownerID: me);
      final hurt = wall.copyWith(currentHealth: (wall.maxHealth * 0.3).round());
      final tower = Building.create(BuildingType.defensiveTower, pos(2, 2), ownerID: me);
      final enemy = UnitFactory.createUnit(UnitType.soldierTroop, pos(6, 2), ownerID: 'player');
      final s = world(buildings: [hurt, tower], units: [enemy]);
      final session = AgentSession(s, me);
      UpgradeModule(session, planOf(s)).run();
      expect(session.state.buildings.firstWhere((b) => b.id == hurt.id).currentHealth, greaterThan(hurt.currentHealth));
      expect(session.state.buildings.firstWhere((b) => b.id == tower.id).level, greaterThan(1));
    });
  });

  group('protecting the cities', () {
    test('an architect builds a tower beside a city that has none', () {
      final architect = UnitFactory.createUnit(UnitType.architect, pos(1, 1), ownerID: me);
      final s = world(units: [architect]);
      final session = AgentSession(s, me);
      final mem = AiMemory();
      // The architect walks to the site and builds when it has the points: a few rounds.
      for (var round = 0; round < 4; round++) {
        DefenceModule(session, mem, planOf(session.state)).run();
        mem.homeBusy.clear();
        session.state = session.state.copyWith(units: session.state.units.map((u) => u.resetActions()).toList());
      }
      final towers = session.state.buildings.where((b) => b.type == BuildingType.defensiveTower).toList();
      expect(towers, isNotEmpty);
      expect(towers.first.position.manhattanDistance(pos(0, 0)), lessThanOrEqualTo(4));
    });

    test('not when a tower stands there already, or when an enemy is close to the architect', () {
      final tower = Building.create(BuildingType.defensiveTower, pos(2, 1), ownerID: me);
      final architect = UnitFactory.createUnit(UnitType.architect, pos(1, 1), ownerID: me);
      var s = world(units: [architect], buildings: [tower]);
      var session = AgentSession(s, me);
      DefenceModule(session, AiMemory(), planOf(s)).run();
      expect(session.state.buildings.where((b) => b.type == BuildingType.defensiveTower).length, 1);

      final lone = UnitFactory.createUnit(UnitType.architect, pos(1, 1), ownerID: me);
      final near = UnitFactory.createUnit(UnitType.soldierTroop, pos(3, 1), ownerID: 'player');
      s = world(units: [lone, near]);
      session = AgentSession(s, me);
      DefenceModule(session, AiMemory(), planOf(s)).run();
      expect(session.state.buildings.where((b) => b.type == BuildingType.defensiveTower), isEmpty);
    });

    test('the strategic army (towers per city, upgrades by payback) comes from Easy on', () {
      expect(AiDifficulty.easy.profile.has(AiLevels.strategicArmy), isTrue);
      expect(AiDifficulty.veryEasy.profile.has(AiLevels.strategicArmy), isFalse);
    });
  });
}
