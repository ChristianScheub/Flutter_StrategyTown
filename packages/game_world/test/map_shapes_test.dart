import 'package:game_world/game_world.dart';
import 'package:test/test.dart';

bool _walk(DrawnMap m, int x, int y) =>
    m.frame.contains(x, y) && !const [GroundKind.water, GroundKind.fish, GroundKind.mountain].contains(m.groundAt(x, y));

/// Why [m] could not be played, or null: the rules of the concept (section 6.2), counted here on their own.
String? _fault(DrawnMap m) {
  final starts = m.starts;
  final reached = <(int, int)>{starts.first}, todo = [starts.first];
  while (todo.isNotEmpty) {
    final (x, y) = todo.removeLast();
    for (final (nx, ny) in [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]) {
      if (_walk(m, nx, ny) && reached.add((nx, ny))) todo.add((nx, ny));
    }
  }
  for (final (x, y) in starts) {
    if (m.groundAt(x, y) != GroundKind.grass) return 'start $x,$y is not free grass';
    var round = 0;
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        if ((dx != 0 || dy != 0) && _walk(m, x + dx, y + dy)) round++;
      }
    }
    if (round < 4) return 'start $x,$y is hemmed in';
    if (!reached.contains((x, y))) return 'start $x,$y is cut off';
    for (final (a, b) in starts) {
      if ((a, b) != (x, y) && (a - x).abs() + (b - y).abs() < MapShapes.minStartDistance) return 'starts too close';
    }
    for (final (kind, reach) in [
      (GroundKind.forest, MapShapes.resourceReach),
      (GroundKind.stone, MapShapes.resourceReach),
      (GroundKind.food, MapShapes.resourceReach),
      (GroundKind.iron, MapShapes.ironReach),
    ]) {
      var near = false;
      for (var dy = -reach; dy <= reach && !near; dy++) {
        for (var dx = -reach; dx <= reach && !near; dx++) {
          near = dx.abs() + dy.abs() <= reach && m.groundAt(x + dx, y + dy) == kind;
        }
      }
      if (!near) return 'start $x,$y has no ${kind.name}';
    }
  }
  return null;
}

int _count(DrawnMap m, String chars) => m.rows.fold(0, (n, r) => n + r.split('').where(chars.contains).length);

void main() {
  test('every shape at the ends of the sliders can be played, with as many places as asked', () {
    for (final shape in MapShape.values) {
      for (final size in [48, 64, 96]) {
        for (var ends = 0; ends < 8; ends++) {
          for (var seed = 0; seed < 3; seed++) {
            for (final places in [2, 5, 9]) {
              final recipe = MapRecipe(
                  shape: shape, size: size, seed: seed * 1009 + ends, water: ends & 1 == 0 ? 0 : 100, forest: ends & 2 == 0 ? 0 : 100, mountains: ends & 4 == 0 ? 0 : 100);
              final map = MapShapes.generate(recipe, places: places);
              final what = '${recipe.toJson()} places $places';
              expect(map.width, size, reason: what);
              expect(map.starts, hasLength(places), reason: what);
              expect(_fault(map), isNull, reason: what);
            }
          }
        }
      }
    }
  });

  test('the same recipe gives the same map, another seed another one', () {
    const recipe = MapRecipe(shape: MapShape.island, seed: 4);
    expect(MapShapes.generate(recipe).id, MapShapes.generate(recipe).id);
    expect(MapShapes.generate(recipe.copyWith(seed: 5)).id, isNot(MapShapes.generate(recipe).id));
  });

  test('the sliders change how much water, forest and mountain there is', () {
    for (final shape in MapShape.values) {
      final low = MapRecipe(shape: shape, seed: 2, water: 0, forest: 0, mountains: 0);
      int count(MapRecipe r, String chars) => _count(MapShapes.generate(r), chars);
      expect(count(low.copyWith(water: 100), '~h'), greaterThan(count(low, '~h')), reason: shape.name);
      expect(count(low.copyWith(forest: 100), 'f'), greaterThan(count(low, 'f')), reason: shape.name);
      expect(count(low.copyWith(mountains: 100), '^I'), greaterThan(count(low, '^I')), reason: shape.name);
    }
  });

  test('one more place at a time until none is left, and every map stays playable', () {
    var map = MapShapes.generate(const MapRecipe(shape: MapShape.lakes, seed: 1), places: 2);
    while (true) {
      final next = MapShapes.addStart(map);
      if (next == null) break;
      expect(next.starts.length, map.starts.length + 1);
      expect(next.starts.take(map.starts.length), map.starts, reason: 'the others stay where they are');
      expect(_fault(next), isNull);
      map = next;
    }
    expect(map.starts.length, greaterThanOrEqualTo(5));
    expect(map.starts.length, lessThanOrEqualTo(DrawnMap.maxStarts));
  });

  test('a recipe comes back from its JSON, anything else gives none', () {
    const recipe = MapRecipe(shape: MapShape.twoValleys, seed: 77, size: 96, water: 10, forest: 20, mountains: 90);
    expect(MapRecipe.fromJson(recipe.toJson())!.toJson(), recipe.toJson());
    expect(MapRecipe.fromJson({...recipe.toJson(), 'shape': 'moon'}), isNull);
    expect(MapRecipe.fromJson({...recipe.toJson(), 'size': 4000}), isNull);
    expect(MapRecipe.fromJson('x'), isNull);
    expect(MapRecipe.fromJson({...recipe.toJson(), 'water': 400})!.water, 100);
  });
}
