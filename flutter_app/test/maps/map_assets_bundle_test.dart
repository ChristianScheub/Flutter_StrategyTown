// The map files as the app reads them: through the asset bundle (what the web, Android and iOS builds ship), into the same
// world the built-in data makes (concept Phase M, K-09).
import 'dart:io';

import 'package:flutter_city_frontend/services/map_assets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(WorldCatalog.reset);
  tearDown(WorldCatalog.reset);

  test('the bundle holds the files of Europe, byte for byte what is in the folder', () async {
    for (final key in [MapAssets.terrainKey(Maps.europe), MapAssets.regionsKey(Maps.europe, Maps.europeModern)]) {
      final bundled = await loadMapAsset(key);
      expect(bundled, File('$mapAssetFolder/$key').readAsBytesSync(), reason: key);
    }
  });

  test('load into the same world as the built-in data: the frame, a row of tiles and the regions', () async {
    await WorldCatalog.ensureLoaded(Maps.europe, layerId: Maps.europeModern, loader: loadMapAsset);
    final terrain = WorldCatalog.terrain(Maps.europe)!, layer = WorldCatalog.layer(Maps.europeModern)!;
    final built = Maps.worldOf(Maps.europe), builtLayer = Maps.layerOf(Maps.europeModern);
    expect(terrain.frame, built.frame);
    final f = terrain.frame;
    for (var y = f.minY; y <= f.maxY; y += 7) {
      for (var x = f.minX; x <= f.maxX; x += 3) {
        expect(terrain.kindAt(x, y), built.kindAt(x, y), reason: '($x, $y)');
        expect(layer.rasterAt(x, y), builtLayer.rasterAt(x, y), reason: '($x, $y)');
      }
    }
    expect([for (final r in layer.regions) r.id], [for (final r in builtLayer.regions) r.id]);
  });

  test('the app gives its providers the bundle loader', () async {
    final c = ProviderContainer(overrides: appOverrides);
    addTearDown(c.dispose);
    final bytes = await c.read(mapBytesLoaderProvider)(MapAssets.terrainKey(Maps.europe));
    expect(bytes.length, greaterThan(1000));
    expect(String.fromCharCodes(bytes.take(4)), 'GWMP', reason: 'the magic of a map file');
  });
}
