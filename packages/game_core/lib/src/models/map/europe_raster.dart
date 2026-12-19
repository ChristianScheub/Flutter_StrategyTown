import 'dart:convert';
import 'dart:typed_data';

import 'europe_data.dart';

/// The map of the Europe scenario as a raster: for every tile the sea, free
/// land or the country it belongs to. Decoded once from [europeRaster] (see
/// `tool/europe_map/build_europe.py` for how it is made), outside the raster
/// everything is sea.
class EuropeRaster {
  /// Ids of the raster.
  static const int sea = 0;
  static const int freeLand = 1;

  /// The id of the first country; the country `europeNations[i]` has the id
  /// `firstNation + i`.
  static const int firstNation = 2;

  final int width;
  final int height;

  /// The tile of the game at column 0, row 0.
  final int originX;
  final int originY;
  final Uint8List _ids;

  EuropeRaster._(this.width, this.height, this.originX, this.originY, this._ids);

  /// The raster of [europeRaster]; decoded on first use.
  static final EuropeRaster instance = decode(europeRaster, europeWidth, europeHeight, europeOriginX, europeOriginY);

  /// Decodes [encoded]: per row, runs of "the same as the row above" (tag 255)
  /// and runs of one id (the tag), each with its length as a varint.
  static EuropeRaster decode(String encoded, int width, int height, int originX, int originY) {
    final bytes = base64Decode(encoded);
    final ids = Uint8List(width * height);
    var at = 0;
    for (var y = 0; y < height; y++) {
      var x = 0;
      while (x < width) {
        final tag = bytes[at++];
        var length = 0, shift = 0;
        while (true) {
          final b = bytes[at++];
          length |= (b & 0x7f) << shift;
          if (b & 0x80 == 0) break;
          shift += 7;
        }
        if (tag == 255) {
          if (y > 0) ids.setRange(y * width + x, y * width + x + length, ids, (y - 1) * width + x);
        } else {
          ids.fillRange(y * width + x, y * width + x + length, tag);
        }
        x += length;
      }
    }
    return EuropeRaster._(width, height, originX, originY, ids);
  }

  /// The id at tile ([x], [y]) of the game (sea outside the raster).
  int idAt(int x, int y) {
    final c = x - originX, r = y - originY;
    if (c < 0 || r < 0 || c >= width || r >= height) return sea;
    return _ids[r * width + c];
  }

  /// The index in [europeNations] of the country at the tile, or -1 (sea or free land).
  int nationIndexAt(int x, int y) {
    final id = idAt(x, y);
    return id < firstNation ? -1 : id - firstNation;
  }

  /// Whether there is land (a country or free land) at the tile.
  bool isLand(int x, int y) => idAt(x, y) != sea;

  /// How many tiles carry [id].
  int count(int id) {
    var n = 0;
    for (final v in _ids) {
      if (v == id) n++;
    }
    return n;
  }
}
