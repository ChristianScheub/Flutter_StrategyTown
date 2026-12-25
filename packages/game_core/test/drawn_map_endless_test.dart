import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

DrawnMap _map() => MapShapes.generate(const MapRecipe(shape: MapShape.island, seed: 5, water: 60), places: 3);

/// What a tile is, without the object.
(TileType, ResourceType?, int) _of(TileMap map, int x, int y) {
  final t = map.getTileAt(x, y);
  return (t.type, t.resourceType, t.resourceAmount);
}

void main() {
  final map = _map();
  final frame = map.frame;
  final closed = TileMap.drawn(map, seed: 42), endless = TileMap.drawn(map, seed: 42, endless: true);

  test('inside the map it is the same world, outside the generator of the seed', () {
    for (var y = frame.minY; y <= frame.maxY; y++) {
      for (var x = frame.minX; x <= frame.maxX; x++) {
        expect(_of(endless, x, y), _of(closed, x, y), reason: '$x,$y');
      }
    }
    expect(endless.frame, isNull, reason: 'the display and the computer players treat it as a free game');
    expect(closed.frame, frame);
    final free = TileMap.generated(seed: 42);
    for (var d = 12; d < 60; d++) {
      for (final (x, y) in [(frame.maxX + d, d - 30), (frame.minX - d, 7), (3, frame.maxY + d), (d, frame.minY - d)]) {
        expect(_of(endless, x, y), _of(free, x, y), reason: '$x,$y');
      }
    }
    expect([for (var x = 100; x < 400; x++) closed.getTileAt(x, 0).type], everyElement(TileType.water));
  });

  test('the same seed gives the same world, another one another', () {
    String look(TileMap m) => [for (var x = -80; x < 80; x++) for (final y in const [-40, 27, 33]) _of(m, x, y).toString()].join();
    expect(look(TileMap.drawn(map, seed: 42, endless: true)), look(endless));
    expect(look(TileMap.drawn(map, seed: 43, endless: true)), isNot(look(endless)));
  });

  test('the coast of the ring has next to no single specks', () {
    var tiles = 0, specks = 0;
    for (var y = frame.minY - 8; y <= frame.maxY + 8; y++) {
      for (var x = frame.minX - 8; x <= frame.maxX + 8; x++) {
        if (frame.contains(x, y)) continue;
        tiles++;
        bool sea(int x, int y) => endless.waterKindAt(x, y) == WorldKind.sea;
        final own = sea(x, y);
        if (sea(x - 1, y) != own && sea(x + 1, y) != own && sea(x, y - 1) != own && sea(x, y + 1) != own) specks++;
      }
    }
    expect(specks / tiles, lessThan(0.01), reason: '$specks of $tiles');
  });

  test('is saved with the game and loads again, apart from the closed map', () {
    expect(endless.mapId, '${map.id}:endless');
    expect(closed.mapId, map.id);
    final json = jsonDecode(jsonEncode(GameState.empty().copyWith(map: endless).toJson())) as Map<String, dynamic>;
    final back = GameState.fromJson(json).map;
    expect(back.mapId, endless.mapId);
    expect(back.frame, isNull);
    expect(back.drawn!.id, map.id);
    for (var x = -90; x < 90; x += 3) {
      expect(_of(back, x, 31), _of(endless, x, 31));
    }
    final broken = jsonDecode(jsonEncode(json)) as Map<String, dynamic>;
    (broken['map'] as Map<String, dynamic>).remove('endless');
    expect(() => GameState.fromJson(broken), throwsA(isA<MapFormatError>()));
  });

  test('a game starts on the places of the map and the computer players play on it', () {
    TurnOrchestrator.verbose = false;
    addTearDown(GameRng.unseed);
    GameRng.seed(2);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final ok = container
        .read(initGameForGuiServiceProvider)
        .initSinglePlayerGame(setup: const GameSetup(levels: ['medium', 'medium']), drawn: map, endless: true);
    expect(ok, isTrue);
    var state = container.read(gameStateProvider);
    expect(state.map.frame, isNull);
    // A level with a head start gives a second settler; every side stands on its place.
    expect({for (final u in state.units) u.position}, {for (final (x, y) in map.starts) Position(x: x, y: y)});
    for (var i = 0; i < 25; i++) {
      container.read(gameControllerProvider).endTurn();
    }
    state = container.read(gameStateProvider);
    for (final ai in ['ai_player_1', 'ai_player_2']) {
      expect(state.buildings.whereType<CityCenter>().where((c) => c.ownerID == ai), isNotEmpty, reason: ai);
    }
  }, timeout: const Timeout(Duration(minutes: 4)));
}
