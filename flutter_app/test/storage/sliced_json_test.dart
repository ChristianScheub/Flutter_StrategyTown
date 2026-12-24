import 'dart:convert';

import 'package:flutter_city_frontend/services/storage/sliced_json.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

void main() {
  for (final fog in [false, true]) {
    test('a game written in slices is the same text as jsonEncode (fog $fog)', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final outcome = c.read(gameStarterProvider).startNow(europe2020, GameSetup(levels: ['easy'], fogOfWar: fog), faction: 'DEU');
      expect(outcome, isA<GameStarted>());
      TurnService(c.read(gameStateProvider.notifier)).nextTurn();
      TurnService(c.read(gameStateProvider.notifier)).nextTurn();
      final state = c.read(gameStateProvider);

      // A zero slice pauses between all pieces.
      final extra = {'explored': [1, 2, 3]};
      expect(state.toJson().containsKey('fogMemory'), fog);
      final text = await encodeGameInSlices(state, extra: extra, slice: Duration.zero);

      expect(text, jsonEncode(state.toJson()..addAll(extra)));
      expect(await encodeGameInSlices(state), jsonEncode(state.toJson()));
    });
  }
}
