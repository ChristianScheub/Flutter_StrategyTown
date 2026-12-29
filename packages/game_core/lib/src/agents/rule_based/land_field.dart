import 'dart:math';
import 'dart:typed_data';

import '../../models/buildings/building.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/map/tile_map.dart';
import 'ai_view.dart';

/// An answer of [landReachable] with what it was asked and made from.
final class _ReachMemo {
  _ReachMemo(this.map, this.dams, this.fromX, this.fromY, this.goals, this.out);
  TileMap map;
  final Set<int> dams;
  final int fromX, fromY;
  final List<Position> goals;
  final Map<int, bool> out;
}

/// The search for ways by land: whether places can be reached ([landReachable]) and, as an instance, the steps from
/// every tile around a goal to it ([landDistances]): tile key to steps, read only, kept in an array over the box
/// around the tiles that were found. (A class of its own, not a [Map]: one more kind of map in the program would make
/// every map call in it a little slower to dispatch.)
final class LandField {
  /// The most tiles one search for [landReachable] looks at.
  static const landReachTiles = 60000;

  /// One integer per tile (for sets and maps of tiles).
  static int tileKey(Position p) => (p.x + 16384) * 32768 + (p.y + 16384);

  /// Per goal (by tile key): whether it can be reached by land from [from]
  /// (walkable tiles and dams, buildings left out), within a box around the
  /// start and the goals. A goal the search did not settle (too many tiles)
  /// counts as reachable.
  static Map<int, bool> landReachable(AiView v, Position from, List<Position> goals) {
    if (goals.isEmpty) return <int, bool>{};
    final map = v.state.map;
    final dams = _damsOf(v.state.buildings);
    // The answer is made by the map, the dams, the start and the goals alone: the
    // same question again (the army stands where it stood, the rival's cities
    // are the same) has the answer of the last time, as long as the map can be
    // walked on where it could be then. (The answer is only read.) Dozens of
    // computer players ask, each again only some rounds later, so many answers are
    // kept, found by a number made of the start and the goals.
    var place = from.x * 31 + from.y;
    for (final g in goals) {
      place = (((place * 37 + g.x) & 0xffffff) * 41 + g.y) & 0xffffff;
    }
    final m = _reachMemo[place];
    if (m != null &&
        m.fromX == from.x &&
        m.fromY == from.y &&
        _samePlaces(m.goals, goals) &&
        m.dams.length == dams.length &&
        m.dams.containsAll(dams) &&
        TileMap.sameLand(m.map, map)) {
      // (the map as it is now is as good, and stays comparable with those to come)
      m.map = map;
      return m.out;
    }
    final out = _landFlood(map, dams, from, goals);
    // The oldest goes; the maps of the answers are not kept beyond that.
    if (m == null && _reachMemo.length >= _reachMemoSize) _reachMemo.remove(_reachMemo.keys.first);
    _reachMemo[place] = _ReachMemo(map, dams, from.x, from.y, List.of(goals), out);
    return out;
  }

  /// The tiles of the dams of [buildings], kept per list: the question above is
  /// asked many times of the same list, and a late game has thousands of buildings.
  static Set<int> _damsOf(List<Building> buildings) => _damsKept[buildings] ??= {
        for (final b in buildings)
          if (b.type == BuildingType.dam) tileKey(b.position),
      };

  static final Expando<Set<int>> _damsKept = Expando();

  static bool _samePlaces(List<Position> a, List<Position> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].x != b[i].x || a[i].y != b[i].y) return false;
    }
    return true;
  }

  /// The latest answers of [landReachable] (a map keeps them in the order they were first asked).
  static final Map<int, _ReachMemo> _reachMemo = {};
  static const _reachMemoSize = 256;

  /// Forgets the kept answers (for tests that compare a kept answer with a fresh one).
  static void forgetReach() => _reachMemo.clear();

  static Map<int, bool> _landFlood(TileMap map, Set<int> dams, Position from, List<Position> goals) {
    final out = <int, bool>{};
    var minX = from.x, maxX = from.x, minY = from.y, maxY = from.y;
    for (final g in goals) {
      minX = min(minX, g.x);
      maxX = max(maxX, g.x);
      minY = min(minY, g.y);
      maxY = max(maxY, g.y);
    }
    // Room for a way round: as far again as the farthest goal.
    var pad = 30;
    for (final g in goals) {
      pad = max(pad, g.manhattanDistance(from));
    }
    minX -= pad;
    maxX += pad;
    minY -= pad;
    maxY += pad;

    // The tiles joined to [from], found column by column: a seed is extended up
    // and down as far as the tiles are open (walkable or a dam), then the two
    // neighbouring columns are looked along that stretch for the stretches of
    // open tiles there, whose first tile becomes a seed in turn. What the
    // answer needs does not depend on the order the tiles are found in: a
    // goal counts as reachable when it is joined to [from], or when so many
    // tiles are that the search gives up ([landReachTiles]), or when all goals
    // are found.
    // The table holds one number per tile of the box, column after column,
    // with a rim of one tile marked "not walkable", so the search needs no
    // test for the edge of the box. The number of the search in the upper bits
    // of a tile's cell says whether what it holds is current; the lower four
    // bits: 1 not walkable, 2 found, 4 a goal, 8 walkable and not found yet.
    final h = maxY - minY + 3, w = maxX - minX + 3;
    final size = w * h;
    if (_reachCell.length < size) {
      _reachCell = Uint32List(size);
      _reachRuns = 0;
    }
    final cell = _reachCell;
    // The numbers of the searches stay below 2^27 (what the cells hold below
    // 2^31, where bit operations are exact on the web too).
    if (_reachRuns >= 1 << 26) {
      cell.fillRange(0, cell.length, 0);
      _reachRuns = 0;
    }
    final tag = ++_reachRuns << 4;
    for (var y = 0; y < h; y++) {
      cell[y] = tag | 1;
      cell[(w - 1) * h + y] = tag | 1;
    }
    for (var x = 1; x < w - 1; x++) {
      cell[x * h] = tag | 1;
      cell[x * h + h - 1] = tag | 1;
    }
    var wanted = 0;
    for (final g in goals) {
      final i = (g.x - minX + 1) * h + (g.y - minY + 1);
      if ((cell[i] ^ tag) >= 16) {
        cell[i] = tag | 4;
        wanted++;
      }
    }
    _reachSeedsX[0] = from.x;
    _reachSeedsY[0] = from.y;
    _reachSeeds = 1;
    _reachFound = 0;
    // Seeds are taken in the order they were found (the search spreads like a
    // wave, and ends early when all goals are near).
    var head = 0, count = 0;
    final noDams = dams.isEmpty;
    var all = false;
    while (head < _reachSeeds) {
      final x = _reachSeedsX[head], y = _reachSeedsY[head];
      head++;
      // Index of a tile of this column: base + its y.
      final base = (x - minX + 1) * h - minY + 1;
      final at = base + y;
      final d = cell[at] ^ tag;
      final state = d < 16 ? d : 0;
      // Found since it became a seed. The start is a seed whatever it is.
      if (state & 2 != 0) continue;
      cell[at] = tag | (state & 4) | 2;
      _reachFound += (state >> 2) & 1;
      final lo = _extend(cell, tag, base, y, -1, map, dams, noDams, x);
      final hi = _extend(cell, tag, base, y, 1, map, dams, noDams, x);
      count += hi - lo + 1;
      if (_reachFound == wanted || count > landReachTiles) {
        all = true;
        break;
      }
      _seed(cell, tag, base - h, lo, hi, x - 1, map, dams, noDams);
      _seed(cell, tag, base + h, lo, hi, x + 1, map, dams, noDams);
    }
    for (final g in goals) {
      out[tileKey(g)] = all || cell[(g.x - minX + 1) * h + (g.y - minY + 1)] & 2 != 0;
    }
    return out;
  }

  /// Marks the open tiles of a column from the one next to [y] in the direction
  /// [step] (the column's tiles are [base] plus their y); returns the y of the
  /// last one found, or [y]. Counts the goals found in [_reachFound].
  static int _extend(Uint32List cell, int tag, int base, int y, int step, TileMap map, Set<int> dams, bool noDams, int x) {
    var found = 0;
    var yy = y + step;
    while (_open(cell, base + yy, tag, map, dams, noDams, x, yy)) {
      final c = cell[base + yy];
      found += (c >> 2) & 1;
      cell[base + yy] = (c & ~8) | 2;
      yy += step;
    }
    _reachFound += found;
    return yy - step;
  }

  /// Looks along the tiles from [lo] to [hi] of the column at [nbase] (x: [nx])
  /// for stretches of open tiles, and adds the first tile of each as a seed.
  static void _seed(Uint32List cell, int tag, int nbase, int lo, int hi, int nx, TileMap map, Set<int> dams, bool noDams) {
    var inStretch = false;
    for (var ny = lo; ny <= hi; ny++) {
      if (_open(cell, nbase + ny, tag, map, dams, noDams, nx, ny)) {
        if (!inStretch) {
          inStretch = true;
          var n = _reachSeeds, xs = _reachSeedsX, ys = _reachSeedsY;
          if (n == xs.length) {
            xs = _reachSeedsX = Int32List(n * 2)..setRange(0, n, xs);
            ys = _reachSeedsY = Int32List(n * 2)..setRange(0, n, ys);
          }
          xs[n] = nx;
          ys[n++] = ny;
          _reachSeeds = n;
        }
      } else {
        inStretch = false;
      }
    }
  }

  /// Whether the tile ([x], [y]) at [at] in [cell] is walkable (or a dam) and
  /// not found yet; asks the map once per tile and notes the answer.
  @pragma('vm:prefer-inline')
  static bool _open(Uint32List cell, int at, int tag, TileMap map, Set<int> dams, bool noDams, int x, int y) {
    final d = cell[at] ^ tag;
    final state = d < 16 ? d : 0;
    if (state & 3 != 0) return false;
    if (state & 8 != 0) return true;
    if (map.isWalkableAt(x, y) || !noDams && dams.contains((x + 16384) * 32768 + (y + 16384))) {
      cell[at] = tag | state | 8;
      return true;
    }
    cell[at] = tag | state | 1;
    return false;
  }

  // Work areas of [landReachable]: see there.
  static Uint32List _reachCell = Uint32List(0);
  static Int32List _reachSeedsX = Int32List(1024), _reachSeedsY = Int32List(1024);
  static int _reachRuns = 0, _reachSeeds = 0, _reachFound = 0;

  /// Steps by land (walkable tiles and dams, buildings left out) from every
  /// tile within [radius] of [goal] to it, by tile key; at most
  /// [landReachTiles] tiles.
  ///
  /// The search is a breadth-first flood fill in the order east, west, south,
  /// north, stopping once [landReachTiles] tiles are known (the tile that
  /// crosses the limit is finished, so up to three more can follow). It runs on
  /// arrays over the square around [goal] instead of a hash map, and asks the
  /// map about a tile once; the answer is the same as the map-based search gave,
  /// tile for tile.
  static LandField landDistances(GameState state, Position goal, int radius) {
    Set<int>? dams;
    for (final b in state.buildings) {
      if (b.type == BuildingType.dam) (dams ??= <int>{}).add(tileKey(b.position));
    }
    return landDistancesOn(state.map, dams, goal, radius);
  }

  /// [landDistances] on [map] with [dams] (their tile keys).
  static LandField landDistancesOn(TileMap map, Set<int>? dams, Position goal, int radius) =>
      _search(map, dams, goal, radius);

  LandField._(this._gx, this._gy, this._minX, this._minY, this._w, this._h, this._dist);

  static const int _none = 0xFFFF;

  final int _gx, _gy;

  /// The box around the found tiles, relative to the goal: its corner and size.
  final int _minX, _minY, _w, _h;

  /// Steps per place in the box ([_none]: not in the field). A search finds at
  /// most [landReachTiles] + 3 tiles, so the steps fit in 16 bits.
  final Uint16List _dist;

  // Work areas that every search reuses (a search is never started from inside
  // another one): per tile of the square around the goal, the number of the
  // search in the upper bits and what is known in the lower two (1: not walkable,
  // 2: found), and the steps of the tiles found.
  static Uint32List _cell = Uint32List(0);
  static Uint16List _steps = Uint16List(0);
  static final Int32List _queue = Int32List(landReachTiles + 4);
  // The coordinates (relative to the goal) of the tiles in [_queue], so that
  // they need not be worked out from a tile's place.
  static final Int32List _queueX = Int32List(landReachTiles + 4), _queueY = Int32List(landReachTiles + 4);
  static int _runs = 0;

  static LandField _search(TileMap map, Set<int>? dams, Position goal, int radius) {
    // A negative radius admits no neighbour either: the goal alone.
    final r = radius < 0 ? 0 : radius;
    final w = 2 * r + 1;
    if (_cell.length < w * w) {
      _cell = Uint32List(w * w);
      _steps = Uint16List(w * w);
      _runs = 0;
    }
    final run = ++_runs;
    final tag = run << 2;
    final cell = _cell, steps = _steps, queue = _queue, rx = _queueX, ry = _queueY;
    final gx = goal.x, gy = goal.y;
    const cap = landReachTiles;
    final start = r * w + r;
    cell[start] = tag | 2;
    steps[start] = 0;
    queue[0] = start;
    rx[0] = 0;
    ry[0] = 0;
    var n = 1, head = 0;
    var minX = 0, maxX = 0, minY = 0, maxY = 0;
    final hasDams = dams != null && dams.isNotEmpty;
    while (head < n && n < cap) {
      final pi = queue[head], px = rx[head], py = ry[head]; // relative to the goal
      head++;
      final d = steps[pi] + 1;
      // The four neighbours in the order east, west, south, north, written out
      // (see [landReachable]); one outside the diamond, found, or known
      // not to be walkable is passed by.
      var ax = 0, ay = 0;
      ax = px + 1;
      ay = py;
      if (ax.abs() + ay.abs() <= r) {
        final qi = pi + 1;
        if ((cell[qi] >> 2) != run) {
          final qx = gx + ax, qy = gy + ay;
          if (map.isWalkableAt(qx, qy) || hasDams && dams.contains((qx + 16384) * 32768 + (qy + 16384))) {
            cell[qi] = tag | 2;
            steps[qi] = d;
            queue[n] = qi;
            rx[n] = ax;
            ry[n++] = ay;
            if (ax < minX) {
              minX = ax;
            } else if (ax > maxX) {
              maxX = ax;
            }
            if (ay < minY) {
              minY = ay;
            } else if (ay > maxY) {
              maxY = ay;
            }
          } else {
            cell[qi] = tag | 1;
          }
        }
      }
      ax = px - 1;
      ay = py;
      if (ax.abs() + ay.abs() <= r) {
        final qi = pi - 1;
        if ((cell[qi] >> 2) != run) {
          final qx = gx + ax, qy = gy + ay;
          if (map.isWalkableAt(qx, qy) || hasDams && dams.contains((qx + 16384) * 32768 + (qy + 16384))) {
            cell[qi] = tag | 2;
            steps[qi] = d;
            queue[n] = qi;
            rx[n] = ax;
            ry[n++] = ay;
            if (ax < minX) {
              minX = ax;
            } else if (ax > maxX) {
              maxX = ax;
            }
            if (ay < minY) {
              minY = ay;
            } else if (ay > maxY) {
              maxY = ay;
            }
          } else {
            cell[qi] = tag | 1;
          }
        }
      }
      ax = px;
      ay = py + 1;
      if (ax.abs() + ay.abs() <= r) {
        final qi = pi + w;
        if ((cell[qi] >> 2) != run) {
          final qx = gx + ax, qy = gy + ay;
          if (map.isWalkableAt(qx, qy) || hasDams && dams.contains((qx + 16384) * 32768 + (qy + 16384))) {
            cell[qi] = tag | 2;
            steps[qi] = d;
            queue[n] = qi;
            rx[n] = ax;
            ry[n++] = ay;
            if (ax < minX) {
              minX = ax;
            } else if (ax > maxX) {
              maxX = ax;
            }
            if (ay < minY) {
              minY = ay;
            } else if (ay > maxY) {
              maxY = ay;
            }
          } else {
            cell[qi] = tag | 1;
          }
        }
      }
      ax = px;
      ay = py - 1;
      if (ax.abs() + ay.abs() <= r) {
        final qi = pi - w;
        if ((cell[qi] >> 2) != run) {
          final qx = gx + ax, qy = gy + ay;
          if (map.isWalkableAt(qx, qy) || hasDams && dams.contains((qx + 16384) * 32768 + (qy + 16384))) {
            cell[qi] = tag | 2;
            steps[qi] = d;
            queue[n] = qi;
            rx[n] = ax;
            ry[n++] = ay;
            if (ax < minX) {
              minX = ax;
            } else if (ax > maxX) {
              maxX = ax;
            }
            if (ay < minY) {
              minY = ay;
            } else if (ay > maxY) {
              maxY = ay;
            }
          } else {
            cell[qi] = tag | 1;
          }
        }
      }
    }
    final bw = maxX - minX + 1, bh = maxY - minY + 1;
    final dist = Uint16List(bw * bh)..fillRange(0, bw * bh, _none);
    for (var i = 0; i < n; i++) {
      dist[(ry[i] - minY) * bw + (rx[i] - minX)] = steps[queue[i]];
    }
    return LandField._(gx, gy, minX, minY, bw, bh, dist);
  }

  /// The steps from the tile with this key to the goal, null if it is not in the field.
  int? operator [](int key) {
    if (key < 0) return null;
    final kx = key ~/ 32768;
    final bx = kx - 16384 - _gx - _minX, by = key - kx * 32768 - 16384 - _gy - _minY;
    if (bx < 0 || by < 0 || bx >= _w || by >= _h) return null;
    final v = _dist[by * _w + bx];
    return v == _none ? null : v;
  }

  bool containsKey(int key) => this[key] != null;
}
