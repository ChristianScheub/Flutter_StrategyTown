import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

bool _water(int kind) => kind == WorldKind.sea || kind == WorldKind.river || kind == WorldKind.lake;

void main() {
  group('realistic world: terrain', () {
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

  });

  group('the map is saved', () {
    Map<String, dynamic> roundTrip(Map<String, dynamic> json) => jsonDecode(jsonEncode(json)) as Map<String, dynamic>;

    test('a map names no style and loads back with the changes made to it', () {
      final map = TileMap(seed: 12).withTile(const Tile(position: Position(x: 1, y: 1), type: TileType.forest));
      expect(map.toJson().containsKey('style'), isFalse);
      final back = TileMap.fromJson(roundTrip(map.toJson()));
      expect(back, map);
      expect(back.getTileAt(1, 1).type, TileType.forest);
      expect(TileMap.fromJson({'seed': 12, 'style': 'realistic', 'overrides': <String, dynamic>{}}), TileMap(seed: 12));
    });

    test('a map copy with one more tile keeps its water', () {
      final changed = TileMap(seed: 4).withTile(const Tile(position: Position(x: 2, y: 2), type: TileType.grass));
      expect(changed.getTileAt(700, 700), TileMap(seed: 4).getTileAt(700, 700));
    });

    // The terrain is made from the seed, and the generator of the "Classic" world is gone: such a save must not load
    // on the map the seed gives today.
    test('a saved map of the removed Classic world is refused, not loaded as another map', () {
      for (final style in ['classic', 'something-newer']) {
        final json = roundTrip(TileMap(seed: 12).toJson())..['style'] = style;
        expect(() => TileMap.fromJson(json), throwsA(isA<UnsupportedWorldException>().having((e) => e.style, 'style', style)));
      }
    });

    test('a whole saved game of the Classic world is refused too, and so is a recording of one', () {
      final json = roundTrip(GameState.empty().toJson());
      (json['map'] as Map<String, dynamic>)['style'] = 'classic';
      expect(() => GameState.fromJson(json), throwsA(isA<UnsupportedWorldException>()));
      final recording = jsonEncode({'e': 'start', 'rulesVersion': rulesVersion, 'state': json});
      expect(() => GameRecorder.replay(recording), throwsA(isA<UnsupportedWorldException>()));
    });

    test('a remembered set-up that still names the Classic world loads with the rest of its choices', () {
      final setup = GameSetup.fromJson({'levels': ['medium'], 'fogOfWar': true, 'worldStyle': 'classic'});
      expect(setup, const GameSetup(levels: ['medium'], fogOfWar: true));
      expect(setup.toJson().containsKey('worldStyle'), isFalse);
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
