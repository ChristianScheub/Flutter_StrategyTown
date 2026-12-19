import '../terrain/chunk_key.dart';

/// Which chunks of props are wanted and which can be freed, as the view moves.
/// Pure bookkeeping (no GPU), so the rules are tested without the engine.
///
/// The book only knows the keys: the layer tells it which chunks it has built
/// ([markBuilt]) and which it has freed ([markFreed]).
class PropChunkBook {
  /// Most chunks kept at once; the farthest are freed first.
  final int maxChunks;

  final Set<ChunkKey> _built = {};

  PropChunkBook({this.maxChunks = 80});

  Set<ChunkKey> get built => Set.unmodifiable(_built);

  bool isBuilt(ChunkKey key) => _built.contains(key);

  void markBuilt(ChunkKey key) => _built.add(key);

  void markFreed(ChunkKey key) => _built.remove(key);

  /// Chunks within [radius] chunks (square) of [centre] that are not built yet,
  /// nearest first, at most [perFrame] of them.
  List<ChunkKey> wanted(ChunkKey centre, int radius, {required int perFrame}) {
    final missing = <ChunkKey>[];
    for (var dz = -radius; dz <= radius; dz++) {
      for (var dx = -radius; dx <= radius; dx++) {
        final key = ChunkKey(centre.cx + dx, centre.cz + dz);
        if (!_built.contains(key)) missing.add(key);
      }
    }
    missing.sort((a, b) => _distance(a, centre).compareTo(_distance(b, centre)));
    return missing.length <= perFrame ? missing : missing.sublist(0, perFrame);
  }

  /// The largest radius (in chunks) whose square of chunks fits in [maxChunks].
  int get maxRadius {
    var r = 0;
    while ((2 * (r + 1) + 1) * (2 * (r + 1) + 1) <= maxChunks) {
      r++;
    }
    return r;
  }

  /// Built chunks to free now: those beyond [radius] + 1 chunks of [centre], and,
  /// when more than [maxChunks] are built, the farthest of the chunks outside
  /// [radius] (chunks inside [radius] are never evicted, so the view does not
  /// churn at the edge of the cache).
  List<ChunkKey> release(ChunkKey centre, int radius) {
    final far = _built.where((k) => _chebyshev(k, centre) > radius + 1).toList();
    final outside = _built.where((k) => !far.contains(k) && _chebyshev(k, centre) > radius).toList()
      ..sort((a, b) => _distance(a, centre).compareTo(_distance(b, centre)));
    final over = _built.length - far.length - maxChunks;
    if (over > 0) {
      final n = over < outside.length ? over : outside.length;
      far.addAll(outside.sublist(outside.length - n));
    }
    return far;
  }

  static int _chebyshev(ChunkKey a, ChunkKey b) {
    final dx = (a.cx - b.cx).abs();
    final dz = (a.cz - b.cz).abs();
    return dx > dz ? dx : dz;
  }

  static int _distance(ChunkKey a, ChunkKey b) {
    final dx = a.cx - b.cx;
    final dz = a.cz - b.cz;
    return dx * dx + dz * dz;
  }
}
