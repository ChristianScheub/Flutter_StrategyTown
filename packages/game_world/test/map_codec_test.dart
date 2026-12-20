import 'dart:typed_data';

import 'package:game_world/game_world.dart';
import 'package:test/test.dart';

/// A small made-up world: 300 x 270 tiles (2 x 2 chunks, the last ones partial), with a pattern in it.
const _frame = WorldFrame(originX: -150, originY: -100, width: 300, height: 270, kmPerTile: 4);

Uint8List _kinds() => Uint8List.fromList([
      for (var y = 0; y < _frame.height; y++)
        for (var x = 0; x < _frame.width; x++) (x < 20 || y < 10) ? WorldKind.sea : ((x * 7 + y * 3) % 50 == 0 ? WorldKind.river : WorldKind.land),
    ]);

Uint8List _mountains() => Uint8List.fromList([
      for (var y = 0; y < _frame.height; y++)
        for (var x = 0; x < _frame.width; x++) (x > 100 && x < 140 && y > 120 && y < 180) ? 1 : 0,
    ]);

Uint16List _ids() => Uint16List.fromList([
      for (var y = 0; y < _frame.height; y++)
        for (var x = 0; x < _frame.width; x++) (x < 20 || y < 10) ? 0 : (x < 150 ? 2 : (y < 130 ? 3 : (x > 280 ? 1 : 4))),
    ]);

const _regions = [
  Region(id: 'AAA', name: 'Alpha', anchorX: -100, anchorY: 0, color: 0xFFAA0000, strength: 500, sites: [RegionSite('Alphaville', -120, 10), RegionSite('Alphatown', -90, 40)]),
  Region(id: 'BBB', name: 'Beta', strength: 7, sites: [RegionSite('Betaburg', 20, -20)]),
  Region(id: 'CCC', name: 'Gamma'),
];

void main() {
  final kinds = _kinds(), mountains = _mountains();
  final terrain = MapCodec.encodeTerrain(id: 'testland', frame: _frame, kinds: kinds, mountains: mountains, meta: {'tool': 'test', 'n': 3});

  group('a terrain map file', () {
    test('has a header that says what it is', () {
      final h = MapCodec.readHeader(terrain);
      expect(h.kind, MapCodec.kindTerrain);
      expect(h.id, 'testland');
      expect(h.frame, _frame);
      expect(h.terrainId, '');
      expect(h.terrainHash, 0);
      expect(h.meta, {'tool': 'test', 'n': 3});
    });

    test('decodes to the cells it was made from, in every chunk', () {
      final w = RasterWorld.fromBytes(terrain);
      expect(w.id, 'testland');
      expect(w.frame, _frame);
      for (var y = 0; y < _frame.height; y++) {
        for (var x = 0; x < _frame.width; x++) {
          final tx = _frame.originX + x, ty = _frame.originY + y;
          expect(w.kindAt(tx, ty), kinds[y * _frame.width + x], reason: 'kind at $tx,$ty');
          expect(w.isMountain(tx, ty), mountains[y * _frame.width + x] != 0, reason: 'mountain at $tx,$ty');
        }
      }
    });

    test('is all sea outside its frame, whatever the distance', () {
      final w = RasterWorld.fromBytes(terrain);
      for (final (x, y) in [(-151, 0), (150, 0), (0, -101), (0, 170), (100000, 100000), (-100000, 5)]) {
        expect(w.kindAt(x, y), WorldKind.sea, reason: '$x,$y');
        expect(w.isMountain(x, y), isFalse);
      }
    });

    test('offers the capabilities the engine asks for', () {
      final w = RasterWorld.fromBytes(terrain);
      expect(w.relief, isNotNull);
      expect(w.frame, _frame);
      expect(w.nationIndexAt(0, 0), -1);
    });

    test('is small where the world is simple: a sea of 1,000 x 1,000 tiles costs a few bytes per chunk', () {
      const big = WorldFrame(originX: 0, originY: 0, width: 1000, height: 1000);
      final sea = Uint8List(1000 * 1000)..fillRange(0, 1000 * 1000, WorldKind.sea);
      final bytes = MapCodec.encodeTerrain(id: 'sea', frame: big, kinds: sea, mountains: Uint8List(1000 * 1000));
      expect(bytes.length, lessThan(600));
      expect(RasterWorld.fromBytes(bytes).kindAt(999, 999), WorldKind.sea);
    });

    test('is the same bytes every time it is made', () {
      expect(MapCodec.encodeTerrain(id: 'testland', frame: _frame, kinds: kinds, mountains: mountains, meta: {'tool': 'test', 'n': 3}), terrain);
    });
  });

  group('a damaged file is a typed error, never a half-read world', () {
    test('wrong magic', () {
      final bad = Uint8List.fromList(terrain)..[0] = 0x58;
      expect(() => RasterWorld.fromBytes(bad), throwsA(isA<MapFormatError>()));
    });

    test('another schema', () {
      final bad = Uint8List.fromList(terrain)..[4] = 9;
      expect(() => RasterWorld.fromBytes(bad), throwsA(isA<MapFormatError>().having((e) => e.message, 'message', contains('schema 9'))));
    });

    test('a changed byte (the hash does not match)', () {
      final bad = Uint8List.fromList(terrain)..[terrain.length - 5] ^= 0xff;
      expect(() => RasterWorld.fromBytes(bad), throwsA(isA<MapFormatError>().having((e) => e.message, 'message', contains('hash'))));
    });

    test('a file that is cut off', () {
      for (final n in [0, 10, 31, 40, terrain.length ~/ 2, terrain.length - 1]) {
        expect(() => RasterWorld.fromBytes(Uint8List.sublistView(terrain, 0, n)), throwsA(isA<MapFormatError>()), reason: '$n bytes');
      }
    });

    test('a region layer is not a terrain map and the other way round', () {
      final layer = MapCodec.encodeRegions(id: 'l', terrainId: 'testland', terrainHash: 1, frame: _frame, rasterIds: _ids(), regions: _regions);
      expect(() => RasterWorld.fromBytes(layer), throwsA(isA<MapFormatError>()));
      expect(() => RegionLayer.fromBytes(terrain), throwsA(isA<MapFormatError>()));
    });
  });

  group('a region layer file', () {
    final ids = _ids();
    final bytes = MapCodec.encodeRegions(
      id: 'modern',
      terrainId: 'testland',
      terrainHash: MapCodec.readHeader(terrain).contentHash,
      frame: _frame,
      rasterIds: ids,
      regions: _regions,
      nameOverrides: {'Alphaville': 'Alpha City'},
      namePool: ['Newtown', 'Oldtown'],
    );

    test('says which terrain it is made for', () {
      final l = RegionLayer.fromBytes(bytes);
      expect((l.id, l.terrainId), ('modern', 'testland'));
      expect(l.terrainHash, MapCodec.readHeader(terrain).contentHash);
      expect(l.frame, _frame);
    });

    test('has the region table back, sites in order', () {
      final l = RegionLayer.fromBytes(bytes);
      expect([for (final r in l.regions) r.id], ['AAA', 'BBB', 'CCC']);
      final a = l.regions.first;
      expect((a.name, a.anchorX, a.anchorY, a.color, a.strength), ('Alpha', -100, 0, 0xFFAA0000, 500));
      expect([for (final s in a.sites) (s.name, s.x, s.y)], [('Alphaville', -120, 10), ('Alphatown', -90, 40)]);
      expect(l.regions[2].sites, isEmpty);
      expect(l.indexOf('BBB'), 1);
      expect(l.indexOf('ZZZ'), -1);
    });

    test('has the names that replace and the names for new cities', () {
      final l = RegionLayer.fromBytes(bytes);
      expect(l.nameOfSite(l.regions.first.sites.first), 'Alpha City');
      expect(l.nameOfSite(l.regions.first.sites.last), 'Alphatown');
      expect(l.namePool, ['Newtown', 'Oldtown']);
    });

    test('says the region of every tile, in every chunk', () {
      final l = RegionLayer.fromBytes(bytes);
      for (var y = 0; y < _frame.height; y++) {
        for (var x = 0; x < _frame.width; x++) {
          final id = ids[y * _frame.width + x];
          final tx = _frame.originX + x, ty = _frame.originY + y;
          expect(l.rasterAt(tx, ty), id, reason: 'raster at $tx,$ty');
          expect(l.regionIndexAt(tx, ty), id < RegionLayer.firstRegion ? -1 : id - RegionLayer.firstRegion);
        }
      }
    });

    test('has no region outside its frame', () {
      final l = RegionLayer.fromBytes(bytes);
      expect(l.regionIndexAt(5000, 5000), -1);
      expect(l.rasterAt(-5000, 0), RegionLayer.none);
    });
  });
}
