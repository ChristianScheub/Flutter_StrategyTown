import 'package:flutter_city_frontend/services/map_library.dart';
import 'package:flutter_city_frontend/services/storage/move_saves.dart';
import 'package:flutter_city_frontend/services/storage/save_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'save_storage_test.dart' show MemoryStore;

void main() {
  late MemoryStore store;
  late SaveStore? before;
  setUp(() {
    before = SaveStore.pinned;
    SaveStore.pinned = store = MemoryStore();
  });
  tearDown(() => SaveStore.pinned = before);

  const recipe = MapRecipe(shape: MapShape.lakes, seed: 3);
  DrawnMap map([String name = 'Mine', int seed = 3]) => MapShapes.generate(recipe.copyWith(seed: seed), name: name);

  test('keeps maps with what they were shaped from, the last changed first', () async {
    final one = await MapLibrary.save(map(), recipe: recipe, now: DateTime(2026, 1, 1));
    final two = await MapLibrary.save(map('Other', 4), now: DateTime(2026, 1, 2));
    var all = await MapLibrary.list();
    expect(all.map((m) => m.key), [two.key, one.key]);
    expect(all.last.map.id, map().id);
    expect(all.last.recipe!.toJson(), recipe.toJson());
    expect(all.first.recipe, isNull);

    // Edited, it keeps its key and comes first.
    final again = await MapLibrary.save(map('Mine', 9), key: one.key, now: DateTime(2026, 1, 3));
    expect(again.key, one.key);
    all = await MapLibrary.list();
    expect(all.map((m) => m.key), [one.key, two.key]);
    expect(all.first.map.id, map('x', 9).id);

    await MapLibrary.delete(one.key!);
    expect((await MapLibrary.list()).map((m) => m.key), [two.key]);
    expect(await MapLibrary.read(one.key!), isNull);
  });

  test('copies and renames, with names that are clean and not taken twice', () async {
    final one = (await MapLibrary.save(map(), recipe: recipe)).key!;
    final copy = (await MapLibrary.copy(one)).key!;
    expect((await MapLibrary.read(copy))!.map.name, 'Mine 2');
    expect((await MapLibrary.read(copy))!.recipe, isNotNull);
    expect((await MapLibrary.copy(one)).key, isNotNull);
    expect((await MapLibrary.list()).map((m) => m.map.name), containsAll(['Mine', 'Mine 2', 'Mine 3']));

    await MapLibrary.rename(one, '  Two\nvalleys\u202e  ');
    expect((await MapLibrary.read(one))!.map.name, 'Twovalleys');
    await MapLibrary.rename(one, '   ');
    expect((await MapLibrary.read(one))!.map.name, 'Twovalleys', reason: 'an empty name keeps the old one');
    expect(MapLibrary.cleanName('x' * 90).length, MapLibrary.maxNameLength);
    expect((await MapLibrary.freeName('Twovalleys', except: one)), 'Twovalleys');
  });

  test('a full storage keeps what was there and says so', () async {
    final one = (await MapLibrary.save(map())).key!;
    final kept = store.values[one];
    store.room = kept!.length + 10;
    final bigger = await MapLibrary.save(MapShapes.generate(recipe.copyWith(size: 96)), key: one);
    expect(bigger.problem, MapStoreProblem.full);
    expect((await MapLibrary.save(map('New', 5))).problem, MapStoreProblem.full);
    expect(store.values, {one: kept});
  });

  test('what does not arrive as written is not stored', () async {
    store.damages = true;
    expect((await MapLibrary.save(map())).problem, MapStoreProblem.failed);
    expect(store.values, isEmpty);
  });

  test('takes no more maps than the limit, but changes those it has', () async {
    String? last;
    for (var i = 0; i < MapLibrary.maxMaps; i++) {
      last = (await MapLibrary.save(map('m$i'))).key;
    }
    expect((await MapLibrary.save(map('one more'))).problem, MapStoreProblem.tooMany);
    expect((await MapLibrary.save(map('again'), key: last)).key, last);
  });

  test('leaves a damaged entry where it is and does not list it', () async {
    store.values['${MapLibrary.keyPrefix}1'] = '{"map": 3}';
    store.values['${MapLibrary.keyPrefix}2'] = 'not json';
    await MapLibrary.save(map());
    expect((await MapLibrary.list()), hasLength(1));
    expect(store.values, hasLength(3));
  });

  test('maps move with the saves to another store', () async {
    final one = (await MapLibrary.save(map())).key!;
    expect(isSaveKey(one), isTrue);
    final to = MemoryStore();
    await moveSaves(from: store, to: to);
    expect(to.values[one], isNotNull);
    expect(store.values.containsKey(one), isFalse);
  });
}
