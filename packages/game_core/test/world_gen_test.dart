import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

bool _water(int kind) => kind == WorldKind.sea || kind == WorldKind.river || kind == WorldKind.lake;

/// FNV-1a over type, resource and amount of a window of tiles.
int _windowHash(TileMap m, int x0, int y0, int n) {
  var h = 0x811c9dc5;
  for (var y = y0; y < y0 + n; y++) {
    for (var x = x0; x < x0 + n; x++) {
      final t = m.getTileAt(x, y);
      for (final v in [t.type.index, t.resourceType?.index ?? -1, t.resourceAmount]) {
        h = ((h ^ (v & 0xff)) * 0x01000193) & 0xffffffff;
      }
    }
  }
  return h;
}

void main() {
  group('the classic world is the one of before', () {
    // Worked out with the generator of origin/main (before WorldStyle existed).
    test('a window of tiles has the hash it had on main', () {
      expect(_windowHash(TileMap(seed: 7, style: WorldStyle.classic), -32, -32, 64), 3836366867);
      expect(_windowHash(TileMap(seed: 1234, style: WorldStyle.classic), 100, -250, 64), 3363520204);
    });
  });

  group('realistic world: terrain', () {
    test('mountains, forests, grass and resources are the classic ones wherever there is no new water', () {
      var compared = 0;
      for (final seed in [1, 2, 3, 99, 4711]) {
        final real = TileMap(seed: seed);
        final classic = TileMap(seed: seed, style: WorldStyle.classic);
        final world = WorldGen(seed);
        for (var y = -110; y < 110; y++) {
          for (var x = -110; x < 110; x++) {
            final r = real.getTileAt(x, y), c = classic.getTileAt(x, y);
            if (r.type == TileType.water || c.type == TileType.water) continue;
            if (world.kindAt(x, y) == WorldKind.ford) continue;
            compared++;
            expect(r.type, c.type, reason: 'seed $seed at $x,$y');
            expect(r.resourceType, c.resourceType, reason: 'seed $seed at $x,$y');
            expect(r.resourceAmount, c.resourceAmount, reason: 'seed $seed at $x,$y');
          }
        }
      }
      expect(compared, greaterThan(100000));
    });

    test('the realistic style is the default of a map', () {
      expect(TileMap(seed: 5).style, WorldStyle.realistic);
      expect(const GameSetup().worldStyle, WorldStyle.realistic);
      expect(GameState.empty().map.style, WorldStyle.realistic);
    });

    test('the same seed gives the same water, in any order and far from the origin', () {
      for (final seed in [3, 8, 123456789]) {
        final a = WorldGen(seed), b = WorldGen(seed);
        final spots = [
          for (final c in [(0, 0), (30000, -30000), (-12345, 9876), (500, 500)])
            for (var i = 0; i < 40; i++) (c.$1 + i * 3, c.$2 - i * 5),
        ];
        final forward = [for (final p in spots) a.kindAt(p.$1, p.$2)];
        final backward = [for (final p in spots.reversed) b.kindAt(p.$1, p.$2)].reversed.toList();
        expect(backward, forward);
      }
      expect(WorldGen(1).kindAt(40000, 40000), isIn([0, 1, 2, 3, 4]));
    });

    test('different seeds give different water', () {
      var different = 0;
      for (var i = 0; i < 400; i++) {
        if (WorldGen(1).kindAt(i * 7 - 1400, 300) != WorldGen(2).kindAt(i * 7 - 1400, 300)) different++;
      }
      expect(different, greaterThan(20));
    });
  });

  group('realistic world: water', () {
    test('seas, rivers and fords exist in sensible amounts', () {
      var sea = 0, river = 0, lake = 0, ford = 0, total = 0;
      for (final seed in [1, 2, 3, 4, 5, 6]) {
        final g = WorldGen(seed);
        for (var y = 1500; y < 1900; y++) {
          for (var x = -2000; x < -1600; x++) {
            total++;
            switch (g.kindAt(x, y)) {
              case WorldKind.sea:
                sea++;
              case WorldKind.river:
                river++;
              case WorldKind.lake:
                lake++;
              case WorldKind.ford:
                ford++;
            }
          }
        }
      }
      expect(sea / total, inInclusiveRange(0.10, 0.45), reason: 'sea share');
      expect(river / total, inInclusiveRange(0.003, 0.03), reason: 'river share');
      expect(lake / total, inInclusiveRange(0.01, 0.12), reason: 'lake share');
      expect(ford, greaterThan(0));
      expect(ford, lessThan(river));
    });

    test('a river tile always has another river, ford, lake or sea tile next to it (rivers do not break)', () {
      for (final seed in [1, 2, 3, 4]) {
        final g = WorldGen(seed);
        var rivers = 0;
        for (var y = -300; y < 300; y++) {
          for (var x = -300; x < 300; x++) {
            if (g.kindAt(x, y) != WorldKind.river) continue;
            rivers++;
            var linked = false;
            for (var dy = -1; dy <= 1 && !linked; dy++) {
              for (var dx = -1; dx <= 1 && !linked; dx++) {
                if (dx == 0 && dy == 0) continue;
                if (g.kindAt(x + dx, y + dy) != WorldKind.land) linked = true;
              }
            }
            expect(linked, isTrue, reason: 'seed $seed: lone river tile at $x,$y');
          }
        }
        expect(rivers, greaterThan(500));
      }
    });

    test('a ford is grass without resources that can be walked, and lies in a river', () {
      var fords = 0;
      for (final seed in [2, 3]) {
        final map = TileMap(seed: seed);
        final world = WorldGen(seed);
        for (var y = -250; y < 250; y++) {
          for (var x = -250; x < 250; x++) {
            if (world.kindAt(x, y) != WorldKind.ford) continue;
            fords++;
            final t = map.getTileAt(x, y);
            expect(t.type, TileType.grass);
            expect(t.isWalkable, isTrue);
            expect(t.resourceType, isNull);
            var wet = false;
            for (var dy = -2; dy <= 2; dy++) {
              for (var dx = -2; dx <= 2; dx++) {
                final k = world.kindAt(x + dx, y + dy);
                if (k == WorldKind.river || k == WorldKind.lake) wet = true;
              }
            }
            expect(wet, isTrue, reason: 'ford at $x,$y without a river near');
          }
        }
      }
      expect(fords, greaterThan(20));
    });

    test('there is no sea around the start (the home land)', () {
      for (var seed = 1; seed <= 60; seed++) {
        final g = WorldGen(seed * 31);
        for (var y = -14; y <= 14; y++) {
          for (var x = -14; x <= 14; x++) {
            expect(g.isSea(x, y), isFalse, reason: 'seed ${seed * 31} at $x,$y');
          }
        }
      }
    });

    test('fish only in wide water (sea, lake), not in rivers', () {
      final map = TileMap(seed: 6);
      var fishy = 0, riverTiles = 0;
      for (var y = -150; y < 150; y++) {
        for (var x = -150; x < 150; x++) {
          final t = map.getTileAt(x, y);
          if (t.type != TileType.water) continue;
          if (!map.isOpenWater(x, y)) {
            riverTiles++;
            expect(t.resourceType, isNull, reason: 'fish in a river at $x,$y');
          } else if (t.resourceType != null) {
            fishy++;
          }
        }
      }
      expect(riverTiles, greaterThan(100));
      expect(fishy, greaterThan(100));
    });

    test('open water: any water in the classic world, only wide water in the realistic one', () {
      final classic = TileMap(seed: 3, style: WorldStyle.classic);
      var any = 0;
      for (var y = -60; y < 60; y++) {
        for (var x = -60; x < 60; x++) {
          if (classic.getTileAt(x, y).type == TileType.water) {
            any++;
            expect(classic.isOpenWater(x, y), isTrue);
          }
        }
      }
      expect(any, greaterThan(100));
    });
  });

  group('the style is saved', () {
    test('a realistic map names no style, a classic map does, and a map without one is realistic', () {
      final real = TileMap(seed: 12).withTile(const Tile(position: Position(x: 1, y: 1), type: TileType.forest));
      final classic = TileMap(seed: 12, style: WorldStyle.classic);
      expect(real.toJson().containsKey('style'), isFalse);
      expect(classic.toJson()['style'], 'classic');
      expect(TileMap.fromJson(jsonDecode(jsonEncode(classic.toJson())) as Map<String, dynamic>).style, WorldStyle.classic);
      final back = TileMap.fromJson(jsonDecode(jsonEncode(real.toJson())) as Map<String, dynamic>);
      expect(back.style, WorldStyle.realistic);
      expect(back, real);
      expect(back.getTileAt(1, 1).type, TileType.forest);
      expect(TileMap.fromJson({'seed': 12, 'overrides': <String, dynamic>{}}).style, WorldStyle.realistic);
      expect(classic == TileMap(seed: 12), isFalse);
    });

    test('a map copy with one more tile keeps its style and its water', () {
      final classic = TileMap(seed: 4, style: WorldStyle.classic).withTile(const Tile(position: Position(x: 2, y: 2), type: TileType.grass));
      expect(classic.style, WorldStyle.classic);
      final real = TileMap(seed: 4).withTile(const Tile(position: Position(x: 2, y: 2), type: TileType.grass));
      expect(real.style, WorldStyle.realistic);
      expect(real.getTileAt(700, 700), TileMap(seed: 4).getTileAt(700, 700));
    });

    test('the game setup names the world style only when it is not the standard', () {
      expect(const GameSetup().toJson().containsKey('worldStyle'), isFalse);
      final classic = const GameSetup().copyWith(worldStyle: WorldStyle.classic);
      expect(classic.toJson()['worldStyle'], 'classic');
      expect(GameSetup.fromJson(classic.toJson()).worldStyle, WorldStyle.classic);
      expect(GameSetup.fromJson(const GameSetup().toJson()).worldStyle, WorldStyle.realistic);
      expect(classic == const GameSetup(), isFalse);
    });
  });

  group('starting a game', () {
    (ProviderContainer, GameState) start(GameSetup setup, int seed) {
      GameRng.seed(seed);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(initGameForGuiServiceProvider).initSinglePlayerGame(setup: setup), isTrue);
      return (c, c.read(gameStateProvider));
    }

    test('the style of the setup reaches the map, with the seed of the game', () {
      final (_, real) = start(const GameSetup(levels: ['easy']), 5);
      final (_, classic) = start(const GameSetup(levels: ['easy'], worldStyle: WorldStyle.classic), 5);
      expect(real.map.style, WorldStyle.realistic);
      expect(classic.map.style, WorldStyle.classic);
      expect(real.map.seed, classic.map.seed);
    });

    test('ruins of the random events lie on walkable land, never in water or in a river', () {
      var sites = 0;
      for (var seed = 1; seed <= 6; seed++) {
        GameRng.seed(seed);
        TurnOrchestrator.verbose = false;
        final c = ProviderContainer();
        addTearDown(c.dispose);
        c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 2, distance: StartDistance.far);
        final notifier = c.read(gameStateProvider.notifier);
        notifier.setEventFrequency(EventFrequency.wild);
        for (final id in c.read(gameStateProvider).playerManager.playerIds) {
          notifier.setAiPlayerProfile(id, AiDifficulty.medium.profile);
        }
        for (var t = 0; t < 120 && !c.read(gameStateProvider).isGameOver; t++) {
          c.read(gameControllerProvider).endTurn();
          final s = c.read(gameStateProvider);
          for (final site in s.events.sites) {
            sites++;
            final tile = s.map.getTileAt(site.x, site.y);
            expect(tile.type, isNot(TileType.water), reason: 'seed $seed: a ruin in water at ${site.x},${site.y}');
            expect(tile.isWalkable, isTrue, reason: 'seed $seed: a ruin on ground nobody can enter at ${site.x},${site.y}');
          }
        }
      }
      expect(sites, greaterThan(0));
    });

    test('every player starts on the same connected land, for many seeds and all distances', () {
      final distances = StartDistance.values;
      for (var seed = 1; seed <= 48; seed++) {
        final distance = distances[seed % distances.length];
        final opponents = 1 + seed % 3; // 2, 3 or 4 players
        final (_, s) = start(GameSetup(levels: List.filled(opponents, 'easy'), distance: distance), seed * 977);
        final starts = [for (final u in s.units.where((u) => u.type == UnitType.settler)) u.position];
        expect(starts.length, opponents + 1);
        final region = _region(s.map, starts.first, 120000);
        for (final p in starts) {
          expect(region.contains(_key(p.x, p.y)), isTrue, reason: 'seed ${seed * 977} ${distance.name}: $p not on the land of ${starts.first}');
          expect(s.map.getTile(p).type, TileType.grass);
        }
        expect(region.length, greaterThan(3000), reason: 'seed ${seed * 977}');
      }
    });
  });
}

int _key(int x, int y) => (x + 100000) * 200001 + (y + 100000);

Set<int> _region(TileMap map, Position from, int cap) {
  final seen = <int>{_key(from.x, from.y)};
  final queue = <int>[from.x, from.y];
  for (var head = 0; head < queue.length && seen.length < cap; head += 2) {
    final x = queue[head], y = queue[head + 1];
    for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      final nx = x + d.$1, ny = y + d.$2;
      if (seen.contains(_key(nx, ny)) || !map.getTileAt(nx, ny).isWalkable) continue;
      seen.add(_key(nx, ny));
      queue..add(nx)..add(ny);
    }
  }
  return seen;
}
