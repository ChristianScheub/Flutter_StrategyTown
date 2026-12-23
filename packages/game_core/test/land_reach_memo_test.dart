import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:test/test.dart';

/// [AiPlan.landReachable] keeps its answers. A kept answer must be the one a search made now would give, also after the map,
/// the dams or the question changed.
void main() {
  test('a kept answer is the answer of a new search, over many changing maps', () {
    var kept = 0, unreachable = 0;
    for (var seed = 1; seed <= 6; seed++) {
      GameRng.seed(seed);
      final random = Random(seed);
      Position anywhere() => Position(x: random.nextInt(30), y: random.nextInt(30));
      var state = GameState.empty().copyWith(
        map: TileMap(seed: seed).withTiles([
          for (var x = -2; x <= 32; x++)
            for (var y = -2; y <= 32; y++)
              Tile(
                  position: Position(x: x, y: y),
                  type: x < 0 || y < 0 || x > 29 || y > 29 || random.nextInt(100) < 38 ? TileType.water : TileType.grass),
        ]),
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
      );
      final questions = [
        for (var i = 0; i < 40; i++) (anywhere(), [for (var k = 0; k < 1 + random.nextInt(4); k++) anywhere()]),
      ];
      AiPlan.forgetReach();
      for (var step = 0; step < 60; step++) {
        switch (random.nextInt(6)) {
          case 0:
            final p = anywhere();
            state = state.copyWith(map: state.map.withTile(Tile(position: p, type: random.nextBool() ? TileType.water : TileType.grass)));
          case 1:
            // A change that leaves the walking as it is.
            final p = anywhere();
            state = state.copyWith(map: state.map.withTile(state.map.getTile(p).copyWith(hasBuilding: true)));
          case 2:
            state = state.copyWith(buildings: [...state.buildings, Building.create(BuildingType.dam, anywhere(), ownerID: 'player')]);
          default:
            break;
        }
        final v = AiView(state, 'player');
        final asked = [for (var i = 0; i < 8; i++) questions[random.nextInt(questions.length)]];
        final answers = [for (final (from, goals) in asked) AiPlan.landReachable(v, from, goals)];
        final again = [for (final (from, goals) in asked) AiPlan.landReachable(v, from, goals)];
        for (var i = 0; i < asked.length; i++) {
          if (identical(answers[i], again[i])) kept++;
          AiPlan.forgetReach();
          final fresh = AiPlan.landReachable(v, asked[i].$1, asked[i].$2);
          expect(answers[i], fresh, reason: 'seed $seed step $step ${asked[i]}');
          expect(again[i], fresh);
          unreachable += fresh.values.where((r) => !r).length;
        }
        // (the answers of this step are kept again for the next ones)
        for (final (from, goals) in questions.take(20)) {
          AiPlan.landReachable(v, from, goals);
        }
      }
    }
    expect(kept, greaterThan(1000));
    expect(unreachable, greaterThan(100));
  });
}
