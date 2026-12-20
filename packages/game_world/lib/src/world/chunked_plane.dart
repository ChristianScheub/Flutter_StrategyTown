import 'dart:collection';
import 'dart:typed_data';

import 'byte_io.dart';
import 'map_codec.dart';
import 'world_frame.dart';

/// One plane of a map file (the kinds of a terrain map, its mountains, the region ids of a layer) read chunk by chunk:
/// a chunk of 256 x 256 tiles is decoded when a tile in it is first asked for, and kept in a bounded cache (the least
/// recently used chunk goes first and is read again when it is needed), so a huge map costs memory only where it is
/// looked at. Internal to the package: `RasterWorld` and `RegionLayer` use it.
final class ChunkedPlane {
  ChunkedPlane._(this._bytes, this._frame, this._chunks, this._slot, this._planesPerChunk, this._wide, this._verify, this.cacheLimit);

  /// Finds the planes of the chunks that follow the header of [bytes] ([planesPerChunk] per chunk; the plane
  /// number [slot] of each chunk is this one). [end] is where the chunks end. [verify] checks a chunk when it is decoded.
  static ({List<ChunkedPlane> planes, int end}) read(
    Uint8List bytes,
    MapHeader header, {
    required int planesPerChunk,
    required bool wide,
    void Function(List<int> chunk)? verify,
    int cacheLimit = defaultCacheLimit,
  }) {
    final r = ByteReader(bytes, header.bodyOffset);
    final count = MapCodec.chunksAcross(header.frame.width) * MapCodec.chunksAcross(header.frame.height) * planesPerChunk;
    final chunks = <(int, int)>[];
    for (var i = 0; i < count; i++) {
      final len = r.u32();
      chunks.add((r.at, len));
      r.skip(len);
    }
    return (
      planes: [for (var s = 0; s < planesPerChunk; s++) ChunkedPlane._(bytes, header.frame, chunks, s, planesPerChunk, wide, verify, cacheLimit)],
      end: r.at,
    );
  }

  /// How many decoded chunks a plane keeps (proposal of the concept, 6.14 item 1).
  static const int defaultCacheLimit = 64;

  final Uint8List _bytes;
  final WorldFrame _frame;
  final List<(int, int)> _chunks;
  final int _slot, _planesPerChunk;
  final bool _wide;
  final void Function(List<int> chunk)? _verify;
  final int cacheLimit;

  // Insertion order is the order of use: a chunk that is used again is moved to the end.
  final LinkedHashMap<int, List<int>> _cache = LinkedHashMap();

  /// How many chunks are decoded and kept now (never more than [cacheLimit]).
  int get cachedChunks => _cache.length;

  /// How many chunks have been decoded since this plane was made (an evicted chunk that is read again counts again).
  int decodes = 0;

  /// The value of the tile ([x], [y]), which must lie inside the frame.
  int valueAt(int x, int y) {
    final col = x - _frame.originX, row = y - _frame.originY;
    final cx = col ~/ MapCodec.chunkSize, cy = row ~/ MapCodec.chunkSize;
    final n = cy * MapCodec.chunksAcross(_frame.width) + cx;
    final (cols, _) = MapCodec.chunkShape(_frame, cx, cy);
    final chunk = _chunk(n, cx, cy);
    return chunk[(row - cy * MapCodec.chunkSize) * cols + (col - cx * MapCodec.chunkSize)];
  }

  List<int> _chunk(int n, int cx, int cy) {
    final known = _cache.remove(n);
    if (known != null) {
      _cache[n] = known;
      return known;
    }
    final (cols, rows) = MapCodec.chunkShape(_frame, cx, cy);
    final (offset, length) = _chunks[n * _planesPerChunk + _slot];
    final chunk = _decode(offset, length, cols * rows);
    _verify?.call(chunk);
    decodes++;
    _cache[n] = chunk;
    if (_cache.length > cacheLimit) _cache.remove(_cache.keys.first);
    return chunk;
  }

  List<int> _decode(int offset, int length, int cells) {
    final out = _wide ? Uint16List(cells) : Uint8List(cells);
    final r = ByteReader(_bytes, offset);
    final end = offset + length;
    if (end > _bytes.length) throw MapFormatError('a chunk reaches beyond the end of the file');
    var at = 0;
    while (r.at < end) {
      final value = _wide ? r.varint() : r.u8();
      final run = r.varint();
      if (_wide && value > 0xffff) throw MapFormatError('a region id of $value does not fit 16 bits');
      if (run <= 0 || at + run > cells) throw MapFormatError('a run of $run tiles does not fit its chunk');
      out.fillRange(at, at + run, value);
      at += run;
    }
    if (at != cells) throw MapFormatError('a chunk holds $at tiles, not $cells');
    return out;
  }
}
