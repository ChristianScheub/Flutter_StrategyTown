import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// The history behind [TileMap.sameBy] and [TileMap.sameLand]: it reaches [TileMap.maxHistorySteps] changes back
/// and no further, and it does not keep every earlier map of a game alive.
void main() {
  const limit = TileMap.maxHistorySteps;
  Position at(int i) => Position(x: i % 40 - 20, y: i ~/ 40 % 40 - 20);
  bool building(Tile t) => t.hasBuilding;

  /// [map] with [n] changes that leave the walkability as it is.
  List<TileMap> chain(TileMap map, int n) {
    final maps = [map];
    for (var i = 0; i < n; i++) {
      final m = maps.last;
      final tile = m.getTile(at(i));
      maps.add(m.withTile(tile.copyWith(resourceAmount: tile.resourceAmount + 1)));
    }
    return maps;
  }

  test('the history stays bounded', () {
    var map = TileMap(seed: 3);
    for (var i = 0; i < 20 * limit; i++) {
      map = map.withTile(map.getTile(at(i)).copyWith(hasBuilding: i.isEven));
      expect(TileMap.historyLength(map), lessThanOrEqualTo(2 * limit));
    }
  });

  test('it reaches the limit back and no further, wherever the map lies in the history', () {
    final maps = chain(TileMap(seed: 3), 3 * limit + 5);
    for (final now in [1, limit - 1, limit, limit + 1, 2 * limit, 2 * limit + 1, maps.length - 1]) {
      final back = now < limit ? now : limit;
      expect(TileMap.sameLand(maps[now - back], maps[now]), isTrue, reason: '$now');
      expect(TileMap.sameBy(maps[now - back], maps[now], building), isTrue, reason: '$now');
      expect(TileMap.sameBy(maps[now], maps[now - back], building), isTrue, reason: '$now');
      if (now > limit) expect(TileMap.sameLand(maps[now - limit - 1], maps[now]), isFalse, reason: '$now');
    }
  });

  test('a change on the way is seen, on both branches of a map', () {
    final maps = chain(TileMap(seed: 3), limit - 1);
    final base = maps.last;
    final grass = base.getTile(at(0)).copyWith(type: TileType.grass, hasBuilding: false);
    final a = base.withTile(grass);
    final water = a.withTile(grass.copyWith(type: TileType.water));
    final built = base.withTile(grass.copyWith(hasBuilding: true));
    expect(TileMap.sameLand(a, water), isFalse);
    expect(TileMap.sameBy(a, water, building), isTrue);
    expect(TileMap.sameBy(base, built, building), isFalse);
    // The two branches are not one history.
    expect(TileMap.sameBy(a, built, building), isFalse);
    expect(TileMap.madeFrom(water)!.$1, same(a));
    expect(TileMap.madeFrom(built)!.$1, same(base));
  });

  test('a tile is generated once, however often and by whichever copy it is asked for', () {
    final map = TileMap(seed: 3);
    final near = Position(x: 5, y: 5), far = Position(x: 5000, y: 5);
    final tiles = [map.getTile(near), map.getTile(far)];
    final next = map.withTile(map.getTile(near).copyWith(hasBuilding: true));
    expect(map.getTile(near), same(tiles[0]));
    expect(next.getTile(far), same(tiles[1]));
    expect(TileMap.sameLand(map, next), isTrue);
    expect(next.madeTileCount, 2);
  });
}
