import 'package:flutter_city_frontend/ui3d/render/terrain_field.dart';
import 'package:game_core/game_core.dart';

/// A small hand made map for tests: everything is grass unless set.
class FakeMap {
  final Map<(int, int), TileType> types = {};
  final Map<(int, int), ResourceType> resources = {};
  TileType fill;

  FakeMap({this.fill = TileType.grass});

  void set(int x, int y, TileType t) => types[(x, y)] = t;

  Tile tileAt(int x, int y) => Tile(
        position: Position(x: x, y: y),
        type: types[(x, y)] ?? fill,
        resourceType: resources[(x, y)],
      );

  TerrainField get field => TerrainField(tileAt);
}
