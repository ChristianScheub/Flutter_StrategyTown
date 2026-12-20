import 'dart:typed_data';

/// A tiny made-up world of 64 x 64 tiles, built by a formula (no randomness), that stands in for
/// a map asset in the tests (concept D-39): a continent in a sea, a river with a ford, a lake, a
/// mountain ridge, and TWO region layers over the same land (four regions, and two regions).
///
/// Its cells are the decoded form of what the binary asset will hold (the conventions of today's
/// `EuropeRaster`): the ids of a layer (0 sea, 1 free land, 2 and up the regions) and the relief
/// byte (bit 0 a mountain range, bits 1-2 the water on the land: 0 none, 1 river, 2 lake, 3 ford).
/// The committed files `test/fixtures/fixture64.*` hold the same bytes; `fixture_world_test.dart`
/// keeps the two in step. From PR 2 on the real codec encodes and decodes these cells and the
/// loader reads them (so the binary and the asynchronous path run before Phase M).
abstract final class FixtureWorld {
  static const int width = 64, height = 64;

  /// The tile at column 0, row 0 of the raster (the origin is not at the middle on purpose).
  static const int originX = -20, originY = -30;

  static const int sea = 0, freeLand = 1;

  /// The first region id of both layers (`firstRegion + i` is the i-th region of the layer).
  static const int firstRegion = 2;

  /// The names of the regions of each layer, in order (the table of the layer).
  static const List<String> layerA = ['Northwest', 'Northeast', 'Southwest', 'Southeast'];
  static const List<String> layerB = ['West', 'East'];

  static bool _land(int x, int y) => x >= 6 && x < 58 && y >= 6 && y < 58;
  static bool _strip(int x, int y) => (x >= 30 && x <= 33) || (y >= 30 && y <= 33);

  /// Layer A: four regions (the quadrants), a strip of free land between them, sea round them.
  static Uint8List regionsA() => _fill((x, y) {
        if (!_land(x, y)) return sea;
        if (_strip(x, y)) return freeLand;
        return firstRegion + (x < 32 ? 0 : 1) + (y < 32 ? 0 : 2);
      });

  /// Layer B: the same land in two regions (west and east of the strip).
  static Uint8List regionsB() => _fill((x, y) {
        if (!_land(x, y)) return sea;
        if (x >= 30 && x <= 33) return freeLand;
        return firstRegion + (x < 32 ? 0 : 1);
      });

  /// The relief: a mountain ridge along the diagonal, a river down column 16 with a ford at rows 40-41,
  /// a lake of 5 x 5 tiles at (46..50, 46..50).
  static Uint8List relief() => _fill((x, y) {
        if (!_land(x, y)) return 0;
        var b = 0;
        if ((x - y).abs() <= 1 && x > 8 && x < 56) b |= 1;
        if (x == 16) b |= (y == 40 || y == 41) ? 3 << 1 : 1 << 1;
        if (x >= 46 && x <= 50 && y >= 46 && y <= 50) b |= 2 << 1;
        return b;
      });

  static Uint8List _fill(int Function(int x, int y) cell) {
    final out = Uint8List(width * height);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        out[y * width + x] = cell(x, y);
      }
    }
    return out;
  }
}
