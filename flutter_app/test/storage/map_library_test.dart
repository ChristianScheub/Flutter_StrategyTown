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

  test('writes that meet do not lose an edit or bring a deleted map back', () async {
    final one = (await MapLibrary.save(map())).key!;
    await Future.wait([MapLibrary.save(map('Mine', 9), key: one), MapLibrary.rename(one, 'New')]);
    final both = (await MapLibrary.read(one))!.map;
    expect((both.name, both.id), ('New', map('x', 9).id));

    await Future.wait([MapLibrary.delete(one), MapLibrary.rename(one, 'Ghost')]);
    expect(await MapLibrary.list(), isEmpty);

    final two = (await MapLibrary.save(map())).key!;
    await Future.wait([MapLibrary.copy(two), MapLibrary.copy(two)]);
    expect((await MapLibrary.list()).map((m) => m.map.name), unorderedEquals(['Mine', 'Mine 2', 'Mine 3']));
  });

  testWidgets('a write in one test does not block the next (first)', (tester) async {
    await MapLibrary.save(map());
  });

  testWidgets('a write in one test does not block the next (second)', (tester) async {
    expect((await MapLibrary.save(map())).problem, isNull);
  });

  test('an entry the store cannot give does not hide the others', () async {
    final one = (await MapLibrary.save(map())).key!;
    store.values['map.1'] = 'x';
    SaveStore.pinned = _Broken(store, 'map.1');
    expect((await MapLibrary.list()).map((m) => m.key), [one]);
    expect(await MapLibrary.read('map.1'), isNull);
    expect((await MapLibrary.copy('map.1')).problem, MapStoreProblem.failed);
  });

  test('a move never puts an older map over a newer one, and undoes what it replaced when it fails', () async {
    Future<String> entryOf(DrawnMap m, DateTime at) async {
      final other = MemoryStore();
      SaveStore.pinned = other;
      final key = (await MapLibrary.save(m, now: at)).key!;
      SaveStore.pinned = store;
      return other.values[key]!;
    }

    final old = await entryOf(map('old'), DateTime(2026, 1, 1)), fresh = await entryOf(map('new'), DateTime(2026, 2, 1));
    for (final (inFrom, inTo, expected) in [(old, fresh, fresh), (fresh, old, fresh)]) {
      final from = MemoryStore()..values['map.5'] = inFrom;
      final to = MemoryStore()..values['map.5'] = inTo;
      await moveSaves(from: from, to: to);
      expect(to.values['map.5'], expected);
      expect(from.values, isEmpty);
    }

    // A move that fails later: the older map in the target is back.
    final from = MemoryStore()..values.addAll({'map.5': fresh, 'game_save_list': '["not an entry"]'});
    final to = MemoryStore()..values['map.5'] = old;
    await expectLater(moveSaves(from: from, to: to), throwsA(anything));
    expect(to.values['map.5'], old);

    // A full target: nothing arrives, nothing is lost.
    final maps = MemoryStore()..values['map.5'] = fresh;
    final full = MemoryStore()..room = 1;
    await expectLater(moveSaves(from: maps, to: full), throwsA(isA<SaveStoreFull>()));
    expect(maps.values, {'map.5': fresh});
    expect(full.values, isEmpty);
  });

  test('an imported text becomes a new map and overwrites none', () async {
    final one = (await MapLibrary.save(map(), recipe: recipe)).key!;
    final text = MapLibrary.exportText(map())!;

    final done = await MapLibrary.importText(text, fallback: 'Imported');
    expect(done.key, isNot(one));
    final got = (await MapLibrary.read(done.key!))!;
    expect((got.map.id, got.map.name, got.recipe), (map().id, 'Mine 2', null));
    expect((await MapLibrary.list()), hasLength(2));

    final unnamed = DrawnMap(name: ' \u202e ', rows: map().rows, starts: map().starts);
    final other = await MapLibrary.importText(MapText.write(unnamed), fallback: 'Imported');
    expect((await MapLibrary.read(other.key!))!.map.name, 'Imported');
  });

  test('a draft is not passed on, but a text of one is taken in as a draft', () async {
    final draft = DrawnMap(name: 'Draft', rows: map().rows);
    expect(MapLibrary.exportText(draft), isNull);
    final done = await MapLibrary.importText(MapText.write(draft), fallback: 'Imported');
    expect((await MapLibrary.read(done.key!))!.map.starts, isEmpty);
  });

  test('an import that cannot be read or kept says why', () async {
    final bad = await MapLibrary.importText('hello', fallback: 'Imported');
    expect((bad.key, bad.unreadable, bad.problem), (null, MapTextProblem.notAMap, null));
    store.room = 0;
    final full = await MapLibrary.importText(MapText.write(map()), fallback: 'Imported');
    expect((full.key, full.problem), (null, MapStoreProblem.full));
    expect(await MapLibrary.list(), isEmpty);
  });
}

/// A store that cannot read one of its keys, as a damaged file.
class _Broken extends MemoryStore {
  _Broken(MemoryStore of, this.bad) {
    values.addAll(of.values);
  }

  final String bad;

  @override
  Future<String?> read(String key) async => key == bad ? throw const FormatException('not UTF-8') : super.read(key);
}
