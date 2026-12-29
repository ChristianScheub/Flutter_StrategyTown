import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';
import 'package:game_ai/internals.dart';

DrawnMap _map() => MapShapes.generate(const MapRecipe(shape: MapShape.island, seed: 5, water: 60), places: 3);

/// What a tile is, without the object.
(TileType, ResourceType?, int) _of(TileMap map, int x, int y) {
  final t = map.getTileAt(x, y);
  return (t.type, t.resourceType, t.resourceAmount);
}

void main() {
  CentralAi.install();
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

  test('at the map the ring takes the kind of its edge, farther out less often, and beyond it the generator alone', () {
    DrawnMap plain(String tile) => DrawnMap(name: tile, rows: [for (var y = 0; y < 48; y++) tile * 48]);
    for (final (tile, sea) in const [('.', false), ('~', true)]) {
      final taken = List.filled(2, 0), all = List.filled(2, 0);
      for (var seed = 0; seed < 20; seed++) {
        final world = TileMap.drawn(plain(tile), seed: seed, endless: true);
        final free = TileMap.generated(seed: seed);
        bool wet(TileMap m, int x, int y) => const [WorldKind.sea, WorldKind.river, WorldKind.lake].contains(m.waterKindAt(x, y));
        for (var i = -24; i < 24; i++) {
          // East of the map, 1 and 8 tiles out: only where the generator itself would say otherwise does the edge show.
          for (final (at, d) in const [(0, 1), (1, 8)]) {
            final x = 23 + d;
            if (wet(free, x, i) == sea) continue;
            all[at]++;
            if (wet(world, x, i) == sea) taken[at]++;
          }
          for (final d in const [9, 14]) {
            expect(world.waterKindAt(23 + d, i), free.waterKindAt(23 + d, i), reason: 'seed $seed, $d out');
          }
        }
      }
      expect(all[0], greaterThan(50), reason: '$tile: the generator differs often enough to tell');
      expect(taken[0] / all[0], greaterThan(0.75), reason: '$tile next to the map: ${taken[0]} of ${all[0]}');
      expect(taken[1] / all[1], lessThan(0.35), reason: '$tile 8 out: ${taken[1]} of ${all[1]}');
    }
  });

  test('gives the same world on the web as on the device', () {
    int digest(TileMap m) {
      var h = 7;
      for (var y = -60; y < 60; y++) {
        for (var x = -60; x < 60; x++) {
          final t = m.getTileAt(x, y);
          h = (h * 31 + t.type.index * 8 + (t.resourceType?.index ?? 7) + t.resourceAmount * 64) % 1000000007;
        }
      }
      return h;
    }

    final grass = DrawnMap(name: 'Grass', rows: [for (var y = 0; y < 48; y++) '.' * 48]);
    expect([digest(TileMap.drawn(grass, seed: 42, endless: true)), digest(endless)], const [386277455, 530166420]);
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
    CentralPlayers.verbose = false;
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

  test('a recorded endless game replays as an endless game', () {
    CentralPlayers.verbose = false;
    addTearDown(GameRng.unseed);
    GameRng.seed(4);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container
        .read(initGameForGuiServiceProvider)
        .initSinglePlayerGame(setup: const GameSetup(levels: ['medium', 'medium']), drawn: map, endless: true);
    final live = container.read(gameStateProvider).map;
    final recorder = GameRecorder.start(container.read(gameStateProvider));
    for (var i = 0; i < 6; i++) {
      container.read(gameControllerProvider).endTurn();
    }
    recorder.stop();
    final replay = GameRecorder.replay(recorder.toText());
    expect((replay.mismatches, replay.rejected), (0, 0));
    expect(replay.rounds, greaterThan(0));
    // The checksum leaves the map out: look at it itself.
    expect(replay.state.map.mapId, live.mapId);
    expect(replay.state.map.frame, isNull);
    expect(_of(replay.state.map, 200, 3), _of(live, 200, 3));
  });
}
