// The identity of a map (concept PR 2): which world it is made from, how it is built, how it is
// saved. `TileMap(...)` stays as the older way; `generated`, `fixed` and `pristine` say what they mean.
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  group('a generated map', () {
    test('has no map id and no scenario, in any style', () {
      for (final style in WorldStyle.values) {
        final m = TileMap.generated(seed: 5, style: style);
        expect(m.mapId, isNull);
        expect(m.scenario, isNull);
        expect(m.nationIndexAt(0, 0), -1);
      }
    });

    test('is the same map as the older constructor makes', () {
      expect(TileMap.generated(seed: 5), TileMap(seed: 5));
      expect(TileMap.generated(seed: 5, style: WorldStyle.classic), TileMap(seed: 5, style: WorldStyle.classic));
      expect(TileMap.generated(seed: 5).toJson(), TileMap(seed: 5).toJson());
    });

    test('takes the world seed of the game when none is given', () {
      GameRng.seed(77);
      expect(TileMap.generated().seed, GameRng.worldSeed);
      GameRng.unseed();
    });
  });

  group('a fixed map', () {
    test('is the map of its id: the scenario alias says the same', () {
      final m = TileMap.fixed(TileMap.europeScenario, seed: 5);
      expect(m.mapId, 'europe');
      expect(m.scenario, 'europe');
      expect(m, TileMap(seed: 5, scenario: 'europe'));
    });

    test('knows the countries of Europe and has the real mountains', () {
      final m = TileMap.fixed('europe', seed: 5);
      expect([for (var x = -296; x < 296; x += 4) m.nationIndexAt(x, 0)].any((i) => i >= 0), isTrue);
      var mountains = 0;
      for (var y = -258; y < 259; y += 3) {
        for (var x = -296; x < 296; x += 3) {
          if (m.getTileAt(x, y).type == TileType.mountain) mountains++;
        }
      }
      expect(mountains, greaterThan(100));
    });

    test('a map that is not there is a typed error', () {
      expect(() => TileMap.fixed('mars', seed: 1), throwsA(isA<MapNotLoadedError>()));
    });

    test('the older constructor makes a generated world of a name that is not a map', () {
      expect(TileMap(seed: 5, scenario: 'nowhere').mapId, isNull);
    });
  });

  group('pristine', () {
    for (final (name, make) in <(String, TileMap Function())>[
      ('a generated map', () => TileMap.generated(seed: 3)),
      ('a classic map', () => TileMap.generated(seed: 3, style: WorldStyle.classic)),
      ('the Europe map', () => TileMap.fixed('europe', seed: 3)),
    ]) {
      test('keeps the identity and drops every change of play: $name', () {
        final map = make();
        final changed = map.withTile(map.getTileAt(2, 2).copyWith(hasBuilding: true));
        expect(changed.changedTiles, isNotEmpty);
        final fresh = changed.pristine();
        expect(fresh, map);
        expect(fresh.changedTiles, isEmpty);
        expect((fresh.seed, fresh.style, fresh.mapId), (map.seed, map.style, map.mapId));
        expect(fresh.getTileAt(2, 2), map.getTileAt(2, 2));
      });
    }
  });

  group('saving', () {
    test('a generated map writes no map id; a fixed one writes it under the key of the saves', () {
      expect(TileMap.generated(seed: 1).toJson().containsKey('scenario'), isFalse);
      expect(TileMap.generated(seed: 1).toJson().containsKey('mapId'), isFalse);
      expect(TileMap.fixed('europe', seed: 1).toJson()['scenario'], 'europe');
    });

    test('loads the id from either key', () {
      for (final key in ['scenario', 'mapId']) {
        final m = TileMap.fromJson({'seed': 4, key: 'europe', 'overrides': <String, dynamic>{}});
        expect(m.mapId, 'europe', reason: key);
        expect(m, TileMap.fixed('europe', seed: 4));
      }
    });

    test('a save that names a map that is not there is a typed error, not a generated world', () {
      expect(() => TileMap.fromJson({'seed': 4, 'scenario': 'mars', 'overrides': <String, dynamic>{}}), throwsA(isA<MapNotLoadedError>()));
    });

    test('a save round-trips', () {
      for (final m in [TileMap.generated(seed: 8), TileMap.fixed('europe', seed: 8)]) {
        final changed = m.withTile(m.getTileAt(1, 1).copyWith(hasBuilding: true));
        expect(TileMap.fromJson(changed.toJson()), changed);
      }
    });
  });

  group('valid positions', () {
    test('a generated map reaches 1,000 tiles from the origin and no further', () {
      final m = TileMap.generated(seed: 1);
      expect(m.isValidPosition(const Position(x: 1000, y: -1000)), isTrue);
      expect(m.isValidPosition(const Position(x: 1001, y: 0)), isFalse);
      expect(m.isValidPosition(const Position(x: 0, y: -1001)), isFalse);
    });

    test('the Europe map keeps the same area: its frame lies inside it', () {
      final m = TileMap.fixed('europe', seed: 1);
      expect(m.isValidPosition(const Position(x: -296, y: -258)), isTrue);
      expect(m.isValidPosition(const Position(x: 295, y: 258)), isTrue);
      expect(m.isValidPosition(const Position(x: 1000, y: 1000)), isTrue, reason: 'as before: sea beyond the raster');
      expect(m.isValidPosition(const Position(x: 1001, y: 0)), isFalse);
    });
  });
}
