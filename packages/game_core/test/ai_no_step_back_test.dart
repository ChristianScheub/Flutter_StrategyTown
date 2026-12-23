import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_memory.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/ai_profile.dart';
import 'package:game_core/src/agents/rule_based/ai_threat.dart';
import 'package:game_core/src/agents/rule_based/military_module.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

void main() {
  tearDown(AiExperiment.stepBack.clear);

  /// A pocket of water, open away from the goal at (0,0), with the unit at (10,0) in its mouth: the way round is not
  /// long, and the step straight toward the goal, to (9,0), leads deeper in and so farther from it by land.
  final goal = pos(0, 0), from = pos(10, 0), straight = pos(9, 0);
  bool water(int x, int y) => x == 5 && y.abs() <= 3 || x > 5 && x <= 10 && y.abs() == 3;
  final map = [
    for (var x = -20; x <= 20; x++)
      for (var y = -20; y <= 20; y++)
        Tile(position: pos(x, y), type: water(x, y) ? TileType.water : TileType.grass),
  ];
  final unit = UnitFactory.createUnit(UnitType.soldierTroop, from, ownerID: 'a');
  final state = GameState.empty().copyWith(
    map: GameState.empty().map.withTiles(map),
    units: [unit],
  );

  MilitaryModule module() => MilitaryModule(AgentSession(state, 'a'), AiMemory(), _plan);

  test('a straight step that leads away by land is replaced by a step nearer by land', () {
    final field = AiPlan.landDistances(state, goal, 60);
    int away(Position p) => field[AiPlan.tileKey(p)]!;
    expect(away(straight), greaterThan(away(from)));

    final step = module().landStep(unit, goal, straight)!;
    expect(away(step), lessThan(away(from)));
  });

  test('a straight step that does not lead away by land stays', () {
    expect(module().landStep(unit, goal, pos(11, 0)), isNull);
  });

  test('the switch of the simulations turns it off', () {
    AiExperiment.stepBack.add('a');
    expect(module().landStep(unit, goal, straight), isNull);
  });
}

final _plan = AiPlan(
  phase: AiPhase.attack,
  posture: Posture.calm,
  threat: const ThreatAssessment(0, Posture.calm, false, ''),
  economyGate: true,
  farmsTarget: 0,
  lumberTarget: 0,
  minesTarget: 0,
  citiesTarget: 0,
  armyTarget: 0,
  barracksTarget: 0,
  foodReserve: 0,
  savingForBarracks: false,
  targetOwner: null,
  avoidTowers: false,
  wantsResearch: false,
  wantsExpansion: false,
  breachId: null,
);
