/// Address of a terrain chunk: a square block of 16 x 16 tiles.
///
/// Tile (x, y) belongs to chunk (floor(x / 16), floor(y / 16)), so negative
/// tile coordinates map to negative chunk coordinates.
class ChunkKey {
  /// Tiles per side of a chunk.
  static const int tilesPerSide = 16;

  final int cx;
  final int cz;

  const ChunkKey(this.cx, this.cz);

  /// The chunk that holds the tile ([tileX], [tileY]).
  static ChunkKey of(int tileX, int tileY) =>
      ChunkKey(_floorDiv(tileX, tilesPerSide), _floorDiv(tileY, tilesPerSide));

  static int _floorDiv(int a, int b) => (a / b).floor();

  @override
  bool operator ==(Object other) => other is ChunkKey && other.cx == cx && other.cz == cz;

  @override
  int get hashCode => Object.hash(cx, cz);

  @override
  String toString() => 'ChunkKey($cx, $cz)';
}
