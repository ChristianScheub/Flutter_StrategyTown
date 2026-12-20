import 'dart:typed_data';

/// A joined area of tiles, found by walking from one tile to its neighbours
/// (up, down, left, right) as long as they pass a test.
///
/// Tiles already reached are stamped in an array around the first tile (a
/// set look-up per neighbour was the main cost of these walks), and kept in a
/// set only beyond it. The area itself is kept as one byte per tile of its
/// bounding box, or as a set when it is thin and spread far.
class TileArea {
  final int _minX, _minY, _width, _height;
  final Uint8List? _bits;
  final Set<int>? _keys;

  TileArea._(this._minX, this._minY, this._width, this._height, this._bits, this._keys);

  static const _dirs = [(1, 0), (-1, 0), (0, 1), (0, -1)];
  static const _size = 256;
  static final Int32List _stamp = Int32List(_size * _size);
  static int _gen = 0;

  /// The tiles a walk has reached, in the order reached: kept between walks
  /// (growing them tile by tile was a good part of a long walk). A walk
  /// started from within a test of another walk gets its own.
  static Int32List _xs = Int32List(1024), _ys = Int32List(1024);
  static bool _busy = false;

  // Plain arithmetic (no bit operations) keeps the key exact on the web too.
  static int _key(int x, int y) => (x + 16384) * 32768 + (y + 16384);

  /// The tile ([x], [y]) and every tile passing [enterable] that is joined to
  /// it through such tiles; null if there are more than [limit].
  static TileArea? flood(int x, int y, bool Function(int, int) enterable, int limit) =>
      _walk(x, y, enterable, limit, null, 0, 0);

  /// Whether the area of ([x], [y]) (as [flood] finds it) is at most [limit]
  /// tiles and no tile next to ([nearX], [nearY]) belongs to it: the same as
  /// `area != null && !area.touches(nearX, nearY)`. The walk stops as soon
  /// as it reaches a tile next to ([nearX], [nearY]): the answer is then no,
  /// whether the area would have stayed within [limit] or not.
  static bool cutOff(int x, int y, bool Function(int, int) enterable, int limit, int nearX, int nearY) {
    if ((x - nearX).abs() + (y - nearY).abs() == 1) return false;
    _reachedNear = false;
    final area = _walk(x, y, enterable, limit, true, nearX, nearY);
    return !_reachedNear && area != null;
  }

  static bool _reachedNear = false;

  static TileArea? _walk(int x, int y, bool Function(int, int) enterable, int limit,
      bool? stopNear, int nearX, int nearY) {
    if (_busy) {
      return _flood(x, y, enterable, limit, Int32List(1024), Int32List(1024), stopNear, nearX, nearY);
    }
    _busy = true;
    try {
      return _flood(x, y, enterable, limit, _xs, _ys, stopNear, nearX, nearY);
    } finally {
      _busy = false;
    }
  }

  static TileArea? _flood(int x, int y, bool Function(int, int) enterable, int limit,
      Int32List xs, Int32List ys, bool? stopNear, int nearX, int nearY) {
    var gen = ++_gen;
    if (gen >= 1 << 30) {
      _stamp.fillRange(0, _stamp.length, 0);
      gen = _gen = 1;
    }
    final stamp = _stamp;
    final ox = x - _size ~/ 2, oy = y - _size ~/ 2;
    Set<int>? far;
    xs[0] = x;
    ys[0] = y;
    var n = 1;
    stamp[(x - ox) * _size + (y - oy)] = gen;
    var minX = x, maxX = x, minY = y, maxY = y;
    for (var i = 0; i < n; i++) {
      final px = xs[i], py = ys[i];
      // The four neighbours in the order of [_dirs], worked out in place and
      // written out one after the other (a loop over them keeps a dozen values
      // on the stack, and a record per step made each sum a call).
      {
        final nx = px + 1, ny = py;
        final ix = nx - ox, iy = ny - oy;
        final inside = ix >= 0 && ix < _size && iy >= 0 && iy < _size;
        if (inside ? stamp[ix * _size + iy] != gen : far == null || !far.contains(_key(nx, ny))) {
          if (enterable(nx, ny)) {
            if (inside) {
              stamp[ix * _size + iy] = gen;
            } else {
              (far ??= <int>{}).add(_key(nx, ny));
            }
            if (n == xs.length) {
              final bx = Int32List(n * 2)..setRange(0, n, xs);
              final by = Int32List(n * 2)..setRange(0, n, ys);
              if (identical(xs, _xs)) {
                _xs = bx;
                _ys = by;
              }
              xs = bx;
              ys = by;
            }
            if (stopNear != null && (nx - nearX).abs() + (ny - nearY).abs() == 1) {
              _reachedNear = true;
              return null;
            }
            xs[n] = nx;
            ys[n++] = ny;
            if (n > limit) return null;
            if (nx < minX) minX = nx;
            if (nx > maxX) maxX = nx;
            if (ny < minY) minY = ny;
            if (ny > maxY) maxY = ny;
          }
        }
      }
      {
        final nx = px - 1, ny = py;
        final ix = nx - ox, iy = ny - oy;
        final inside = ix >= 0 && ix < _size && iy >= 0 && iy < _size;
        if (inside ? stamp[ix * _size + iy] != gen : far == null || !far.contains(_key(nx, ny))) {
          if (enterable(nx, ny)) {
            if (inside) {
              stamp[ix * _size + iy] = gen;
            } else {
              (far ??= <int>{}).add(_key(nx, ny));
            }
            if (n == xs.length) {
              final bx = Int32List(n * 2)..setRange(0, n, xs);
              final by = Int32List(n * 2)..setRange(0, n, ys);
              if (identical(xs, _xs)) {
                _xs = bx;
                _ys = by;
              }
              xs = bx;
              ys = by;
            }
            if (stopNear != null && (nx - nearX).abs() + (ny - nearY).abs() == 1) {
              _reachedNear = true;
              return null;
            }
            xs[n] = nx;
            ys[n++] = ny;
            if (n > limit) return null;
            if (nx < minX) minX = nx;
            if (nx > maxX) maxX = nx;
            if (ny < minY) minY = ny;
            if (ny > maxY) maxY = ny;
          }
        }
      }
      {
        final nx = px, ny = py + 1;
        final ix = nx - ox, iy = ny - oy;
        final inside = ix >= 0 && ix < _size && iy >= 0 && iy < _size;
        if (inside ? stamp[ix * _size + iy] != gen : far == null || !far.contains(_key(nx, ny))) {
          if (enterable(nx, ny)) {
            if (inside) {
              stamp[ix * _size + iy] = gen;
            } else {
              (far ??= <int>{}).add(_key(nx, ny));
            }
            if (n == xs.length) {
              final bx = Int32List(n * 2)..setRange(0, n, xs);
              final by = Int32List(n * 2)..setRange(0, n, ys);
              if (identical(xs, _xs)) {
                _xs = bx;
                _ys = by;
              }
              xs = bx;
              ys = by;
            }
            if (stopNear != null && (nx - nearX).abs() + (ny - nearY).abs() == 1) {
              _reachedNear = true;
              return null;
            }
            xs[n] = nx;
            ys[n++] = ny;
            if (n > limit) return null;
            if (nx < minX) minX = nx;
            if (nx > maxX) maxX = nx;
            if (ny < minY) minY = ny;
            if (ny > maxY) maxY = ny;
          }
        }
      }
      {
        final nx = px, ny = py - 1;
        final ix = nx - ox, iy = ny - oy;
        final inside = ix >= 0 && ix < _size && iy >= 0 && iy < _size;
        if (inside ? stamp[ix * _size + iy] != gen : far == null || !far.contains(_key(nx, ny))) {
          if (enterable(nx, ny)) {
            if (inside) {
              stamp[ix * _size + iy] = gen;
            } else {
              (far ??= <int>{}).add(_key(nx, ny));
            }
            if (n == xs.length) {
              final bx = Int32List(n * 2)..setRange(0, n, xs);
              final by = Int32List(n * 2)..setRange(0, n, ys);
              if (identical(xs, _xs)) {
                _xs = bx;
                _ys = by;
              }
              xs = bx;
              ys = by;
            }
            if (stopNear != null && (nx - nearX).abs() + (ny - nearY).abs() == 1) {
              _reachedNear = true;
              return null;
            }
            xs[n] = nx;
            ys[n++] = ny;
            if (n > limit) return null;
            if (nx < minX) minX = nx;
            if (nx > maxX) maxX = nx;
            if (ny < minY) minY = ny;
            if (ny > maxY) maxY = ny;
          }
        }
      }
    }
    final width = maxX - minX + 1, height = maxY - minY + 1;
    if (width * height > 65536) {
      return TileArea._(minX, minY, width, height, null,
          {for (var i = 0; i < n; i++) _key(xs[i], ys[i])});
    }
    final bits = Uint8List(width * height);
    for (var i = 0; i < n; i++) {
      bits[(xs[i] - minX) * height + (ys[i] - minY)] = 1;
    }
    return TileArea._(minX, minY, width, height, bits, null);
  }

  /// Whether ([x], [y]) belongs to the area.
  bool contains(int x, int y) {
    final ix = x - _minX, iy = y - _minY;
    if (ix < 0 || ix >= _width || iy < 0 || iy >= _height) return false;
    final b = _bits;
    return b != null ? b[ix * _height + iy] == 1 : _keys!.contains(_key(x, y));
  }

  /// Whether a tile next to ([x], [y]) belongs to the area.
  bool touches(int x, int y) {
    for (final d in _dirs) {
      if (contains(x + d.$1, y + d.$2)) return true;
    }
    return false;
  }
}
