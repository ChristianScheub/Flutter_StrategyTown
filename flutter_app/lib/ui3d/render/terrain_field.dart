import 'dart:math' as math;

import 'package:game_core/game_core.dart';

/// Reads one tile of the map. Lets the drawing code work without knowing
/// where the tiles come from (tests use small fake maps).
typedef TileLookup = Tile Function(int x, int y);

/// Decorative randomness that only depends on the place: the same tile looks
/// the same in every frame and every session. Never touches the game's
/// random numbers.
class PlaceNoise {
  PlaceNoise._();

  /// A well mixed 31 bit number for (x, y, salt).
  static int hash(int x, int y, [int salt = 0]) {
    var h = (x * 0x27d4eb2d) ^ (y * 0x165667b1) ^ (salt * 0x61c88647);
    h &= 0x7fffffff;
    h = ((h ^ (h >> 15)) * 0x2c1b3c6d) & 0x7fffffff;
    h = ((h ^ (h >> 12)) * 0x297a2d39) & 0x7fffffff;
    return (h ^ (h >> 15)) & 0x7fffffff;
  }

  /// A number in [0, 1) for (x, y, salt).
  static double unit(int x, int y, [int salt = 0]) => hash(x, y, salt) / 0x80000000;

  /// A random generator of its own for one tile.
  static math.Random randomFor(int x, int y, [int salt = 0]) => math.Random(hash(x, y, salt));
}

/// The shape of the land: how high every tile and every tile corner lies.
///
/// A tile is drawn as four triangles that meet in its centre. The centre
/// lies at the tile's own height, a corner at the mean of the four tiles
/// around it, so a lone mountain becomes a peak and a range becomes a ridge.
/// Water is flat at height 0, and every corner that touches water lies at
/// the water line, which makes a shore.
class TerrainField {
  final TileLookup tileAt;

  TerrainField(this.tileAt);

  /// Highest a surface can get (mountain peaks).
  static const double maxHeight = 1.7;

  /// Height a tile of [type] at (x, y) would have on its own.
  static double rawHeightOf(TileType type, int x, int y) {
    final n = PlaceNoise.unit(x, y, 11);
    switch (type) {
      case TileType.water:
        return 0;
      case TileType.grass:
        return 0.10 + 0.14 * n;
      case TileType.forest:
        return 0.18 + 0.16 * n;
      case TileType.mountain:
        return 1.0 + 0.5 * n;
    }
  }

  double rawHeight(int x, int y) => rawHeightOf(tileAt(x, y).type, x, y);

  /// Height of the centre of tile (x, y): its own height smoothed with its
  /// eight neighbours, so hills are round and ranges become massifs, plus a
  /// little roughness on rock.
  double tileHeight(int x, int y) {
    final type = tileAt(x, y).type;
    if (type == TileType.water) return 0;
    var around = 0.0;
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        if (dx == 0 && dy == 0) continue;
        around += rawHeight(x + dx, y + dy);
      }
    }
    final smooth = 0.55 * rawHeightOf(type, x, y) + 0.45 * around / 8;
    if (type == TileType.mountain) return smooth + 0.18 * PlaceNoise.unit(x, y, 13);
    return smooth;
  }

  /// Height of the corner at the integer world point (cx, cy): the corner
  /// shared by tiles (cx-1, cy-1), (cx, cy-1), (cx-1, cy) and (cx, cy).
  double cornerHeight(int cx, int cy) {
    var sum = 0.0;
    for (var dy = -1; dy <= 0; dy++) {
      for (var dx = -1; dx <= 0; dx++) {
        if (tileAt(cx + dx, cy + dy).type == TileType.water) return 0;
        sum += tileHeight(cx + dx, cy + dy);
      }
    }
    return sum / 4;
  }

  /// The surface of tile (x, y): centre and its four corners
  /// (north = (x, y), east = (x+1, y), south = (x+1, y+1), west = (x, y+1)).
  TileSurface surface(int x, int y) => TileSurface(
        x,
        y,
        tileHeight(x, y),
        cornerHeight(x, y),
        cornerHeight(x + 1, y),
        cornerHeight(x + 1, y + 1),
        cornerHeight(x, y + 1),
      );

  /// Height where things stand on tile (x, y): its centre, never below the
  /// water line.
  double standHeight(int x, int y) => math.max(0, tileHeight(x, y));
}

/// The five heights of one tile.
class TileSurface {
  final int x, y;
  final double center, north, east, south, west;

  const TileSurface(this.x, this.y, this.center, this.north, this.east, this.south, this.west);

  /// Height of the surface at the world point (wx, wy) inside the tile.
  double heightAt(double wx, double wy) {
    final u = wx - x, v = wy - y; // 0..1 inside the tile
    // The two diagonals split the tile into north (v small), east (u big),
    // south (v big) and west (u small) triangles.
    final cu = u - 0.5, cv = v - 0.5;
    if (cv.abs() >= cu.abs()) {
      // north or south triangle
      if (cv < 0) return _bary(u, v, 0, 0, north, 1, 0, east);
      return _bary(u, v, 1, 1, south, 0, 1, west);
    }
    if (cu > 0) return _bary(u, v, 1, 0, east, 1, 1, south);
    return _bary(u, v, 0, 1, west, 0, 0, north);
  }

  double _bary(double px, double py, double ax, double ay, double ha, double bx, double by, double hb) {
    const cx = 0.5, cy = 0.5;
    final det = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy);
    if (det == 0) return center;
    final l1 = ((by - cy) * (px - cx) + (cx - bx) * (py - cy)) / det;
    final l2 = ((cy - ay) * (px - cx) + (ax - cx) * (py - cy)) / det;
    final l3 = 1 - l1 - l2;
    return l1 * ha + l2 * hb + l3 * center;
  }

  double get highest => [center, north, east, south, west].reduce(math.max);
}
