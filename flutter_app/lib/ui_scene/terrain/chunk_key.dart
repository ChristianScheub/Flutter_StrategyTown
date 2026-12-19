/// Identifies a square block of tiles (16 by 16) of the unbounded map.
///
/// Chunks are the unit of streaming: terrain and props are built per chunk, kept in
/// a bounded cache and released when the camera moves away.
class ChunkKey {
  /// Side of a chunk, in tiles.
  static const int size = 16;

  /// Chunk column (tile x divided by [size], rounded down).
  final int cx;

  /// Chunk row (tile y divided by [size], rounded down).
  final int cz;

  const ChunkKey(this.cx, this.cz);

  /// The chunk that holds the tile (tileX, tileY). Works for negative tiles too.
  /// Uses division, not bit shifts: shifts of negative numbers differ on the web.
  static ChunkKey of(int tileX, int tileY) =>
      ChunkKey((tileX / size).floor(), (tileY / size).floor());

  @override
  bool operator ==(Object other) => other is ChunkKey && other.cx == cx && other.cz == cz;

  @override
  int get hashCode => Object.hash(cx, cz);

  @override
  String toString() => 'ChunkKey($cx, $cz)';
}
