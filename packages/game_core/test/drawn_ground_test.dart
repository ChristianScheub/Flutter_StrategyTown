import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  test('a fish tile of a drawn map is water with food, and no other fish appear', () {
    final map = DrawnMap(name: 'Fish', rows: ['h~'.padRight(32, '~'), for (var y = 1; y < 32; y++) '~' * 32]);
    Maps.register(map.id, DrawnWorld(map));
    final tiles = TileMap.fixed(map.id, seed: 1);
    final fish = tiles.getTile(Position(x: -16, y: -16));
    expect(fish.type, TileType.water);
    expect(fish.resourceType, ResourceType.food);
    expect(fish.resourceAmount, 60);
    expect([for (var x = -15; x < 16; x++) tiles.getTile(Position(x: x, y: 0)).resourceType], everyElement(isNull));
  });
}
