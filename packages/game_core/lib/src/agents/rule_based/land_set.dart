import 'dart:typed_data';

/// A read-only set of tile keys (see `AiPlan.tileKey`): "the tiles of my land".
///
/// It is kept as a table of bits over the box around its tiles, so it costs a
/// few passes over the tiles to make, where a hash set costs a hash insert for
/// each; asking whether a tile is in it is a little arithmetic and one read.
/// Iterating gives the keys in the order they were given. (A class of its own,
/// not a [Set]: one more kind of set in the program would make every set call
/// in it a little slower to dispatch.)
final class LandSet {
  LandSet._(this._minX, this._minY, this._w, this._h, this._bits, this._order);

  /// The set without a tile.
  static final LandSet empty = LandSet._(0, 0, 0, 0, Uint8List(0), Int32List(0));

  /// The set of [keys] (all different, each below 2^30: tile coordinates within
  /// +-16384). The list is kept as it is, not copied: do not change it after.
  factory LandSet.ofKeys(Int32List keys) {
    if (keys.isEmpty) return empty;
    var minX = 1 << 30, maxX = -1, minY = 1 << 30, maxY = -1;
    for (var i = 0; i < keys.length; i++) {
      final k = keys[i];
      final x = k >> 15, y = k & 32767;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }
    final w = maxX - minX + 1, h = maxY - minY + 1;
    final bits = Uint8List(w * h);
    for (var i = 0; i < keys.length; i++) {
      final k = keys[i];
      bits[((k & 32767) - minY) * w + ((k >> 15) - minX)] = 1;
    }
    return LandSet._(minX, minY, w, h, bits, keys);
  }

  final int _minX, _minY, _w, _h;
  final Uint8List _bits;
  final Int32List _order;

  bool contains(int key) {
    if (key < 0) return false;
    final x = (key >> 15) - _minX, y = (key & 32767) - _minY;
    return x >= 0 && y >= 0 && x < _w && y < _h && _bits[y * _w + x] != 0;
  }

  int get length => _order.length;
  bool get isEmpty => _order.isEmpty;
  bool get isNotEmpty => _order.isNotEmpty;

  /// The keys, in the order they were given.
  Iterable<int> get keys => _order;
}
