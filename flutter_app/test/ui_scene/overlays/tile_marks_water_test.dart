// The marks of tiles lie on the water over water tiles, and move tiles have a rim.
import 'package:flutter_city_frontend/ui_scene/overlays/overlay_mesh.dart';
import 'package:flutter_city_frontend/ui_scene/overlays/tile_marks_plan.dart';
import 'package:flutter_city_frontend/ui_scene/terrain/terrain_height.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../../auto_harvest/test_world.dart';

void main() {
  const sea = Position(x: 16, y: 8), land = Position(x: 5, y: 8);
  final map = testMap(tiles: [
    for (var y = 0; y < 24; y++)
      for (var x = 12; x < 24; x++) water(x, y),
  ]);
  final ground = groundHeightFn(map);

  Iterable<(double, double, double)> vertices(TileMarkMesh m) sync* {
    for (var i = 0; i < m.positions.length; i += 3) {
      yield (m.positions[i], m.positions[i + 1], m.positions[i + 2]);
    }
  }

  TileMarkSnapshot marks({Set<Position> moves = const {}, Set<Position> attacks = const {}, Position? selection, Set<Position> grouped = const {}}) =>
      TileMarkSnapshot.of(moves: moves, attacks: attacks, selection: selection, grouped: grouped, centre: land, viewRadius: 40);

  test('over water every mark lies on the surface, not on the sea bed', () {
    expect(TerrainHeight.at(map, 16, 8), lessThan(-0.2));
    final snapshot = marks(moves: {sea}, attacks: {const Position(x: 17, y: 8)}, selection: sea, grouped: {const Position(x: 18, y: 8)});
    for (final kind in [TileMarkKind.move, TileMarkKind.moveEdge, TileMarkKind.attack, TileMarkKind.selection]) {
      final mesh = TileMarksPlan.meshFor(kind, snapshot, ground);
      expect(mesh.isEmpty, isFalse, reason: kind.name);
      for (final (_, y, _) in vertices(mesh)) {
        expect(y, closeTo(TerrainHeight.waterLevel + TileMarksPlan.lift, 1e-6), reason: kind.name);
      }
    }
  });

  test('on land a mark follows the terrain as before', () {
    for (final (x, y, z) in vertices(TileMarksPlan.meshFor(TileMarkKind.move, marks(moves: {land}), ground))) {
      expect(TerrainHeight.at(map, x, z), greaterThan(TerrainHeight.waterLevel));
      expect(y, closeTo(TerrainHeight.at(map, x, z) + TileMarksPlan.lift, 1e-5));
    }
  });

  test('a move tile has a rim inside its fill; a tile that can be attacked as well has none', () {
    const both = Position(x: 7, y: 8);
    final snapshot = marks(moves: {land, both}, attacks: {both});
    final rim = TileMarksPlan.meshFor(TileMarkKind.moveEdge, snapshot, ground);
    const half = 0.5 - TileMarksPlan.markInset;
    expect(rim.isEmpty, isFalse);
    for (final (x, _, z) in vertices(rim)) {
      expect((x - land.x).abs(), lessThanOrEqualTo(half + 1e-6));
      expect((z - land.y).abs(), lessThanOrEqualTo(half + 1e-6));
    }
    expect(TileMarksPlan.meshFor(TileMarkKind.moveEdge, marks(moves: {both}, attacks: {both}), ground).isEmpty, isTrue);
  });
}
