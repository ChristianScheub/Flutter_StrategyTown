import 'package:game_core/game_core.dart';

/// The height of the ground, shared by every layer so plants and buildings stand
/// on the terrain that is drawn. World units: one tile is one unit; tile (x, y)
/// has its centre at world x = x, z = y; y is up. Water level is 0.
///
/// This first version is flat (land 0.35, water -0.55). The terrain package
/// replaces the body with the real relief and keeps the signature: it must be a
/// pure function of the map seed and the position (same answer every time, no
/// state), cheap, and smooth between tiles.
class TerrainHeight {
  TerrainHeight._();

  static const double waterLevel = 0.0;

  /// Height of the ground at a point, in world units. [x] and [z] are world
  /// coordinates (a tile centre is a whole number).
  static double at(TileMap map, double x, double z) {
    final t = map.getTileAt(x.round(), z.round());
    return t.type == TileType.water ? -0.55 : 0.35;
  }

  /// Whether the ground at a point is under water.
  static bool isWater(TileMap map, double x, double z) => at(map, x, z) < waterLevel;
}
