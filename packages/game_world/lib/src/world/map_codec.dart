import 'dart:convert';
import 'dart:typed_data';

import 'byte_io.dart';
import 'region.dart';
import 'region_table.dart';
import 'world_frame.dart';

/// A map file that cannot be read: wrong magic, an unknown schema, a damaged or cut-off body, a hash that does not
/// match, text that is not what it should be. Never swallowed: a damaged asset is a build error.
class MapFormatError extends Error {
  MapFormatError(this.message);

  final String message;

  @override
  String toString() => 'MapFormatError: $message';
}

/// What the header of a map file says (see [MapCodec]).
final class MapHeader {
  const MapHeader({
    required this.kind,
    required this.frame,
    required this.contentHash,
    required this.id,
    required this.terrainId,
    required this.terrainHash,
    required this.meta,
    required this.bodyOffset,
  });

  /// [MapCodec.kindTerrain] or [MapCodec.kindRegions].
  final int kind;
  final WorldFrame frame;

  /// The hash of everything after the fixed part of the header (checked when the file is read).
  final int contentHash;

  /// The id of the terrain map, or of the region layer.
  final String id;

  /// A region layer: the terrain map it is made for and that file's [contentHash]. Empty / 0 for a terrain map.
  final String terrainId;
  final int terrainHash;

  /// What the pipeline recorded: the config hash, the input hashes, the tool versions (free-form).
  final Map<String, Object?> meta;

  /// Where the chunks start in the file.
  final int bodyOffset;
}

/// The binary format of the map files, schema 1: self-describing (the header says what the file is and what it was made
/// from), chunked (256 x 256 tiles, so a huge map is read in pieces) and run-length encoded (sea and open land cost a few
/// bytes per chunk). The pipeline that writes the files (Phase M) follows this description.
///
/// **Numbers**: little-endian; `uN` unsigned N bits, `i32` signed, `f32` IEEE single. A *varint* is an unsigned LEB128
/// number (7 bits per byte, least significant first, the high bit of a byte says "more follows"), at most 5 bytes. A
/// *text16* / *text32* is a `u16` / `u32` byte length and that many bytes of UTF-8.
///
/// ```
/// fixed part, 32 bytes   0   "GWMP"   4  schema u8 (= 1)   5  kind u8 (1 terrain, 2 regions)   6  2 bytes, 0
///                        8   originX i32   12  originY i32   16  width u32   20  height u32   24  kmPerTile f32
///                        28  contentHash u32 = FNV-1a (offset basis 0x811c9dc5, prime 0x01000193, 32 bit) over every
///                            byte of the file from offset 32 to its end
/// id                     text16: the id of the map, or of the layer
/// terrain id             text16: a layer: the map it is made for (its id); else empty
/// terrain hash           u32: a layer: that map file's contentHash; else 0
/// meta                   text32: a JSON object (config hash, input hashes, tool versions ...; free-form, may be {})
/// chunks                 row by row (chunk (cx, cy) with cy outer, cx inner; chunks at the right and bottom edge are
///                        smaller: cols = min(256, width - 256 cx), rows = min(256, height - 256 cy));
///                        terrain: per chunk two planes, kinds then mountains; regions: per chunk one plane;
///                        a plane is u32 (the byte length of its runs) and the runs
/// runs                   the cells of the chunk row by row (inside the chunk, runs may wrap to the next row) as
///                        (value, length) pairs: the value is a u8 (terrain planes) or a varint (the region plane),
///                        the length a varint >= 1; the lengths add up to cols * rows
/// regions only           text32 after the last chunk: the region table, see `readRegionTable`; the file ends there
/// ```
///
/// **Planes**: *kinds* hold the `WorldKind` of a tile (0 land, 1 sea, 2 river, 3 ford, 4 lake); *mountains* 1 where
/// the tile is part of a real mountain range, else 0; the *region* plane the raster id (0 no region / sea, 1 free land,
/// 2 + the index in the region table). Outside its frame a map is sea and has no region.
abstract final class MapCodec {
  static const int schema = 1;
  static const int kindTerrain = 1, kindRegions = 2;

  /// The side of a chunk, in tiles.
  static const int chunkSize = 256;

  static const List<int> _magic = [0x47, 0x57, 0x4D, 0x50]; // GWMP
  static const int _fixedLength = 32, _hashAt = 28;

  // ---- encode -------------------------------------------------------------------------------------

  /// A terrain map file: [kinds] holds the `WorldKind` of every tile of the [frame] (row by row) and [mountains]
  /// whether the tile is part of a real mountain range (a byte per tile, 0 or 1).
  static Uint8List encodeTerrain({
    required String id,
    required WorldFrame frame,
    required Uint8List kinds,
    required Uint8List mountains,
    Map<String, Object?> meta = const {},
  }) {
    _checkCells(frame, kinds.length, 'kinds');
    _checkCells(frame, mountains.length, 'mountains');
    final body = ByteWriter();
    _forChunks(frame, (cx, cy, cols, rows) {
      body.bytes(_encodePlane(kinds, frame.width, cx, cy, cols, rows, wide: false));
      body.bytes(_encodePlane(mountains, frame.width, cx, cy, cols, rows, wide: false));
    });
    return _file(kindTerrain, frame, id, '', 0, meta, body);
  }

  /// A region layer file: [rasterIds] holds the raster id of every tile (see `RegionLayer.none`, `freeLand`,
  /// `firstRegion`), [regions] the region table.
  static Uint8List encodeRegions({
    required String id,
    required String terrainId,
    required int terrainHash,
    required WorldFrame frame,
    required Uint16List rasterIds,
    required List<Region> regions,
    Map<String, String> nameOverrides = const {},
    List<String> namePool = const [],
    Map<String, Object?> meta = const {},
  }) {
    _checkCells(frame, rasterIds.length, 'rasterIds');
    final highest = rasterIds.fold<int>(0, (m, v) => v > m ? v : m);
    if (highest >= 2 + regions.length && highest > 1) {
      throw ArgumentError('rasterIds holds the id $highest, but there are only ${regions.length} regions (ids 0 and 1 are none and free land)');
    }
    final body = ByteWriter();
    _forChunks(frame, (cx, cy, cols, rows) {
      body.bytes(_encodePlane(rasterIds, frame.width, cx, cy, cols, rows, wide: true));
    });
    body.text32(jsonEncode({
      'regions': [for (final r in regions) regionToJson(r)],
      if (nameOverrides.isNotEmpty) 'nameOverrides': nameOverrides,
      if (namePool.isNotEmpty) 'namePool': namePool,
    }));
    return _file(kindRegions, frame, id, terrainId, terrainHash, meta, body);
  }

  static void _checkCells(WorldFrame frame, int length, String what) {
    if (length != frame.width * frame.height) {
      throw ArgumentError('$what has $length cells, the frame ${frame.width} x ${frame.height} needs ${frame.width * frame.height}');
    }
  }

  static Uint8List _file(int kind, WorldFrame frame, String id, String terrainId, int terrainHash, Map<String, Object?> meta, ByteWriter body) {
    final head = ByteWriter()
      ..text16(id)
      ..text16(terrainId)
      ..u32(terrainHash)
      ..text32(jsonEncode(meta));
    final rest = Uint8List.fromList([...head.takeBytes(), ...body.takeBytes()]);
    final out = Uint8List(_fixedLength + rest.length);
    out.setRange(0, 4, _magic);
    final d = ByteData.sublistView(out);
    out[4] = schema;
    out[5] = kind;
    d.setInt32(8, frame.originX, Endian.little);
    d.setInt32(12, frame.originY, Endian.little);
    d.setUint32(16, frame.width, Endian.little);
    d.setUint32(20, frame.height, Endian.little);
    d.setFloat32(24, frame.kmPerTile, Endian.little);
    out.setRange(_fixedLength, out.length, rest);
    d.setUint32(_hashAt, fnv1a(out, _fixedLength), Endian.little);
    return out;
  }

  static void _forChunks(WorldFrame f, void Function(int cx, int cy, int cols, int rows) each) {
    final cxs = chunksAcross(f.width), cys = chunksAcross(f.height);
    for (var cy = 0; cy < cys; cy++) {
      for (var cx = 0; cx < cxs; cx++) {
        final (cols, rows) = chunkShape(f, cx, cy);
        each(cx, cy, cols, rows);
      }
    }
  }

  static Uint8List _encodePlane(List<int> plane, int width, int cx, int cy, int cols, int rows, {required bool wide}) {
    final runs = ByteWriter();
    var value = -1, run = 0;
    void flush() {
      if (run == 0) return;
      wide ? runs.varint(value) : runs.u8(value);
      runs.varint(run);
    }

    for (var r = 0; r < rows; r++) {
      final rowStart = (cy * chunkSize + r) * width + cx * chunkSize;
      for (var c = 0; c < cols; c++) {
        final v = plane[rowStart + c];
        if (run > 0 && v == value) {
          run++;
        } else {
          flush();
          value = v;
          run = 1;
        }
      }
    }
    flush();
    final bytes = runs.takeBytes();
    return Uint8List.fromList([...(ByteWriter()..u32(bytes.length)).takeBytes(), ...bytes]);
  }

  // ---- decode -------------------------------------------------------------------------------------

  /// The header of [bytes], after checking the magic, the schema, the length and the hash. Throws a [MapFormatError].
  static MapHeader readHeader(Uint8List bytes) {
    if (bytes.length < _fixedLength) throw MapFormatError('the file is shorter than its header (${bytes.length} bytes)');
    for (var i = 0; i < 4; i++) {
      if (bytes[i] != _magic[i]) throw MapFormatError('not a map file (wrong magic)');
    }
    if (bytes[4] != schema) throw MapFormatError('schema ${bytes[4]} is not known (this code reads schema $schema)');
    final d = ByteData.sublistView(bytes);
    final stored = d.getUint32(_hashAt, Endian.little);
    if (fnv1a(bytes, _fixedLength) != stored) throw MapFormatError('the content hash does not match (the file is damaged or was changed)');
    final r = ByteReader(bytes, _fixedLength);
    final id = r.text16();
    final terrainId = r.text16();
    final terrainHash = r.u32();
    final Object? meta;
    try {
      meta = jsonDecode(r.text32());
    } on FormatException catch (e) {
      throw MapFormatError('the meta data is not valid JSON (${e.message})');
    }
    return MapHeader(
      kind: bytes[5],
      frame: WorldFrame(
        originX: d.getInt32(8, Endian.little),
        originY: d.getInt32(12, Endian.little),
        width: d.getUint32(16, Endian.little),
        height: d.getUint32(20, Endian.little),
        kmPerTile: d.getFloat32(24, Endian.little),
      ),
      contentHash: stored,
      id: id,
      terrainId: terrainId,
      terrainHash: terrainHash,
      meta: meta is Map<String, Object?> ? meta : const {},
      bodyOffset: r.at,
    );
  }

  /// How many chunks cover [tiles] tiles.
  static int chunksAcross(int tiles) => (tiles + chunkSize - 1) ~/ chunkSize;

  /// The number of columns and rows of chunk ([cx], [cy]) in a [frame].
  static (int cols, int rows) chunkShape(WorldFrame frame, int cx, int cy) {
    int span(int tiles, int chunk) => tiles - chunk * chunkSize < chunkSize ? tiles - chunk * chunkSize : chunkSize;
    return (span(frame.width, cx), span(frame.height, cy));
  }

  /// 32-bit FNV-1a over [bytes] from [from] on, starting at [basis] (another basis gives an independent second hash). The multiplication by the prime 0x01000193 (2^24 + 0x193) is split, so that
  /// no intermediate number reaches 2^53 and the result is the same on the web as on the device.
  static int fnv1a(Uint8List bytes, [int from = 0, int basis = 0x811c9dc5]) {
    var h = basis;
    for (var i = from; i < bytes.length; i++) {
      final x = (h ^ bytes[i]) & 0xffffffff;
      h = (x * 0x193 + (x & 0xff) * 0x1000000) & 0xffffffff;
    }
    return h;
  }
}
