import 'dart:typed_data';

import 'package:game_world/game_world.dart';
import 'package:test/test.dart';

const _frame = WorldFrame(originX: 0, originY: 0, width: 10, height: 10);

Uint8List _terrain(String id, {int fill = WorldKind.land}) =>
    MapCodec.encodeTerrain(id: id, frame: _frame, kinds: Uint8List(100)..fillRange(0, 100, fill), mountains: Uint8List(100));

Uint8List _layer(String id, String terrainId, int terrainHash, {WorldFrame frame = _frame}) => MapCodec.encodeRegions(
    id: id,
    terrainId: terrainId,
    terrainHash: terrainHash,
    frame: frame,
    rasterIds: Uint16List(frame.width * frame.height),
    regions: const [Region(id: 'R', name: 'Region')]);

/// A loader over in-memory files that counts how often each is asked for.
class _Files {
  _Files(this.files);

  final Map<String, Uint8List> files;
  final Map<String, int> asked = {};

  Future<Uint8List> call(String key) async {
    asked[key] = (asked[key] ?? 0) + 1;
    await Future<void>.delayed(Duration.zero);
    final f = files[key];
    if (f == null) throw StateError('no file $key');
    return f;
  }
}

void main() {
  setUp(WorldCatalog.reset);
  tearDown(WorldCatalog.reset);

  final terrain = _terrain('land');
  final hash = MapCodec.readHeader(terrain).contentHash;

  test('a map that has not been loaded is a typed error', () {
    expect(() => Maps.worldOf('land'), throwsA(isA<MapNotLoadedError>()));
    expect(() => Maps.layerOf('modern'), throwsA(isA<MapNotLoadedError>().having((e) => e.what, 'what', 'region layer')));
    expect(Maps.has('land'), isFalse);
  });

  test('loads a map and its layer, then serves them synchronously', () async {
    final files = _Files({'land.terrain.bin': terrain, 'land.modern.regions.bin': _layer('modern', 'land', hash)});
    await Maps.ensureLoaded('land', layerId: 'modern', loader: files.call);
    expect(Maps.has('land'), isTrue);
    expect(Maps.worldOf('land').kindAt(3, 3), WorldKind.land);
    expect(Maps.layerOf('modern').regions.single.id, 'R');
    expect(identical(Maps.worldOf('land'), WorldCatalog.terrain('land')), isTrue);
  });

  test('a load is memoised: one read for any number of callers, also at the same time', () async {
    final files = _Files({'land.terrain.bin': terrain, 'land.modern.regions.bin': _layer('modern', 'land', hash)});
    await Future.wait([for (var i = 0; i < 5; i++) Maps.ensureLoaded('land', layerId: 'modern', loader: files.call)]);
    await Maps.ensureLoaded('land', layerId: 'modern', loader: files.call);
    await Maps.ensureLoaded('land', loader: files.call);
    expect(files.asked, {'land.terrain.bin': 1, 'land.modern.regions.bin': 1});
  });

  test('a load that failed can be tried again', () async {
    final files = _Files({});
    await expectLater(Maps.ensureLoaded('land', loader: files.call), throwsA(isA<StateError>()));
    files.files['land.terrain.bin'] = terrain;
    await Maps.ensureLoaded('land', loader: files.call);
    expect(Maps.has('land'), isTrue);
    expect(files.asked['land.terrain.bin'], 2);
  });

  test('a built-in map needs no file', () async {
    final files = _Files({});
    await Maps.ensureLoaded(Maps.europe, loader: files.call);
    expect(files.asked, isEmpty);
    expect(Maps.has(Maps.europe), isTrue);
  });

  test('the built-in layer of Europe has the countries of europeNations in order', () {
    final l = Maps.layerOf(Maps.europeModern);
    expect([for (final r in l.regions) r.id], [for (final n in europeNations) n.id]);
    expect(l.terrainId, Maps.europe);
    expect(l.frame, EuropeWorld.instance.frame);
    var named = 0;
    for (var x = -296; x < 296; x += 5) {
      expect(l.regionIndexAt(x, 0), EuropeRaster.instance.nationIndexAt(x, 0));
      if (l.regionIndexAt(x, 0) >= 0) named++;
    }
    expect(named, greaterThan(10));
    expect(l.regions.first.sites.first.name, europeNations.first.sites.first.name);
  });

  group('files that do not belong together are refused', () {
    test('a file under the wrong id', () async {
      final files = _Files({'land.terrain.bin': _terrain('other')});
      await expectLater(Maps.ensureLoaded('land', loader: files.call), throwsA(isA<MapFormatError>()));
      expect(Maps.has('land'), isFalse);
    });

    test('a layer for another map', () async {
      final files = _Files({'land.terrain.bin': terrain, 'land.modern.regions.bin': _layer('modern', 'elsewhere', hash)});
      await expectLater(Maps.ensureLoaded('land', layerId: 'modern', loader: files.call), throwsA(isA<MapFormatError>()));
      expect(WorldCatalog.layer('modern'), isNull);
    });

    test('a layer made for another version of the map', () async {
      final files = _Files({'land.terrain.bin': terrain, 'land.modern.regions.bin': _layer('modern', 'land', hash + 1)});
      await expectLater(Maps.ensureLoaded('land', layerId: 'modern', loader: files.call), throwsA(isA<MapFormatError>().having((e) => e.message, 'message', contains('another version'))));
    });

    test('a layer with another frame', () async {
      const wide = WorldFrame(originX: 0, originY: 0, width: 12, height: 10);
      final files = _Files({'land.terrain.bin': terrain, 'land.modern.regions.bin': _layer('modern', 'land', hash, frame: wide)});
      await expectLater(Maps.ensureLoaded('land', layerId: 'modern', loader: files.call), throwsA(isA<MapFormatError>()));
    });

    test('a file under the wrong layer id', () async {
      final files = _Files({'land.terrain.bin': terrain, 'land.modern.regions.bin': _layer('other', 'land', hash)});
      await expectLater(Maps.ensureLoaded('land', layerId: 'modern', loader: files.call), throwsA(isA<MapFormatError>()));
    });
  });

  test('a built-in map has no layer in a file', () async {
    await expectLater(Maps.ensureLoaded(Maps.europe, layerId: 'modern', loader: _Files({}).call), throwsA(isA<MapNotLoadedError>()));
    await Maps.ensureLoaded(Maps.europe, layerId: Maps.europeModern, loader: _Files({}).call);
  });

  test('a layer id that another map already uses is refused', () async {
    final other = _terrain('other');
    final files = _Files({
      'land.terrain.bin': terrain,
      'other.terrain.bin': other,
      'land.modern.regions.bin': _layer('modern', 'land', hash),
      'other.modern.regions.bin': _layer('modern', 'other', MapCodec.readHeader(other).contentHash),
    });
    await Maps.ensureLoaded('land', layerId: 'modern', loader: files.call);
    await expectLater(Maps.ensureLoaded('other', layerId: 'modern', loader: files.call), throwsA(isA<MapFormatError>()));
    expect(Maps.layerOf('modern').terrainId, 'land');
  });

  test('a load that is under way when the catalog is reset does not write into the new catalog', () async {
    final files = _Files({'land.terrain.bin': terrain});
    final loading = Maps.ensureLoaded('land', loader: files.call);
    WorldCatalog.reset();
    await loading;
    expect(Maps.has('land'), isFalse);
  });
}
