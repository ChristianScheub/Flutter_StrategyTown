import 'dart:convert';
import 'dart:typed_data';

import 'region.dart';
import 'world_frame.dart';

/// A map file that cannot be read: wrong magic, an unknown schema, a damaged or cut-off body, a hash that does
/// not match. Never swallowed: a damaged asset is a build error.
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

/// The binary format of the map files, schema 1: self-describing (the header says what the file is and what it
/// was made from), chunked (256 x 256 tiles, so a huge map is read in pieces) and run-length encoded (sea and
/// open land cost a few bytes per chunk). All numbers are little-endian.
///
/// ```
/// fixed part (32 bytes)   "GWMP", schema u8, kind u8, 2 reserved, originX i32, originY i32, width u32,
///                         height u32, kmPerTile f32, contentHash u32 (FNV-1a of every byte after this part)
/// id                      u16 length + UTF-8
/// terrain id              u16 length + UTF-8 (a region layer: the terrain it is made for; else empty)
/// terrain hash            u32 (a region layer: that terrain file's contentHash; else 0)
/// meta                    u32 length + UTF-8 JSON object
/// chunks, row by row      terrain: per chunk the planes kind (WorldKind) and relief (bit 0: a mountain);
///                         regions: per chunk one plane of region ids (u16 values, see RegionLayer);
///                         a plane is u32 byte length + runs; a run is the value (a byte; a varint in the
///                         regions plane) and its length (a varint)
/// regions only            u32 length + UTF-8 JSON: the region table, name overrides and name pool
/// ```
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
    final body = _Writer();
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
    final body = _Writer();
    _forChunks(frame, (cx, cy, cols, rows) {
      body.bytes(_encodePlane(rasterIds, frame.width, cx, cy, cols, rows, wide: true));
    });
    body.text32(jsonEncode({
      'regions': [for (final r in regions) _regionToJson(r)],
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

  static Uint8List _file(int kind, WorldFrame frame, String id, String terrainId, int terrainHash, Map<String, Object?> meta, _Writer body) {
    final head = _Writer()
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
    d.setUint32(_hashAt, _fnv(out, _fixedLength), Endian.little);
    return out;
  }

  static void _forChunks(WorldFrame f, void Function(int cx, int cy, int cols, int rows) each) {
    final cxs = chunksAcross(f.width), cys = chunksAcross(f.height);
    for (var cy = 0; cy < cys; cy++) {
      for (var cx = 0; cx < cxs; cx++) {
        each(cx, cy, _span(f.width, cx), _span(f.height, cy));
      }
    }
  }

  /// How many chunks cover [tiles] tiles.
  static int chunksAcross(int tiles) => (tiles + chunkSize - 1) ~/ chunkSize;

  static int _span(int tiles, int chunk) => tiles - chunk * chunkSize < chunkSize ? tiles - chunk * chunkSize : chunkSize;

  static Uint8List _encodePlane(List<int> plane, int width, int cx, int cy, int cols, int rows, {required bool wide}) {
    final runs = _Writer();
    int? value;
    var run = 0;
    void flush() {
      if (value == null) return;
      wide ? runs.varint(value) : runs.u8(value);
      runs.varint(run);
    }

    for (var r = 0; r < rows; r++) {
      final rowStart = (cy * chunkSize + r) * width + cx * chunkSize;
      for (var c = 0; c < cols; c++) {
        final v = plane[rowStart + c];
        if (v == value) {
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
    final out = _Writer()..u32(bytes.length);
    return Uint8List.fromList([...out.takeBytes(), ...bytes]);
  }

  static Map<String, Object?> _regionToJson(Region r) => {
        'id': r.id,
        'name': r.name,
        if (r.anchorX != null) 'anchor': [r.anchorX, r.anchorY],
        if (r.color != null) 'color': r.color,
        if (r.strength != 0) 'strength': r.strength,
        if (r.sites.isNotEmpty) 'sites': [for (final s in r.sites) [s.name, s.x, s.y]],
      };

  // ---- decode -------------------------------------------------------------------------------------

  /// The header of [bytes], after checking the magic, the schema, the length and the hash.
  static MapHeader readHeader(Uint8List bytes) {
    if (bytes.length < _fixedLength) throw MapFormatError('the file is shorter than its header (${bytes.length} bytes)');
    for (var i = 0; i < 4; i++) {
      if (bytes[i] != _magic[i]) throw MapFormatError('not a map file (wrong magic)');
    }
    if (bytes[4] != schema) throw MapFormatError('schema ${bytes[4]} is not known (this code reads schema $schema)');
    final d = ByteData.sublistView(bytes);
    final stored = d.getUint32(_hashAt, Endian.little);
    if (_fnv(bytes, _fixedLength) != stored) throw MapFormatError('the content hash does not match (the file is damaged or was changed)');
    final r = _Reader(bytes, _fixedLength);
    final id = r.text16();
    final terrainId = r.text16();
    final terrainHash = r.u32();
    final meta = jsonDecode(r.text32());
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

  /// Where each chunk's planes lie in [bytes] ([planes] per chunk): a list of (offset, length) of the run bytes,
  /// chunk by chunk, plane by plane. Also returns the offset after the last chunk.
  static ({List<(int, int)> planes, int end}) indexChunks(Uint8List bytes, MapHeader h, int planesPerChunk) {
    final r = _Reader(bytes, h.bodyOffset);
    final planes = <(int, int)>[];
    final count = chunksAcross(h.frame.width) * chunksAcross(h.frame.height) * planesPerChunk;
    for (var i = 0; i < count; i++) {
      final len = r.u32();
      planes.add((r.at, len));
      r.skip(len);
    }
    return (planes: planes, end: r.at);
  }

  /// Decodes one plane of [cells] values from the runs in [bytes] at [offset], [length] bytes long.
  static List<int> decodePlane(Uint8List bytes, int offset, int length, int cells, {required bool wide}) {
    final out = wide ? Uint16List(cells) : Uint8List(cells);
    final r = _Reader(bytes, offset);
    final end = offset + length;
    var at = 0;
    while (r.at < end) {
      final value = wide ? r.varint() : r.u8();
      final run = r.varint();
      if (run <= 0 || at + run > cells) throw MapFormatError('a run of $run tiles does not fit its chunk');
      out.fillRange(at, at + run, value);
      at += run;
    }
    if (at != cells) throw MapFormatError('a chunk holds $at tiles, not $cells');
    return out;
  }

  /// The region table that follows the chunks of a region layer file.
  static ({List<Region> regions, Map<String, String> nameOverrides, List<String> namePool}) readRegionTable(Uint8List bytes, int at) {
    final r = _Reader(bytes, at);
    final json = jsonDecode(r.text32()) as Map<String, dynamic>;
    return (
      regions: [for (final e in (json['regions'] as List? ?? const [])) _regionFromJson(e as Map<String, dynamic>)],
      nameOverrides: {for (final e in (json['nameOverrides'] as Map<String, dynamic>? ?? const {}).entries) e.key: e.value as String},
      namePool: [for (final e in (json['namePool'] as List? ?? const [])) e as String],
    );
  }

  static Region _regionFromJson(Map<String, dynamic> j) {
    final anchor = j['anchor'] as List?;
    return Region(
      id: j['id'] as String,
      name: j['name'] as String,
      anchorX: anchor == null ? null : anchor[0] as int,
      anchorY: anchor == null ? null : anchor[1] as int,
      color: j['color'] as int?,
      strength: (j['strength'] as int?) ?? 0,
      sites: [for (final s in (j['sites'] as List? ?? const [])) RegionSite((s as List)[0] as String, s[1] as int, s[2] as int)],
    );
  }

  /// The number of tiles of chunk ([cx], [cy]) in a [frame]: `cols` x `rows`.
  static (int cols, int rows) chunkShape(WorldFrame frame, int cx, int cy) => (_span(frame.width, cx), _span(frame.height, cy));

  /// 32-bit FNV-1a over [bytes] from [from] on.
  static int _fnv(Uint8List bytes, int from) {
    var h = 0x811c9dc5;
    for (var i = from; i < bytes.length; i++) {
      h = ((h ^ bytes[i]) * 0x01000193) & 0xffffffff;
    }
    return h;
  }
}

class _Writer {
  final BytesBuilder _b = BytesBuilder();

  void u8(int v) => _b.addByte(v);

  void u32(int v) => _b.add((ByteData(4)..setUint32(0, v, Endian.little)).buffer.asUint8List());

  void varint(int v) {
    while (v >= 0x80) {
      _b.addByte((v & 0x7f) | 0x80);
      v >>= 7;
    }
    _b.addByte(v);
  }

  void bytes(Uint8List v) => _b.add(v);

  void text16(String s) {
    final u = utf8.encode(s);
    _b.add((ByteData(2)..setUint16(0, u.length, Endian.little)).buffer.asUint8List());
    _b.add(u);
  }

  void text32(String s) {
    final u = utf8.encode(s);
    u32(u.length);
    _b.add(u);
  }

  Uint8List takeBytes() => _b.takeBytes();
}

class _Reader {
  _Reader(this._b, this.at) : _d = ByteData.sublistView(_b);

  final Uint8List _b;
  final ByteData _d;
  int at;

  void _need(int n) {
    if (at + n > _b.length) throw MapFormatError('the file ends in the middle of a field');
  }

  void skip(int n) {
    _need(n);
    at += n;
  }

  int u8() {
    _need(1);
    return _b[at++];
  }

  int u32() {
    _need(4);
    final v = _d.getUint32(at, Endian.little);
    at += 4;
    return v;
  }

  int varint() {
    var v = 0, shift = 0;
    while (true) {
      final b = u8();
      v |= (b & 0x7f) << shift;
      if (b & 0x80 == 0) return v;
      shift += 7;
      if (shift > 35) throw MapFormatError('a number is too long');
    }
  }

  String text16() {
    _need(2);
    final n = _d.getUint16(at, Endian.little);
    at += 2;
    return _text(n);
  }

  String text32() => _text(u32());

  String _text(int n) {
    _need(n);
    final s = utf8.decode(_b.sublist(at, at + n));
    at += n;
    return s;
  }
}
