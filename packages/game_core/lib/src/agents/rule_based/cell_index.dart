import 'dart:typed_data';

/// Places 0 to n - 1 sorted into the square cells of a grid by their tile
/// ([xs], [ys]): the places of one cell stay in ascending order. The cells of
/// the box around all places are numbered row by row and held in two arrays
/// (no map, no list per cell); a box much larger than the number of places
/// numbers only the cells that hold some.
final class CellIndex {
  CellIndex._(this.size, this._x0, this._y0, this._width, this._height, this._ids, this.start, this.items);

  /// The side of a cell, in tiles.
  final int size;
  final int _x0, _y0, _width, _height;

  /// Cell key to number, for a box that is too large for the dense numbering.
  final Map<int, int>? _ids;

  /// The places of the cell numbered `s` are [items] from `start[s]` up to
  /// (not including) `start[s + 1]`.
  final Int32List start, items;

  static final Int32List _none = Int32List(0);
  static Int32List _cxs = Int32List(256), _cys = Int32List(256);
  // Used while an index is made only.
  static Int32List _slotOf = Int32List(256), _fill = Int32List(256);

  static int cellOf(int v, int size) => v >= 0 ? v ~/ size : -((-v - 1) ~/ size) - 1;
  static int _key(int cx, int cy) => (cx + 16384) * 32768 + (cy + 16384);

  /// The places of the first [n] entries of [xs] and [ys] (those with a zero
  /// in [skip], if given, are left out) in cells of [size] tiles.
  factory CellIndex(int n, int size, Int32List xs, Int32List ys, Uint8List? skip) {
    final s = size < 1 ? 1 : size;
    if (_cxs.length < n) {
      _cxs = Int32List(n * 2);
      _cys = Int32List(n * 2);
    }
    final cxs = _cxs, cys = _cys;
    var x0 = 0, x1 = 0, y0 = 0, y1 = 0, kept = 0;
    for (var i = 0; i < n; i++) {
      if (skip != null && skip[i] != 0) continue;
      final cx = cellOf(xs[i], s), cy = cellOf(ys[i], s);
      cxs[i] = cx;
      cys[i] = cy;
      if (kept++ == 0) {
        x0 = x1 = cx;
        y0 = y1 = cy;
      } else {
        if (cx < x0) x0 = cx;
        if (cx > x1) x1 = cx;
        if (cy < y0) y0 = cy;
        if (cy > y1) y1 = cy;
      }
    }
    if (kept == 0) return CellIndex._(s, 0, 0, 0, 0, null, Int32List(1), _none);
    final width = x1 - x0 + 1, height = y1 - y0 + 1;
    final dense = width * height <= 4096 + 4 * kept;
    final ids = dense ? null : <int, int>{};
    // The number of each place's cell (-1: left out), counted per cell.
    if (_slotOf.length < n) _slotOf = Int32List(n * 2);
    final slotOf = _slotOf;
    var cells = width * height;
    if (!dense) {
      for (var i = 0; i < n; i++) {
        if (skip != null && skip[i] != 0) {
          slotOf[i] = -1;
          continue;
        }
        final key = _key(cxs[i], cys[i]);
        slotOf[i] = ids![key] ??= ids.length;
      }
      cells = ids!.length;
    } else {
      for (var i = 0; i < n; i++) {
        slotOf[i] = skip != null && skip[i] != 0 ? -1 : (cxs[i] - x0) * height + (cys[i] - y0);
      }
    }
    final start = Int32List(cells + 1);
    for (var i = 0; i < n; i++) {
      final c = slotOf[i];
      if (c >= 0) start[c + 1]++;
    }
    for (var c = 0; c < cells; c++) {
      start[c + 1] += start[c];
    }
    if (_fill.length < start.length) _fill = Int32List(start.length * 2);
    final fill = _fill..setRange(0, start.length, start);
    final items = Int32List(kept);
    for (var i = 0; i < n; i++) {
      final c = slotOf[i];
      if (c >= 0) items[fill[c]++] = i;
    }
    return CellIndex._(s, x0, y0, width, height, ids, start, items);
  }

  /// The number of the cell ([cx], [cy]), or -1 when no place is in it.
  int slotOf(int cx, int cy) {
    final ids = _ids;
    if (ids == null) {
      final dx = cx - _x0, dy = cy - _y0;
      return dx >= 0 && dx < _width && dy >= 0 && dy < _height ? dx * _height + dy : -1;
    }
    return ids[_key(cx, cy)] ?? -1;
  }
}
