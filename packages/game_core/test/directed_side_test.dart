// A side directed by its mission: the level at its seat without the head start, a side of the mission that is saved and
// never eliminated. (How the computer player plays it: game_ai.)
import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:game_core/testing/directed_side.dart';
import 'package:test/test.dart';

void main() {
  setUpAll(registerDirectedSketch);
  setUp(() => GameRng.seed(3));

  test('it has its level and style at the seat and no head start', () {
    final directed = directedSide(SeatRole.directed);
    expect(directed.aiLevels, {'ai_player_1': 'mediumEnhanced'});
    expect(directed.aiStyles, {'ai_player_1': 'turtle'});
    expect(directed.units.where((u) => u.ownerID == 'ai_player_1'), hasLength(1));
    expect(directed.getPlayerResources('ai_player_1').getAmount(ResourceType.food), 500);
    // (the same seat without the role gets the double stock of its level)
    final free = directedSide(null);
    expect(free.getPlayerResources('ai_player_1').getAmount(ResourceType.food), greaterThan(500));
  });

  test('it is a side of the mission: saved as directed and never eliminated', () {
    var state = directedSide(SeatRole.directed);
    state = state.copyWith(units: [for (final u in state.units) if (u.ownerID != 'ai_player_1') u], turn: 5);
    expect(state.isEliminated('ai_player_1'), isFalse);
    final loaded = GameState.fromJson(jsonDecode(jsonEncode(state.toJson())) as Map<String, dynamic>);
    expect(loaded.scenario!.seats, {'ai_player_1': SeatRole.directed});
  });
}
