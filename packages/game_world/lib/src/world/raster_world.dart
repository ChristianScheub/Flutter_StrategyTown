import 'dart:typed_data';

import 'chunked_plane.dart';
import 'map_codec.dart';
import 'relief_layer.dart';
import 'world_frame.dart';
import 'world_gen.dart';
import 'world_source.dart';

/// A terrain map read from a map file (see [MapCodec]): the `WorldKind` of every tile of its frame and the real
/// mountains, kept as the compressed chunks of the file; a chunk is decoded when a tile in it is first asked for and kept
/// in a bounded cache (see [ChunkedPlane]), so a huge map costs memory only where it is looked at. Outside the frame
/// everything is sea.
final class RasterWorld extends WorldSource implements ReliefLayer {
  RasterWorld._(this.header, this._kinds, this._mountains);

  /// The world of the bytes of a terrain map file. Throws a [MapFormatError] for a file that is damaged or is not a
  /// terrain map.
  factory RasterWorld.fromBytes(Uint8List bytes, {int cacheLimit = ChunkedPlane.defaultCacheLimit}) {
    final h = MapCodec.readHeader(bytes);
    if (h.kind != MapCodec.kindTerrain) throw MapFormatError('not a terrain map file');
    final read = ChunkedPlane.read(bytes, h, planesPerChunk: 2, wide: false, cacheLimit: cacheLimit);
    if (read.end != bytes.length) throw MapFormatError('the file has ${bytes.length - read.end} bytes after its last chunk');
    return RasterWorld._(h, read.planes[0], read.planes[1]);
  }

  /// What the header of the file says (id, frame, hashes, the pipeline's notes).
  final MapHeader header;
  final ChunkedPlane _kinds, _mountains;

  /// The id of the map.
  String get id => header.id;

  /// The hash of the file's content (a region layer for this map records it).
  int get contentHash => header.contentHash;

  /// How many chunks are decoded and kept now (kinds and mountains together).
  int get cachedChunks => _kinds.cachedChunks + _mountains.cachedChunks;

  @override
  WorldFrame get frame => header.frame;

  @override
  ReliefLayer get relief => this;

  @override
  int kindAt(int x, int y) => header.frame.contains(x, y) ? _kinds.valueAt(x, y) : WorldKind.sea;

  @override
  bool isMountain(int x, int y) => header.frame.contains(x, y) && _mountains.valueAt(x, y) != 0;
}
