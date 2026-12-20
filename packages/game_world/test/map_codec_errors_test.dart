import 'dart:typed_data';

import 'package:game_world/game_world.dart';
import 'package:test/test.dart';

// Files that carry a correct hash but a wrong body: what a buggy writer would produce. They must all be refused
// as a MapFormatError at load, never survive until a tile is asked for (the checks that need a chunk run when it is decoded).

const _frame = WorldFrame(originX: 0, originY: 0, width: 20, height: 10);

Uint8List _terrain() => MapCodec.encodeTerrain(
    id: 't', frame: _frame, kinds: Uint8List(200)..fillRange(0, 200, WorldKind.land), mountains: Uint8List(200));

Uint16List _ids() => Uint16List.fromList([for (var i = 0; i < 200; i++) i < 100 ? 2 : 3]);

Uint8List _layer({List<Region> regions = const [Region(id: 'A', name: 'A'), Region(id: 'B', name: 'B')], Uint16List? ids}) =>
    MapCodec.encodeRegions(id: 'l', terrainId: 't', terrainHash: 7, frame: _frame, rasterIds: ids ?? _ids(), regions: regions);

/// [file] with its hash made right again after a change of the body.
Uint8List _rehash(Uint8List file) {
  final out = Uint8List.fromList(file);
  ByteData.sublistView(out).setUint32(28, MapCodec.fnv1a(out, 32), Endian.little);
  return out;
}

/// [file] (a region layer) with its region table replaced by [json], padded with blanks to the old length, and the hash made right.
Uint8List _withTable(Uint8List file, String json) {
  final marker = '{"regions"'.codeUnits;
  var at = -1;
  for (var i = file.length - marker.length; i >= 0 && at < 0; i--) {
    var same = true;
    for (var k = 0; k < marker.length && same; k++) {
      same = file[i + k] == marker[k];
    }
    if (same) at = i;
  }
  final length = file.length - at;
  if (json.length > length) throw StateError('the replacement is longer than the table');
  final out = Uint8List.fromList(file)..setRange(at, file.length, json.padRight(length).codeUnits);
  return _rehash(out);
}

void main() {
  group('the content hash', () {
    test('is plain 32-bit FNV-1a (checked against a BigInt reference, so it needs no 64-bit product)', () {
      BigInt ref(List<int> bytes) {
        var h = BigInt.parse('811c9dc5', radix: 16);
        final prime = BigInt.parse('01000193', radix: 16), mask = BigInt.parse('ffffffff', radix: 16);
        for (final b in bytes) {
          h = ((h ^ BigInt.from(b)) * prime) & mask;
        }
        return h;
      }

      final bytes = Uint8List.fromList([for (var i = 0; i < 5000; i++) (i * 7919 + (i >> 3) * 31) & 0xff]);
      expect(BigInt.from(MapCodec.fnv1a(bytes)), ref(bytes));
      expect(BigInt.from(MapCodec.fnv1a(bytes, 100)), ref(bytes.sublist(100)));
      expect(MapCodec.fnv1a(Uint8List(0)), 0x811c9dc5);
    });
  });

  group('a body that does not fit its header', () {
    test('trailing bytes after the last chunk of a terrain map', () {
      final bad = _rehash(Uint8List.fromList([..._terrain(), 1, 2, 3]));
      expect(() => RasterWorld.fromBytes(bad), throwsA(isA<MapFormatError>().having((e) => e.message, 'message', contains('after its last chunk'))));
    });

    test('trailing bytes after the region table', () {
      final bad = _rehash(Uint8List.fromList([..._layer(), 9]));
      expect(() => RegionLayer.fromBytes(bad), throwsA(isA<MapFormatError>().having((e) => e.message, 'message', contains('after its region table'))));
    });

    test('a region table that is not JSON, and one that has the wrong shape', () {
      for (final table in ['x' * 20, '[1,2,3]', '{"regions":[{"id":1}]}', '{"regions":[{"id":"A","name":"A","anchor":[1]}]}']) {
        expect(() => RegionLayer.fromBytes(_withTable(_layer(), table)), throwsA(isA<MapFormatError>()), reason: table);
      }
    });

    test('a run that does not fit its chunk, and a chunk that is too short (found when the chunk is read)', () {
      final w = RasterWorld.fromBytes(_terrain());
      expect(w.kindAt(0, 0), WorldKind.land);
      // The first plane (kinds): one run (value, length) = (land, 200); make the length 201 (varint 0xC9 0x01).
      final good = _terrain();
      final h = MapCodec.readHeader(good);
      final at = h.bodyOffset + 4; // after the u32 length of the first plane
      expect(good.sublist(at, at + 3), [WorldKind.land, 0xC8, 0x01], reason: 'the run is 200 = 0xC8 0x01');
      final tooLong = Uint8List.fromList(good)..[at + 1] = 0xC9;
      expect(() => RasterWorld.fromBytes(_rehash(tooLong)).kindAt(0, 0), throwsA(isA<MapFormatError>()));
      final tooShort = Uint8List.fromList(good)..[at + 1] = 0xC7;
      expect(() => RasterWorld.fromBytes(_rehash(tooShort)).kindAt(0, 0), throwsA(isA<MapFormatError>()));
    });

    test('a region id that the table does not have (found when the chunk is read)', () {
      // The ids are 2 and 3; the table is made to hold one region only (the writer would refuse to write this).
      final bad = _withTable(_layer(), '{"regions":[{"id":"A","name":"A"}]}');
      final layer = RegionLayer.fromBytes(bad);
      expect(() => layer.rasterAt(0, 0), throwsA(isA<MapFormatError>().having((e) => e.message, 'message', contains('region 3'))));
    });
  });

  group('the writer refuses what the reader would refuse', () {
    test('a raster id the table does not have', () {
      expect(() => MapCodec.encodeRegions(id: 'l', terrainId: 't', terrainHash: 0, frame: _frame, rasterIds: _ids(), regions: const [Region(id: 'A', name: 'A')]),
          throwsArgumentError);
    });

    test('the wrong number of cells', () {
      expect(() => MapCodec.encodeTerrain(id: 't', frame: _frame, kinds: Uint8List(5), mountains: Uint8List(200)), throwsArgumentError);
    });
  });

  group('the reader', () {
    test('reads a file that is a view into a bigger buffer', () {
      final file = _terrain();
      final padded = Uint8List(file.length + 40)..setRange(17, 17 + file.length, file);
      final view = Uint8List.sublistView(padded, 17, 17 + file.length);
      final w = RasterWorld.fromBytes(view);
      expect(w.id, 't');
      expect(w.kindAt(19, 9), WorldKind.land);
    });

    test('refuses a varint that is too long', () {
      final good = _terrain();
      final h = MapCodec.readHeader(good);
      final at = h.bodyOffset + 4 + 1; // the length of the first run
      final bad = Uint8List.fromList(good)..setRange(at, at + 2, [0xff, 0xff]);
      expect(() => RasterWorld.fromBytes(_rehash(bad)).kindAt(0, 0), throwsA(isA<MapFormatError>()));
    });
  });
}
