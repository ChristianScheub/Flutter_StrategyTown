/// The extent of a fixed world: a rectangle of tiles with a size per tile.
///
/// A generated world has no frame (it reaches as far as the engine ceiling allows); a fixed
/// map (Europe, the 64 x 64 test world, later every map asset) has one. The frame is part
/// of what a map IS, so everything that needs the size of the world (the valid positions of
/// a map, the world picture, the zoom floor) asks it from here.
final class WorldFrame {
  const WorldFrame({required this.originX, required this.originY, required this.width, required this.height, this.kmPerTile = 1});

  /// The tile at column 0, row 0.
  final int originX, originY;

  /// How many tiles wide and high.
  final int width, height;

  /// How many kilometres one tile stands for (informative; the rules do not use it).
  final double kmPerTile;

  int get minX => originX;
  int get minY => originY;
  int get maxX => originX + width - 1;
  int get maxY => originY + height - 1;

  /// Whether the tile ([x], [y]) lies inside the frame.
  bool contains(int x, int y) => x >= minX && x <= maxX && y >= minY && y <= maxY;

  @override
  bool operator ==(Object other) =>
      other is WorldFrame &&
      other.originX == originX &&
      other.originY == originY &&
      other.width == width &&
      other.height == height &&
      other.kmPerTile == kmPerTile;

  @override
  int get hashCode => Object.hash(originX, originY, width, height, kmPerTile);

  @override
  String toString() => 'WorldFrame($width x $height at $originX,$originY, $kmPerTile km)';
}
