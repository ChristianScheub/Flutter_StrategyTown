import 'dart:math';
import 'dart:typed_data';

import 'world_source.dart';

/// What [WorldGen.kindAt] says about a tile.
class WorldKind {
  WorldKind._();

  /// Not water here (the tile is whatever the terrain generator makes it).
  static const int land = 0;
  static const int sea = 1;

  /// A river tile (water).
  static const int river = 2;

  /// A tile of a river that can be walked (grass): a ford.
  static const int ford = 3;

  /// A lake where a river runs out of land without reaching the sea.
  static const int lake = 4;
}

class _Cell {
  final int i, j;
  final double vx, vy, h;
  final bool sea;
  bool downKnown = false;
  int down = -1; // index into WorldGen._dirs, -1: none (a sink)
  bool springKnown = false, hasSpring = false;
  int upstream = -1;
  _Cell(this.i, this.j, this.vx, this.vy, this.h, this.sea);
}

/// The water of the realistic world: seas, rivers, lakes and fords, a pure
/// function of the seed and the position (nothing is stored but caches of it,
/// so any tile can be asked for in any order, however far from the others).
///
/// Seas: a large-scale "continent" noise below a level, with a finer octave for
/// coasts, bays and islands. Around the origin the land is raised (the home
/// continent, so the start circles are on land) and a few seas reach in
/// towards it.
///
/// Rivers: a drainage tree on a grid of cells ([_cell] tiles wide, one jittered
/// node each). Every land node flows to its lowest neighbour. A node has a
/// river if a spring lies at or above it, so a river never ends in the middle
/// of land: it starts at a spring and runs on, taking in the springs and
/// streams that drain through it, to the sea, or to a lake in a sink. Each
/// connection is drawn as a meandering line; its width grows with the
/// catchment (1, 2 or 3 tiles). Every few tiles there is a ford (a walkable
/// gap).
///
/// The tiles are worked out in blocks of 64 x 64 and kept.
class WorldGen implements WorldSource {
  final int seed;
  WorldGen(this.seed);

  // Seas.
  static const double _contScale = 300;
  static const double _seaLevel = -0.18;
  static const double _fineAmp = 0.12, _fineScale = 0.07;
  static const double _coreRadius = 40, _coreFade = 80, _coreBoost = 0.8;
  static const int _bays = 5;
  static const double _bayDist = 80, _bayRad = 48, _bayAmp = 1.2;

  // Lakes of their own (not at a river's end): one of 60 x 60 tiles in seven
  // of ten cells, 7 to 15 tiles wide, never at the start.
  static const int _lakeCell = 60;
  static const double _lakeChance = 0.7, _lakeMin = 7, _lakeMax = 15, _lakeFreeRadius = 30;

  // Rivers.
  static const int _cell = 14;
  static const double _heightOctave2 = 0.3, _heightOctave3 = 0.1;
  static const double _springShare = 0.08;
  static const double _springMinHeight = 0.1;
  static const int _springSearchCap = 300;
  static const int _wideUpstream = 40, _hugeUpstream = 130;
  static const double _meander = 0.28, _meanderWave = 16;
  static const double _fordChance = 0.3, _fordLength = 2;

  static const _dirs = [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, 1), (1, -1), (-1, -1)];
  static final List<double> _gx = List.generate(16, (i) => cos(i * pi / 8));
  static final List<double> _gy = List.generate(16, (i) => sin(i * pi / 8));

  // Integer hash with plain arithmetic only (exact on the web too).
  int _hash(int x, int y, int salt) {
    var h = (x * 374761 + y * 668265 + salt * 2147 + (seed % 2147483629) * 31 + 1013) % 2147483629;
    h = (h * 48271 + 11) % 2147483629;
    h = h ^ (h >> 15);
    h = (h * 16807 + 7) % 2147483629;
    h = h ^ (h >> 13);
    return h;
  }

  static double _fade(double t) => t * t * t * (t * (t * 6 - 15) + 10);

  /// Gradient noise, one cell per unit.
  double _noise(double x, double y, int salt) {
    final x0 = x.floor(), y0 = y.floor();
    final fx = x - x0, fy = y - y0;
    double g(int ix, int iy, double dx, double dy) {
      final k = _hash(ix, iy, salt) & 15;
      return _gx[k] * dx + _gy[k] * dy;
    }

    final a = g(x0, y0, fx, fy), b = g(x0 + 1, y0, fx - 1, fy);
    final c = g(x0, y0 + 1, fx, fy - 1), d = g(x0 + 1, y0 + 1, fx - 1, fy - 1);
    final u = _fade(fx), v = _fade(fy);
    final ab = a + (b - a) * u;
    return ab + ((c + (d - c) * u) - ab) * v;
  }

  /// The seas that reach in towards the start area: centre and radius (worked
  /// out once).
  late final List<(double, double, double)> _bayList = () {
    final base = (_hash(0, 0, 91) % 10000) / 10000 * 2 * pi;
    return [
      for (var k = 0; k < _bays; k++)
        (
          (_bayDist * (0.8 + 0.4 * (_hash(k, 2, 93) % 1000) / 1000)) *
              cos(base + 2 * pi * k / _bays + ((_hash(k, 1, 92) % 1000) / 1000 - 0.5) * 0.9),
          (_bayDist * (0.8 + 0.4 * (_hash(k, 2, 93) % 1000) / 1000)) *
              sin(base + 2 * pi * k / _bays + ((_hash(k, 1, 92) % 1000) / 1000 - 0.5) * 0.9),
          _bayRad * (0.8 + 0.5 * (_hash(k, 3, 94) % 1000) / 1000),
        ),
    ];
  }();

  /// Seas that reach in towards the start area (a negative term).
  double _baysTerm(double x, double y) {
    var v = 0.0;
    for (final (cx, cy, rr) in _bayList) {
      final dx = x - cx, dy = y - cy;
      if (dx > rr || dx < -rr || dy > rr || dy < -rr) continue;
      final t = 1 - sqrt(dx * dx + dy * dy) / rr;
      if (t > 0) v -= _bayAmp * t * t * (3 - 2 * t);
    }
    return v;
  }

  double _homeLand(double x, double y) {
    final r = sqrt(x * x + y * y);
    if (r >= _coreRadius + _coreFade) return 0;
    final t = r <= _coreRadius ? 1.0 : 1 - (r - _coreRadius) / _coreFade;
    return _coreBoost * t * t * (3 - 2 * t);
  }

  /// How inland a point is: below [_seaLevel] it is sea.
  double _continent(double x, double y) {
    const s = _contScale;
    final v = _noise(x / s, y / s, 1) +
        _noise(x / (s * 0.43), y / (s * 0.43), 2) * 0.5 +
        _noise(x / (s * 0.18), y / (s * 0.18), 3) * 0.25 +
        _noise(x / (s * _fineScale), y / (s * _fineScale), 4) * _fineAmp;
    return v + _homeLand(x, y) + _baysTerm(x, y);
  }

  /// The height the rivers run down (the continent without the fine coast).
  double _height(double x, double y) {
    const s = _contScale;
    return _noise(x / s, y / s, 1) +
        _noise(x / (s * 0.43), y / (s * 0.43), 2) * _heightOctave2 +
        _noise(x / (s * 0.18), y / (s * 0.18), 3) * _heightOctave3 +
        _homeLand(x, y) +
        _baysTerm(x, y);
  }

  /// Whether ([x], [y]) is open sea.
  bool isSea(int x, int y) => _continent(x.toDouble(), y.toDouble()) < _seaLevel;

  // ---- the river graph ----

  final _CellTable _cells = _CellTable();

  _Cell _cellAt(int i, int j) {
    final known = _cells.at(i, j);
    if (known != null) return known;
    final jx = 0.15 + 0.7 * (_hash(i, j, 41) % 1000) / 1000;
    final jy = 0.15 + 0.7 * (_hash(i, j, 42) % 1000) / 1000;
    final vx = (i + jx) * _cell, vy = (j + jy) * _cell;
    final h = _height(vx, vy) + (_hash(i, j, 43) % 1000) * 1e-6;
    final made = _Cell(i, j, vx, vy, h, _continent(vx, vy) < _seaLevel);
    _cells.put(made);
    return made;
  }

  void _findDown(_Cell c) {
    if (c.downKnown) return;
    c.downKnown = true;
    if (c.sea) return;
    var best = -1;
    var bestHeight = c.h;
    for (var d = 0; d < 8; d++) {
      final n = _cellAt(c.i + _dirs[d].$1, c.j + _dirs[d].$2);
      if (n.h < bestHeight) {
        bestHeight = n.h;
        best = d;
      }
    }
    c.down = best;
  }

  _Cell? _downOf(_Cell c) {
    _findDown(c);
    return c.down < 0 ? null : _cellAt(c.i + _dirs[c.down].$1, c.j + _dirs[c.down].$2);
  }

  bool _flowsInto(_Cell u, _Cell x) {
    _findDown(u);
    return u.down >= 0 && u.i + _dirs[u.down].$1 == x.i && u.j + _dirs[u.down].$2 == x.j;
  }

  bool _isSpring(_Cell c) =>
      !c.sea && c.h > _springMinHeight && (_hash(c.i, c.j, 81) % 100000) < _springShare * 100000;

  /// Whether a spring lies at or above [c] (the search is capped; past the
  /// cap the answer is yes, so a river never ends before the sea).
  bool _springAbove(_Cell c) {
    if (c.springKnown) return c.hasSpring;
    var n = 0, found = false;
    final stack = <_Cell>[c];
    while (stack.isNotEmpty) {
      final x = stack.removeLast();
      if (_isSpring(x) || ++n >= _springSearchCap) {
        found = true;
        break;
      }
      for (final d in _dirs) {
        final u = _cellAt(x.i + d.$1, x.j + d.$2);
        if (!u.sea && _flowsInto(u, x)) stack.add(u);
      }
    }
    c.springKnown = true;
    return c.hasSpring = found;
  }

  /// How many nodes drain through [c] (itself included), counted up to the
  /// size of a huge river.
  int _catchment(_Cell c) {
    if (c.upstream >= 0) return c.upstream;
    var n = 0;
    final stack = <_Cell>[c];
    while (stack.isNotEmpty && n < _hugeUpstream) {
      final x = stack.removeLast();
      n++;
      for (final d in _dirs) {
        final u = _cellAt(x.i + d.$1, x.j + d.$2);
        if (!u.sea && _flowsInto(u, x)) stack.add(u);
      }
    }
    return c.upstream = n;
  }

  // ---- blocks of tiles ----

  static const int _block = 64;
  final Map<int, Uint8List> _blocks = {};

  /// What the water layer makes of ([x], [y]): a [WorldKind].
  @override
  int kindAt(int x, int y) {
    final bx = (x / _block).floor(), by = (y / _block).floor();
    final block = _blockAt(bx, by);
    return block[(y - by * _block) * _block + (x - bx * _block)];
  }

  Uint8List _blockAt(int bx, int by) {
    final key = (bx + 8192) * 16384 + (by + 8192);
    final known = _blocks[key];
    if (known != null) return known;
    final out = Uint8List(_block * _block);
    _build(bx, by, out);
    return _blocks[key] = out;
  }

  void _plot(Uint8List out, int ox, int oy, int x, int y, int kind) {
    final lx = x - ox, ly = y - oy;
    if (lx < 0 || ly < 0 || lx >= _block || ly >= _block) return;
    final o = ly * _block + lx;
    if (kind == WorldKind.ford || out[o] != WorldKind.ford) out[o] = kind;
  }

  void _build(int bx, int by, Uint8List out) {
    final ox = bx * _block, oy = by * _block;
    const margin = 3;
    final i0 = (ox / _cell).floor() - margin, i1 = ((ox + _block) / _cell).floor() + margin;
    final j0 = (oy / _cell).floor() - margin, j1 = ((oy + _block) / _cell).floor() + margin;
    for (var j = j0; j <= j1; j++) {
      for (var i = i0; i <= i1; i++) {
        final c = _cellAt(i, j);
        if (c.sea || !_springAbove(c)) continue;
        final d = _downOf(c);
        final catchment = _catchment(c);
        if (d == null) {
          // A sink: the river ends in a lake.
          final r = 3 + _hash(i, j, 51) % 3 + (catchment >= _wideUpstream ? 3 : 0);
          for (var y = -r; y <= r; y++) {
            for (var x = -r; x <= r; x++) {
              if (x * x + y * y <= r * r + 1) _plot(out, ox, oy, c.vx.round() + x, c.vy.round() + y, WorldKind.lake);
            }
          }
          continue;
        }
        _drawRiver(out, ox, oy, c, d, catchment >= _hugeUpstream ? 3 : (catchment >= _wideUpstream ? 2 : 1));
      }
    }
    _drawLakes(out, ox, oy);
    // The sea: the continent value on a grid of 4 tiles, between them linear
    // (the coast has no detail finer than that; the points of the grid are the
    // same for neighbouring blocks, so the coast is whole across blocks).
    const step = 4, n = _block ~/ step + 1;
    final grid = Float64List(n * n);
    for (var gy = 0; gy < n; gy++) {
      for (var gx = 0; gx < n; gx++) {
        grid[gy * n + gx] = _continent((ox + gx * step).toDouble(), (oy + gy * step).toDouble());
      }
    }
    for (var y = 0; y < _block; y++) {
      final gy = y ~/ step, fy = (y % step) / step;
      for (var x = 0; x < _block; x++) {
        final gx = x ~/ step, fx = (x % step) / step;
        final a = grid[gy * n + gx], b = grid[gy * n + gx + 1];
        final c = grid[(gy + 1) * n + gx], d = grid[(gy + 1) * n + gx + 1];
        final top = a + (b - a) * fx, bottom = c + (d - c) * fx;
        if (top + (bottom - top) * fy < _seaLevel) out[y * _block + x] = WorldKind.sea;
      }
    }
  }

  void _drawLakes(Uint8List out, int ox, int oy) {
    for (var j = (oy / _lakeCell).floor() - 1; j <= ((oy + _block) / _lakeCell).floor() + 1; j++) {
      for (var i = (ox / _lakeCell).floor() - 1; i <= ((ox + _block) / _lakeCell).floor() + 1; i++) {
        if ((_hash(i, j, 101) % 1000) / 1000 >= _lakeChance) continue;
        final lx = (i + 0.2 + 0.6 * (_hash(i, j, 102) % 1000) / 1000) * _lakeCell;
        final ly = (j + 0.2 + 0.6 * (_hash(i, j, 103) % 1000) / 1000) * _lakeCell;
        if (lx * lx + ly * ly < _lakeFreeRadius * _lakeFreeRadius) continue;
        final radius = _lakeMin + (_lakeMax - _lakeMin) * (_hash(i, j, 104) % 1000) / 1000;
        // Only the tiles of this block are drawn ([_plot] drops the others), so only
        // those are looked at: the lake's box cut to the block.
        final x0 = max((lx - radius * 1.4).floor(), ox), x1 = min((lx + radius * 1.4).ceil(), ox + _block - 1);
        final y0 = max((ly - radius * 1.4).floor(), oy), y1 = min((ly + radius * 1.4).ceil(), oy + _block - 1);
        for (var y = y0; y <= y1; y++) {
          for (var x = x0; x <= x1; x++) {
            final dx = x - lx, dy = y - ly;
            final r = radius * (1 + 0.35 * _noise(x / 7.0, y / 7.0, 105));
            if (dx * dx * 0.8 + dy * dy * 1.25 <= r * r) _plot(out, ox, oy, x, y, WorldKind.lake);
          }
        }
      }
    }
  }

  void _drawRiver(Uint8List out, int ox, int oy, _Cell a, _Cell b, int width) {
    final dx = b.vx - a.vx, dy = b.vy - a.vy;
    final len = sqrt(dx * dx + dy * dy);
    final nx = -dy / len, ny = dx / len;
    final steps = (len * 1.6).ceil();
    final phase = (_hash(a.i, a.j, 61) % 1000) / 10.0;
    final amp = _meander * len;
    final fordAt = 0.28 + 0.44 * ((_hash(a.i, a.j, 62) % 1000) / 1000);
    final hasFord = (_hash(a.i, a.j, 63) % 1000) / 1000 < _fordChance;
    final fordSpan = _fordLength / len;
    for (var s = 0; s <= steps; s++) {
      final t = s / steps;
      final off = sin(pi * t) *
          (amp * _noise(t * len / _meanderWave + phase, 0.5, 71) * 1.6 + 1.2 * _noise(t * len / 6 + phase, 3.5, 72));
      final x = (a.vx + dx * t + nx * off).round();
      final y = (a.vy + dy * t + ny * off).round();
      final kind = hasFord && t >= fordAt && t <= fordAt + fordSpan ? WorldKind.ford : WorldKind.river;
      _plot(out, ox, oy, x, y, kind);
      if (width >= 2) {
        _plot(out, ox, oy, x + 1, y, kind);
        _plot(out, ox, oy, x, y + 1, kind);
      }
      if (width >= 3) {
        _plot(out, ox, oy, x - 1, y, kind);
        _plot(out, ox, oy, x, y - 1, kind);
      }
    }
  }
}

/// The cells made so far, in an open-addressing table over their grid
/// coordinates (asked for again and again while the rivers are worked out; a
/// hash map of integer keys cost a hundred instructions a look-up).
final class _CellTable {
  Int32List _is = Int32List(256), _js = Int32List(256);
  List<_Cell?> _cells = List.filled(256, null);
  int _used = 0;

  static int _slot(int i, int j) => (i * 73856093) ^ (j * 19349663);

  _Cell? at(int i, int j) {
    final cells = _cells, is_ = _is, js = _js, mask = cells.length - 1;
    var k = _slot(i, j) & mask;
    while (true) {
      final c = cells[k];
      if (c == null) return null;
      if (is_[k] == i && js[k] == j) return c;
      k = (k + 1) & mask;
    }
  }

  /// Adds [cell] (there is none for its coordinates yet).
  void put(_Cell cell) {
    if (2 * (_used + 1) > _cells.length) _grow();
    final cells = _cells, mask = cells.length - 1;
    var k = _slot(cell.i, cell.j) & mask;
    while (cells[k] != null) {
      k = (k + 1) & mask;
    }
    cells[k] = cell;
    _is[k] = cell.i;
    _js[k] = cell.j;
    _used++;
  }

  void _grow() {
    final old = _cells;
    final size = old.length * 2;
    final cells = List<_Cell?>.filled(size, null);
    final is_ = Int32List(size), js = Int32List(size);
    final mask = size - 1;
    for (final c in old) {
      if (c == null) continue;
      var k = _slot(c.i, c.j) & mask;
      while (cells[k] != null) {
        k = (k + 1) & mask;
      }
      cells[k] = c;
      is_[k] = c.i;
      js[k] = c.j;
    }
    _cells = cells;
    _is = is_;
    _js = js;
  }
}
