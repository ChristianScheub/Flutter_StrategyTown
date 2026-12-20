import 'dart:math' as math;

import 'chunk_key.dart';

/// Which chunks are needed around a point, and what to keep or drop: the pure
/// bookkeeping of the terrain layer (no GPU), generic over what a chunk holds.
class ChunkBook<T> {
  /// Hard cap on how many chunks are kept.
  final int maxChunks;

  /// Extra tiles beyond the view radius a chunk is kept before it is dropped.
  final double keepMargin;

  final Map<ChunkKey, T> _entries = {};

  ChunkBook({this.maxChunks = 80, this.keepMargin = 16});

  int get length => _entries.length;
  Iterable<ChunkKey> get keys => _entries.keys;
  Iterable<T> get values => _entries.values;

  T? operator [](ChunkKey key) => _entries[key];
  bool contains(ChunkKey key) => _entries.containsKey(key);
  void put(ChunkKey key, T value) => _entries[key] = value;

  /// Distance in tiles from the point (x, z) to the nearest point of the chunk.
  static double distanceTo(ChunkKey key, double x, double z) {
    final minX = key.cx * chunkTiles - 0.5;
    final minZ = key.cz * chunkTiles - 0.5;
    final dx = math.max(math.max(minX - x, x - (minX + chunkTiles)), 0.0);
    final dz = math.max(math.max(minZ - z, z - (minZ + chunkTiles)), 0.0);
    return math.sqrt(dx * dx + dz * dz);
  }

  /// The chunks within [radius] tiles of (x, z), nearest first.
  static List<ChunkKey> wanted(double x, double z, double radius) {
    final lo = ChunkKey.of((x - radius).floor(), (z - radius).floor());
    final hi = ChunkKey.of((x + radius).ceil(), (z + radius).ceil());
    final out = <ChunkKey>[];
    for (var cz = lo.cz; cz <= hi.cz; cz++) {
      for (var cx = lo.cx; cx <= hi.cx; cx++) {
        final k = ChunkKey(cx, cz);
        if (distanceTo(k, x, z) <= radius) out.add(k);
      }
    }
    out.sort((a, b) => distanceTo(a, x, z).compareTo(distanceTo(b, x, z)));
    return out;
  }

  /// Removes and returns the chunks that are too far ([keepMargin] beyond
  /// [radius]) and, if more than [maxChunks] remain, the farthest ones that are
  /// not within [radius]. The caller frees what is returned.
  List<MapEntry<ChunkKey, T>> prune(double x, double z, double radius) {
    final removed = <MapEntry<ChunkKey, T>>[];
    for (final e in _entries.entries.toList()) {
      if (distanceTo(e.key, x, z) > radius + keepMargin) {
        removed.add(e);
        _entries.remove(e.key);
      }
    }
    if (_entries.length > maxChunks) {
      final far = _entries.keys.where((k) => distanceTo(k, x, z) > radius).toList()
        ..sort((a, b) => distanceTo(b, x, z).compareTo(distanceTo(a, x, z)));
      for (final k in far) {
        if (_entries.length <= maxChunks) break;
        removed.add(MapEntry(k, _entries.remove(k) as T));
      }
    }
    return removed;
  }

  /// Removes and returns everything.
  List<MapEntry<ChunkKey, T>> clear() {
    final all = _entries.entries.toList();
    _entries.clear();
    return all;
  }
}
