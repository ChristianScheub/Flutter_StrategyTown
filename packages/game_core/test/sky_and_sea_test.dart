import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_memory.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/agents/rule_based/air_module.dart';
import 'package:game_core/src/agents/rule_based/fleet_module.dart';
import 'package:game_core/src/agents/rule_based/hunt_module.dart';
import 'package:game_core/src/agents/rule_based/strategy_knobs.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

const me = 'ai_player';

/// Land for x <= 0, sea for x >= 1; a harbour and an airfield, a small army.
GameState world({int soldiers = 4}) {
  var map = TileMap(seed: 1);
  for (var x = -20; x <= 14; x++) {
    for (var y = -10; y <= 10; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: x >= 1 ? TileType.water : TileType.grass));
    }
  }
  var s = GameState.empty().withEveryoneAtWar().copyWith(
    map: map,
    units: [for (var i = 0; i < soldiers; i++) UnitFactory.createUnit(UnitType.soldierTroop, pos(-5, i - 2), ownerID: me)],
    buildings: [
      Building.create(BuildingType.harbour, pos(0, 0), ownerID: me),
      Building.create(BuildingType.airfield, pos(-8, 0), ownerID: me),
      Building.create(BuildingType.farm, pos(-8, 6), ownerID: me),
      Building.create(BuildingType.lumberCamp, pos(-8, 8), ownerID: me),
      Building.create(BuildingType.mine, pos(-8, 10), ownerID: me),
      for (final (i, id) in PlayerManager.withDefaultPlayersAndAI().playerIds.indexed)
        Building.create(BuildingType.cityCenter, pos(-20, 10 - i * 3), ownerID: id),
    ],
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: me,
    turn: 60,
    research: {me: PlayerResearch(completed: TechTree.standard.technologies.where((t) => t.id != ResearchRules.victoryTech).map((t) => t.id).toSet())},
  );
  var res = s.getPlayerResources(me);
  for (final t in ResourceType.values) {
    res = res.add(t, 5000);
  }
  return s.updatePlayerResources(me, res);
}

/// What one training round gives under [knobs]: (ships, aircraft).
(int, int) trained(StrategyKnobs knobs, {int soldiers = 4}) {
  final s = world(soldiers: soldiers);
  final session = AgentSession(s, me);
  final mem = AiMemory()..knobs = knobs;
  final plan = AiPlan.decide(AiView(s, me), AiMemory(), AiDifficulty.mediumEnhanced.profile);
  for (var i = 0; i < 6; i++) {
    session.state = session.state.copyWith(units: [for (final u in session.state.units) u.copyWith(actionsLeft: u.maxActions)]);
    FleetModule(session, plan, mem).run();
    AirModule(session, plan, mem).train();
  }
  final v = AiView(session.state, me);
  return (v.navy.length, session.state.units.where((u) => u.ownerID == me && u.isAir).length);
}

void main() {
  setUp(() => GameRng.seed(1));

  test('sky and sea sets the dials for early, strong use of ships and aircraft', () {
    const k = StrategyKnobs.skyAndSea, n = StrategyKnobs.neutral;
    expect(n.seaBase, 0);
    expect(n.airBase, 0);
    expect(n.seaPace, 1);
    expect(k.seaBase, greaterThan(0));
    expect(k.airBase, greaterThan(n.airBase));
    expect(n.bomberShare, 1);
    expect(k.bomberShare, greaterThan(1.5));
    expect(k.seaPace, lessThan(0.8));
    // A smaller army goes over the water, with more soldiers each time.
    expect((HuntModule.minArmy * k.seaPace).round(), lessThan(HuntModule.minArmy));
    expect(HuntModule.maxForce * k.seaFactor, greaterThan(HuntModule.maxForce));
  });

  test('with a small army sky and sea has ships and aircraft where others have none or fewer', () {
    final plain = trained(StrategyKnobs.neutral);
    final sky = trained(StrategyKnobs.skyAndSea);
    expect(sky.$1, greaterThan(plain.$1));
    expect(sky.$2, greaterThan(plain.$2));
  });
}
