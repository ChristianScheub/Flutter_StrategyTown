import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

GameState startOf(Scenario m) => ScenarioStart.build(m.resolve(const GameSetup()), worldSeed: 1).state;

void main() {
  setUpAll(() {
    Campaign.install();
    TurnOrchestrator.verbose = false;
  });
  setUp(() => GameRng.seed(5));

  test('every farm a mission starts with stands on farmland', () {
    for (final m in Campaign.missions) {
      final state = startOf(m);
      for (final b in state.buildings.whereType<Farm>()) {
        expect(state.map.getTile(b.position).isFarmland, isTrue, reason: '${m.id} at ${b.position.x},${b.position.y}');
      }
    }
  });

  for (final m in Campaign.missions) {
    test('${m.id} starts, plays on while the player waits, and survives saving', () {
      var state = startOf(m);
      expect(state.isGameOver, isFalse);
      final orchestrator = TurnOrchestrator();
      final errors = TurnOrchestrator.agentErrors;
      final limit = (m.objectives!.roundLimit ?? 40) + 5;
      while (!state.isGameOver && state.turn < limit) {
        state = TurnService.finishRound(orchestrator.runAiPlayers(state));
        if (state.turn == 4) state = GameState.fromJson(state.toJson());
      }
      expect(TurnOrchestrator.agentErrors, errors);
      final verdict = state.scenario!.objectives!.verdict;
      print('${m.id}: waiting ends ${verdict == null ? 'open' : verdict.won ? 'WON' : 'lost'} in round ${verdict?.round}');
      expect(verdict?.won ?? false, isFalse, reason: 'doing nothing must not win');
    });
  }

  for (final m in Campaign.missions.where((m) => m.objectives!.defeat.isNotEmpty)) {
    test('${m.id} is lost when everything of the player is gone', () {
      var state = startOf(m);
      final me = ScenarioStart.humanId;
      state = state.copyWith(
        buildings: [for (final b in state.buildings) if (b.ownerID != me) b],
        units: [for (final u in state.units) if (u.ownerID != me) u],
      );
      for (var i = 0; i < 12 && !state.isGameOver; i++) {
        state = TurnService.finishRound(state);
      }
      expect(state.scenario!.objectives!.verdict?.won, isFalse);
    });
  }
}
