import 'dart:typed_data';

import 'map_codec.dart';
import 'relief_layer.dart';
import 'world_frame.dart';
import 'world_gen.dart';
import 'world_source.dart';

/// A terrain map read from a map file (see [MapCodec]): the `WorldKind` of every tile of its frame and the real
/// mountains, kept as the compressed chunks of the file; a chunk is decoded when a tile in it is first asked
/// for, so a huge map costs memory only where it is looked at. Outside the frame everything is sea.
final class RasterWorld extends WorldSource implements ReliefLayer {
  RasterWorld._(this._bytes, this.header, this._planes)
      : _across = MapCodec.chunksAcross(header.frame.width),
        _kinds = List.filled(_planes.length ~/ 2, null),
        _mountains = List.filled(_planes.length ~/ 2, null);

  /// The world of the bytes of a terrain map file. Throws a [MapFormatError] for a file that is damaged or is not
  /// a terrain map.
  factory RasterWorld.fromBytes(Uint8List bytes) {
    final h = MapCodec.readHeader(bytes);
    if (h.kind != MapCodec.kindTerrain) throw MapFormatError('not a terrain map file');
    final index = MapCodec.indexChunks(bytes, h, 2);
    if (index.end != bytes.length) throw MapFormatError('the file has ${bytes.length - index.end} bytes after its last chunk');
    return RasterWorld._(bytes, h, index.planes);
  }

  final Uint8List _bytes;

  /// What the header of the file says (id, frame, hashes, the pipeline's notes).
  final MapHeader header;
  final List<(int, int)> _planes;
  final int _across;
  final List<List<int>?> _kinds;
  final List<List<int>?> _mountains;

  /// The id of the map.
  String get id => header.id;

  /// The hash of the file's content (a region layer for this map records it).
  int get contentHash => header.contentHash;

  @override
  WorldFrame get frame => header.frame;

  @override
  ReliefLayer get relief => this;

  @override
  int kindAt(int x, int y) {
    final f = header.frame;
    if (!f.contains(x, y)) return WorldKind.sea;
    final col = x - f.originX, row = y - f.originY;
    final cx = col ~/ MapCodec.chunkSize, cy = row ~/ MapCodec.chunkSize;
    final n = cy * _across + cx;
    final (cols, rows) = MapCodec.chunkShape(f, cx, cy);
    final plane = _kinds[n] ??= _decode(2 * n, cols * rows);
    return plane[(row - cy * MapCodec.chunkSize) * cols + (col - cx * MapCodec.chunkSize)];
  }

  @override
  bool isMountain(int x, int y) {
    final f = header.frame;
    if (!f.contains(x, y)) return false;
    final col = x - f.originX, row = y - f.originY;
    final cx = col ~/ MapCodec.chunkSize, cy = row ~/ MapCodec.chunkSize;
    final n = cy * _across + cx;
    final (cols, rows) = MapCodec.chunkShape(f, cx, cy);
    final plane = _mountains[n] ??= _decode(2 * n + 1, cols * rows);
    return plane[(row - cy * MapCodec.chunkSize) * cols + (col - cx * MapCodec.chunkSize)] != 0;
  }

  List<int> _decode(int plane, int cells) => MapCodec.decodePlane(_bytes, _planes[plane].$1, _planes[plane].$2, cells, wide: false);
}
