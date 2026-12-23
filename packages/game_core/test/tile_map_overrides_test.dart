import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// The changed tiles of a [TileMap] are kept in a table whose parts copies of the map share until one writes to them.
void main() {
  test('every map keeps its own changes, through growth, repeated changes and branches', () {
    final random = Random(7);
    final base = TileMap(seed: 11);
    // Each map with the resource amount it should have at every tile it changed.
    final kept = <(TileMap, Map<Position, int>)>[(base, {})];
    var map = base;
    var expected = <Position, int>{};
    for (var i = 0; i < 4000; i++) {
      // Now and then go on from an earlier map.
      if (i % 97 == 96) {
        final (m, e) = kept[random.nextInt(kept.length)];
        map = m;
        expected = Map.of(e);
      }
      final p = Position(x: random.nextInt(80) - 40, y: random.nextInt(80) - 40);
      map = map.withTile(map.getTile(p).copyWith(resourceAmount: 1000 + i));
      expected[p] = 1000 + i;
      expect(map.getTile(p).resourceAmount, 1000 + i);
      if (i % 61 == 0) kept.add((map, Map.of(expected)));
    }
    kept.add((map, expected));
    for (final (m, e) in kept) {
      for (final entry in e.entries) {
        expect(m.getTile(entry.key).resourceAmount, entry.value);
      }
      expect(m.changedTiles.length, e.length);
      // A tile this map never changed is the generated one, whatever other maps did there.
      for (var x = -40; x < 40; x += 7) {
        final p = Position(x: x, y: -x ~/ 2);
        if (!e.containsKey(p)) expect(m.getTile(p), base.pristine().getTile(p));
      }
    }
  });
}
