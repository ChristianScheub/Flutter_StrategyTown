import 'dart:typed_data';

import 'package:game_world/game_world.dart';
import 'package:test/test.dart';

// The raster is read chunk by chunk into a bounded cache (concept 6.14 item 1): a big map costs memory only where it is looked at.

void main() {
  // 4,096 x 4,096 tiles = 16 x 16 chunks. Land with a river (column 1234) and an island of mountains.
  const frame = WorldFrame(originX: -2048, originY: -2048, width: 4096, height: 4096);
  late Uint8List file;

  int kindOf(int x, int y) => x == 1234 - 2048 ? WorldKind.river : ((x + y).isEven && x < 100 ? WorldKind.sea : WorldKind.land);
  bool mountainOf(int x, int y) => x > 500 && x < 700 && y > 300 && y < 340;

  setUpAll(() {
    final kinds = Uint8List(frame.width * frame.height), mountains = Uint8List(frame.width * frame.height);
    for (var row = 0; row < frame.height; row++) {
      for (var col = 0; col < frame.width; col++) {
        final x = col + frame.originX, y = row + frame.originY;
        kinds[row * frame.width + col] = kindOf(x, y);
        mountains[row * frame.width + col] = mountainOf(x, y) ? 1 : 0;
      }
    }
    file = MapCodec.encodeTerrain(id: 'big', frame: frame, kinds: kinds, mountains: mountains);
  });

  test('decodes nothing until a tile is asked for', () {
    final w = RasterWorld.fromBytes(file);
    expect(w.cachedChunks, 0);
    expect(w.kindAt(0, 0), kindOf(0, 0));
    expect(w.cachedChunks, 1, reason: 'one chunk of the kinds');
  });

  test('keeps at most 64 chunks per plane however much of the map is looked at', () {
    final w = RasterWorld.fromBytes(file, cacheLimit: 64);
    for (var cy = 0; cy < 16; cy++) {
      for (var cx = 0; cx < 16; cx++) {
        final x = frame.originX + cx * 256 + 7, y = frame.originY + cy * 256 + 9;
        expect(w.kindAt(x, y), kindOf(x, y), reason: '$x,$y');
        expect(w.isMountain(x, y), mountainOf(x, y));
        expect(w.cachedChunks, lessThanOrEqualTo(128), reason: 'two planes of at most 64');
      }
    }
    expect(w.cachedChunks, 128);
  });

  test('an evicted chunk is read again and gives the same tiles', () {
    final w = RasterWorld.fromBytes(file, cacheLimit: 4);
    final probes = [for (var i = 0; i < 6; i++) (frame.originX + i * 256 + 1, frame.originY + 5)];
    final first = [for (final (x, y) in probes) w.kindAt(x, y)];
    expect(w.cachedChunks, 4, reason: 'six chunks were read, four are kept');
    expect([for (final (x, y) in probes) w.kindAt(x, y)], first, reason: 'the first two were evicted and are read again');
    for (final (x, y) in probes) {
      expect(w.kindAt(x, y), kindOf(x, y));
    }
  });

  test('every tile of the map reads as it was written, whatever is cached', () {
    final w = RasterWorld.fromBytes(file, cacheLimit: 3);
    for (var y = frame.originY; y < frame.originY + frame.height; y += 97) {
      for (var x = frame.originX; x < frame.originX + frame.width; x += 89) {
        expect(w.kindAt(x, y), kindOf(x, y), reason: '$x,$y');
        expect(w.isMountain(x, y), mountainOf(x, y));
      }
    }
  });

  test('a region layer of the same size is read the same way', () {
    final ids = Uint16List(frame.width * frame.height);
    for (var row = 0; row < frame.height; row++) {
      for (var col = 0; col < frame.width; col++) {
        ids[row * frame.width + col] = col < 2000 ? 2 : (row < 1000 ? 3 : 0);
      }
    }
    final layerFile = MapCodec.encodeRegions(
        id: 'l', terrainId: 'big', terrainHash: 0, frame: frame, rasterIds: ids, regions: const [Region(id: 'W', name: 'West'), Region(id: 'E', name: 'East')]);
    final l = RegionLayer.fromBytes(layerFile, cacheLimit: 8);
    expect(l.regionIndexAt(frame.originX + 5, frame.originY + 5), 0);
    expect(l.regionIndexAt(frame.originX + 3000, frame.originY + 5), 1);
    expect(l.regionIndexAt(frame.originX + 3000, frame.originY + 3000), -1);
    for (var i = 0; i < 40; i++) {
      l.regionIndexAt(frame.originX + i * 100, frame.originY + i * 100);
    }
  });
}
