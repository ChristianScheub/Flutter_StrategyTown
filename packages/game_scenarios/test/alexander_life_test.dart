import 'package:game_core/game_core.dart';
import 'package:game_scenarios/src/campaign/alexander/a01.dart';
import 'package:game_scenarios/src/campaign/alexander/a02.dart';
import 'package:game_scenarios/src/campaign/alexander/a03.dart';
import 'package:game_scenarios/src/campaign/alexander/a04.dart';
import 'package:game_scenarios/src/campaign/alexander/a05.dart';
import 'package:game_scenarios/src/campaign/alexander/a06.dart';
import 'package:game_scenarios/src/campaign/alexander/a07.dart';
import 'package:game_scenarios/src/campaign/alexander/a08.dart';
import 'package:game_scenarios/src/campaign/alexander/a09.dart';
import 'package:test/test.dart';

import 'support/bot.dart';
import 'support/solutions_alexander.dart';

/// The missions of Alexander's life but the finale, before they take their places in the campaign list.
final missions = [
  alexanderChaeronea, alexanderGranicus, alexanderIssus, alexanderTyre, alexanderGates, alexanderGaugamela,
  alexanderJaxartes, alexanderSpitamenes, alexanderForts,
];

void main() {
  setUpAll(() {
    for (final m in missions) {
      ObjectiveLibrary.register(m.id, m.objectives!);
      final start = m.start as PlacedStart;
      Maps.register(start.mapId, SketchWorld(start.rows));
    }
    TurnOrchestrator.verbose = false;
  });
  setUp(() => GameRng.seed(5));

  for (final m in missions) {
    test('${m.id} stands on its map: farms on wheat, nothing in water or mountain', () {
      final state = ScenarioStart.build(m.resolve(const GameSetup()), worldSeed: 1).state;
      for (final b in state.buildings.whereType<Farm>()) {
        expect(state.map.getTile(b.position).isFarmland, isTrue, reason: 'farm at ${b.position.x},${b.position.y}');
      }
      final spots = <String>{};
      for (final u in state.units) {
        final tile = state.map.getTile(u.position);
        expect(u.isNaval ? tile.type == TileType.water : tile.isWalkable, isTrue,
            reason: '${u.type.name} at ${u.position.x},${u.position.y}');
        expect(spots.add('${u.position.x},${u.position.y}'), isTrue, reason: 'two units at ${u.position.x},${u.position.y}');
        expect(state.getBuildingAt(u.position)?.ownerID ?? u.ownerID, u.ownerID, reason: 'on a foreign building');
      }
    });

    test('${m.id} is not won by waiting and survives saving', () {
      var state = ScenarioStart.build(m.resolve(const GameSetup()), worldSeed: 1).state;
      final orchestrator = TurnOrchestrator();
      final errors = TurnOrchestrator.agentErrors;
      while (!state.isGameOver && state.turn < m.objectives!.roundLimit! + 5) {
        state = TurnService.finishRound(orchestrator.runAiPlayers(state));
        if (state.turn == 4) state = GameState.fromJson(state.toJson());
      }
      expect(TurnOrchestrator.agentErrors, errors);
      final verdict = state.scenario!.objectives!.verdict;
      print('${m.id}: waiting ends ${verdict?.won} in round ${verdict?.round}');
      expect(verdict?.won, isFalse);
    });

    test('${m.id} can be won', () {
      final bot = Bot.of(m);
      final verdict = bot.play(alexanderSolutions[m.id]!(), rounds: m.objectives!.roundLimit! + 2);
      final o = bot.state.scenario!.objectives!;
      print('${m.id}: ${verdict == null ? 'open in ${bot.state.turn}' : '${verdict.won ? 'WON' : 'LOST'} round ${verdict.round} stars ${verdict.stars}'} '
          'stage ${o.stage} units ${bot.mine().length} lost ${o.lost}');
      expect(verdict?.won, isTrue);
    }, timeout: const Timeout(Duration(minutes: 10)));
  }
}
