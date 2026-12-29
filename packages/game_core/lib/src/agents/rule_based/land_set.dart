import 'dart:typed_data';

/// A read-only set of tile keys (see `LandField.tileKey`): "the tiles of my land".
///
/// It is kept as a table of bytes over a box, filled while the tiles are found,
/// where a hash set costs a hash insert for each; asking whether a tile is in it
/// is a little arithmetic and one read. (A class of its own,
/// not a [Set]: one more kind of set in the program would make every set call
/// in it a little slower to dispatch.)
final class LandSet {
  LandSet._(this._minX, this._minY, this._w, this._h, this._bits, this._n);

  /// The set without a tile.
  static final LandSet empty = LandSet._(0, 0, 0, 0, Uint8List(0), 0);

  /// The set of the tiles marked 1 in [bits], a table of [w] x [h] tiles whose
  /// corner (first column, first row) is the tile ([minX], [minY]); [count]
  /// is how many are marked. The table is kept as it is, not copied.
  factory LandSet.ofBits(int minX, int minY, int w, int h, Uint8List bits, int count) =>
      count == 0 ? empty : LandSet._(minX, minY, w, h, bits, count);

  final int _minX, _minY, _w, _h, _n;
  final Uint8List _bits;

  /// Whether the tile with this key (`(x + 16384) * 32768 + (y + 16384)`) is in the set.
  bool contains(int key) {
    if (key < 0) return false;
    final x = (key >> 15) - 16384 - _minX, y = (key & 32767) - 16384 - _minY;
    return x >= 0 && y >= 0 && x < _w && y < _h && _bits[x * _h + y] != 0;
  }

  int get length => _n;
  bool get isEmpty => _n == 0;
  bool get isNotEmpty => _n != 0;

  /// The keys of the tiles, column by column (not in the order they were found).
  Iterable<int> get keys sync* {
    for (var x = 0; x < _w; x++) {
      for (var y = 0; y < _h; y++) {
        if (_bits[x * _h + y] != 0) yield (x + _minX + 16384) * 32768 + (y + _minY + 16384);
      }
    }
  }
}
