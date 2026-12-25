import 'dart:convert';

import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/services/storage/sliced_json.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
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

  test('a game on a drawn map is written in slices as jsonEncode writes it, and saved and loaded whole', () async {
    final drawn = DrawnMap(name: 'Mine', rows: ['fh~~'.padRight(64, '.'), for (var y = 1; y < 64; y++) '.' * 64], starts: const [(-10, 0), (10, 0)]);
    var map = TileMap.drawn(drawn, seed: 5);
    // More changed tiles than one piece of the encoder holds.
    map = map.withTiles([for (var x = 0; x < 150; x++) map.getTile(Position(x: x % 60 - 30, y: x ~/ 60)).copyWith(hasBuilding: true)]);
    final state = GameState.empty().copyWith(map: map);
    expect(await encodeGameInSlices(state, slice: Duration.zero), jsonEncode(state.toJson()));

    SharedPreferences.setMockInitialValues({});
    expect(await SaveGameService.saveGame(state, name: 'drawn'), isTrue);
    final key = (await SaveGameService.getSaveList()).last['key'] as String;
    final loaded = (await SaveGameService.loadGame(key))!;
    expect(loaded.map, state.map);
    expect(loaded.map.drawn!.rows, drawn.rows);
    expect(Maps.has(drawn.id), isFalse);
  });
}
