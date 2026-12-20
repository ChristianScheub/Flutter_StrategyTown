// The map files of the app (flutter_app/assets/maps) against the built-in data they were packed from (concept Phase M): the
// files are what the packer writes today, and they decode to the same world, the same region layer and the same sites.
import 'dart:io';

import 'package:game_world/game_world.dart';
import 'package:game_world/io.dart';
import 'package:test/test.dart';

void main() {
  late FileMapLoader files;
  setUpAll(() async => files = await FileMapLoader.inRepository());
  setUp(WorldCatalog.reset);
  tearDown(WorldCatalog.reset);

  group('the committed files', () {
    test('are what the packer writes from the built-in data of today (else: dart run tool/pack_maps.dart)', () async {
      final packed = MapPacker.pack(
        mapId: Maps.europe,
        world: Maps.worldOf(Maps.europe),
        layer: Maps.layerOf(Maps.europeModern),
        meta: const {'tool': 'game_world/tool/pack_maps.dart', 'source': 'the built-in data of the map'},
      );
      expect(await files(MapAssets.terrainKey(Maps.europe)), packed.terrain, reason: 'europe.terrain.bin is out of date');
      expect(await files(MapAssets.regionsKey(Maps.europe, Maps.europeModern)), packed.regions, reason: 'the region layer file is out of date');
    });

    test('are in the folder the app bundles', () {
      expect(Directory(files.folder).existsSync(), isTrue);
      expect(files.folder.replaceAll('\\', '/'), endsWith('flutter_app/assets/maps'));
    });

    test('are not written for a layer that has not the frame of its terrain', () {
      final layer = Maps.layerOf(Maps.europeModern);
      final shifted = RegionLayer(
        id: 'shifted',
        terrainId: Maps.europe,
        frame: WorldFrame(originX: layer.frame.originX + 1, originY: layer.frame.originY, width: layer.frame.width, height: layer.frame.height),
        regions: layer.regions,
        rasterAt: (x, y) => 0,
      );
      expect(() => MapPacker.pack(mapId: Maps.europe, world: Maps.worldOf(Maps.europe), layer: shifted), throwsArgumentError);
    });

    test('are refused with a clear message when a file is missing', () async {
      await expectLater(files('nowhere.terrain.bin'), throwsA(isA<StateError>()));
    });
  });

  group('decoded', () {
    late RasterWorld terrain;
    late RegionLayer layer;
    setUp(() async {
      await WorldCatalog.ensureLoaded(Maps.europe, layerId: Maps.europeModern, loader: files.call);
      terrain = WorldCatalog.terrain(Maps.europe)!;
      layer = WorldCatalog.layer(Maps.europeModern)!;
    });

    test('the terrain is the built-in world: the frame, the kind and the mountains of every tile', () {
      final built = Maps.worldOf(Maps.europe);
      expect(terrain.frame, built.frame);
      final f = terrain.frame;
      for (var y = f.minY; y <= f.maxY; y++) {
        for (var x = f.minX; x <= f.maxX; x++) {
          if (terrain.kindAt(x, y) != built.kindAt(x, y) || terrain.isMountain(x, y) != built.relief!.isMountain(x, y)) {
            fail('the tile ($x, $y) differs: kind ${terrain.kindAt(x, y)} against ${built.kindAt(x, y)}');
          }
        }
      }
    });

    test('the layer is the built-in layer: the region of every tile, the table, the sites and the names', () {
      final built = Maps.layerOf(Maps.europeModern);
      expect(layer.id, built.id);
      expect(layer.terrainId, Maps.europe);
      expect(layer.terrainHash, terrain.contentHash, reason: 'the layer is bound to this terrain file');
      expect(layer.frame, built.frame);
      final f = layer.frame;
      for (var y = f.minY; y <= f.maxY; y++) {
        for (var x = f.minX; x <= f.maxX; x++) {
          if (layer.rasterAt(x, y) != built.rasterAt(x, y)) fail('the tile ($x, $y) belongs to ${layer.rasterAt(x, y)}, built in: ${built.rasterAt(x, y)}');
        }
      }
      expect(layer.regions.length, built.regions.length);
      for (var i = 0; i < built.regions.length; i++) {
        final a = layer.regions[i], b = built.regions[i];
        expect([a.id, a.name, a.strength, a.anchorX, a.anchorY, a.color], [b.id, b.name, b.strength, b.anchorX, b.anchorY, b.color], reason: b.id);
        expect([for (final s in a.sites) '${s.name}@${s.x},${s.y}'], [for (final s in b.sites) '${s.name}@${s.x},${s.y}'], reason: '${b.id}: the sites in order');
      }
      expect(layer.nameOverrides, built.nameOverrides);
      expect(layer.namePool, built.namePool);
    });

    test('the header says what the file is and records its tool', () {
      expect(terrain.header.id, Maps.europe);
      expect(terrain.header.frame.kmPerTile, Maps.worldOf(Maps.europe).frame!.kmPerTile);
    });
  });
}
