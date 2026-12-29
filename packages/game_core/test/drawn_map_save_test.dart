import 'dart:convert';

import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

/// 48 x 48 of grass with a wood, water and a fish in a corner.
DrawnMap _map() => DrawnMap(
    name: 'Mine',
    rows: ['fh~~'.padRight(48, '.'), '~~~~'.padRight(48, '.'), for (var y = 2; y < 48; y++) '.' * 48],
    starts: const [(-10, 0), (10, 0)]);

GameState _state() {
  final map = TileMap.drawn(_map(), seed: 7);
  // Something play changed: it must survive beside the drawing.
  final tile = map.getTile(Position(x: 0, y: 0));
  return GameState.empty().copyWith(map: map.withTile(tile.copyWith(hasBuilding: true)));
}

Map<String, dynamic> _saved() => jsonDecode(jsonEncode(_state().toJson())) as Map<String, dynamic>;

void _expectSame(TileMap back) {
  expect(back.mapId, _map().id);
  expect(back.drawn!.name, 'Mine');
  expect(back.drawn!.starts, _map().starts);
  expect(back.frame, _map().frame);
  expect(back.getTile(Position(x: -24, y: -24)).type, TileType.forest);
  expect(back.getTile(Position(x: -23, y: -24)).resourceType, ResourceType.food, reason: 'the fish');
  expect(back.getTile(Position(x: 0, y: 0)).hasBuilding, isTrue);
  expect(back.getTile(Position(x: 500, y: 0)).type, TileType.water, reason: 'sea all round');
}

void main() {
  CentralAi.install();
  test('a game on a drawn map is saved whole and loads without the map being known anywhere', () {
    expect(Maps.has(_map().id), isFalse);
    _expectSame(GameState.fromJson(_saved()).map);
    expect(Maps.has(_map().id), isFalse, reason: 'nothing was registered on the way');
  });

  test('the starter loads it too, with no file loader', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final outcome = await container.read(gameStarterProvider).load(_saved());
    expect(outcome, isA<GameStarted>());
    _expectSame(container.read(gameStateProvider).map);
  });

  test('a save that names a drawn map but does not hold it, or holds another one, does not load', () {
    Map<String, dynamic> broken(void Function(Map<String, dynamic>) change) {
      final json = _saved();
      change(json['map'] as Map<String, dynamic>);
      return json;
    }

    expect(() => GameState.fromJson(broken((m) => m.remove('drawn'))), throwsA(isA<MapNotLoadedError>()));
    expect(() => GameState.fromJson(broken((m) => (m['drawn'] as Map)['rows'] = null)), throwsA(isA<MapFormatError>()));
    expect(() => GameState.fromJson(broken((m) => m['scenario'] = 'drawn:0000000000000000')), throwsA(isA<MapFormatError>()));
  });

  test('other games are saved as before', () {
    final json = GameState.empty().copyWith(map: TileMap.generated(seed: 3)).toJson()['map'] as Map;
    expect(json.keys, unorderedEquals(['seed', 'overrides']));
  });

  test('a recorded game on a drawn map replays on the drawn map', () {
    CentralPlayers.verbose = false;
    GameRng.seed(11);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 2);
    final notifier = container.read(gameStateProvider.notifier);
    var state = container.read(gameStateProvider);
    final places = _map().starts;
    state = state.copyWith(map: TileMap.drawn(_map(), seed: 11), units: [
      for (var i = 0; i < state.units.length; i++)
        state.units[i].copyWith(position: Position(x: places[i % 2].$1, y: places[i % 2].$2 + i ~/ 2)),
    ]);
    notifier.loadGameState(state);
    final recorder = GameRecorder.start(container.read(gameStateProvider));
    for (var i = 0; i < 5; i++) {
      container.read(gameControllerProvider).endTurn();
    }
    recorder.stop();
    final replay = GameRecorder.replay(recorder.toText());
    expect(replay.mismatches, 0);
    expect(replay.rejected, 0);
    expect(replay.rounds, greaterThan(0));
    // The checksum leaves the map out: look at it itself.
    expect(replay.state.map.drawn!.id, _map().id);
    expect(replay.state.map.getTile(Position(x: -24, y: -24)).type, TileType.forest);
    GameRng.unseed();
  });
}
