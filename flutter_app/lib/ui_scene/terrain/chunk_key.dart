/// Tiles per chunk side. A chunk covers 16 x 16 tiles.
const int chunkTiles = 16;

/// The place of one terrain chunk: chunk (cx, cz) covers tiles
/// x in [cx * 16, cx * 16 + 16) and y in [cz * 16, cz * 16 + 16).
class ChunkKey {
  /// Tiles per side of a chunk (same as [chunkTiles]).
  static const int tilesPerSide = chunkTiles;

  /// Same as [chunkTiles] (the name the plants package uses).
  static const int size = chunkTiles;

  final int cx;
  final int cz;

  const ChunkKey(this.cx, this.cz);

  /// The chunk that holds tile ([tileX], [tileY]) (floor division by 16).
  static ChunkKey of(int tileX, int tileY) => ChunkKey(_floorDiv(tileX), _floorDiv(tileY));

  static int _floorDiv(int v) => v >= 0 ? v ~/ chunkTiles : -((-v + chunkTiles - 1) ~/ chunkTiles);

  @override
  bool operator ==(Object other) => other is ChunkKey && other.cx == cx && other.cz == cz;

  @override
  int get hashCode => Object.hash(cx, cz);

  @override
  String toString() => 'ChunkKey($cx, $cz)';
}
