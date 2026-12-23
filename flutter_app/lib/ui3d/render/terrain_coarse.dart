import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:game_core/game_core.dart';

import '../camera/iso_camera.dart';
import '../theme/ui3d_theme.dart';
import 'terrain_chunk.dart';
import 'terrain_field.dart';
import 'terrain_layer_painter.dart' show RepaintTick;

/// Whose land a tile is, painted into the ground where the map is too far out to draw the borders as lines.
class CoarseLand {
  const CoarseLand({required this.ownerAt, required this.colorOf, required this.stamp, this.fill = true});

  /// Whether the whole land is tinted (else only its borders), as the switch of the borders says.
  final bool fill;

  final String? Function(int x, int y) ownerAt;

  /// The colour (ARGB) of the land of a player.
  final int Function(String owner) colorOf;

  /// Equal as long as the land and its colours are the same.
  final Object stamp;
}

/// The same map seen from far out: the same projection, the same ground colours (meadows, forest, rock and snow, water by its depth,
/// beaches, the light on the slopes) and the same land of the owners, with fewer points: no trees, stones or waves. Land is drawn in
/// squares of 16 x 16 cells; a cell is one tile, or 2, 4, 8 ... tiles on a side when a tile is no more than a few pixels wide, so that
/// what the screen costs does not grow with the size of the world. It is not a picture of the world laid over the map: it is how the
/// map itself is drawn there.
class TerrainCoarse {
  TerrainCoarse({this.buildBudget = const Duration(milliseconds: 8)});

  /// Cells on a side of a square that is drawn at once.
  static const int cells = 16;

  /// The least width of a cell on the screen, in logical pixels.
  static const double minCellWidth = 6;

  /// Most tiles on a side of a cell (a world far larger than the engine holds would need more).
  static const int maxCell = 64;

  static const int _kept = 1200;

  /// Most time spent making squares in full in one frame; the rest follows in the next frames. A square that is not there at all is
  /// made at once in a quick form (one tile a cell, flat) and in full later.
  final Duration buildBudget;

  final Map<(int, int, int), _Square> _squares = {};
  int _frame = 0;

  /// Squares on the screen that are only quick or out of date after the last paint.
  int pending = 0;

  /// Squares made since the renderer exists (for tests).
  int built = 0;

  /// The tiles on a side of a cell at [zoom]: the smallest power of two whose cell is [minCellWidth] pixels wide or more.
  static int cellFor(double zoom) {
    var s = 1;
    while (s < maxCell && 2 * IsoProjection.halfW * zoom * s < minCellWidth) {
      s *= 2;
    }
    return s;
  }

  /// Draws the squares of the land on the screen. The canvas must already be in base pixels. [mapStamp] changes when the map may
  /// have changed, [seenStamp] when what has been explored has.
  void paint(
    Canvas canvas,
    IsoCamera camera, {
    required TileLookup tileAt,
    SeenLookup? seen,
    required Object mapStamp,
    int seenStamp = 0,
    CoarseLand? land,
  }) {
    _frame++;
    final watch = Stopwatch()..start();
    final s = cellFor(camera.zoom);
    final span = cells * s;
    final tiles = camera.visibleTiles(maxZ: TerrainField.maxHeight, above: 10);
    final view = camera.visibleBase;
    final keys = <(int, int)>[];
    for (var cy = (tiles.minY / span).floor() - 1; cy <= (tiles.maxY / span).floor(); cy++) {
      for (var cx = (tiles.minX / span).floor() - 1; cx <= (tiles.maxX / span).floor(); cx++) {
        if (_bounds(s, cx, cy).overlaps(view)) keys.add((cx, cy));
      }
    }
    keys.sort((a, b) {
      final d = (a.$1 + a.$2).compareTo(b.$1 + b.$2);
      return d != 0 ? d : a.$1.compareTo(b.$1);
    });
    final stamp = (identityHashCode(mapStamp), seenStamp, land?.stamp);
    final paint = Paint();
    pending = 0;
    var made = 0;
    for (final (cx, cy) in keys) {
      final key = (s, cx, cy);
      var square = _squares[key];
      if (square == null || square.quick || square.stamp != stamp) {
        if (made == 0 || watch.elapsed < buildBudget) {
          square?.dispose();
          square = _squares[key] = _Square(stamp, _build(s, cx, cy, tileAt, seen, land));
          made++;
          built++;
        } else {
          pending++;
          square ??= _squares[key] = _Square(stamp, _quick(s, cx, cy, tileAt, seen, land), quick: true);
        }
      }
      square.used = _frame;
      canvas.drawVertices(square.vertices, ui.BlendMode.dst, paint);
    }
    _evict();
  }

  /// Draws the tiles of the square of [cells] x [cells] tiles ([cx], [cy]) of the terrain's own chunks, one cell a tile: what stands in
  /// for a chunk of the near terrain that is not made yet (the same land, without its trees and stones). Makes it when [make] allows;
  /// false when there is nothing to draw.
  bool drawTiles(
    Canvas canvas,
    int cx,
    int cy, {
    required TileLookup tileAt,
    SeenLookup? seen,
    required Object mapStamp,
    int seenStamp = 0,
    CoarseLand? land,
    bool make = true,
  }) {
    final key = (1, cx, cy);
    final stamp = (identityHashCode(mapStamp), seenStamp, land?.stamp);
    var square = _squares[key];
    if (square == null || square.quick || square.stamp != stamp) {
      if (make) {
        square?.dispose();
        square = _squares[key] = _Square(stamp, _build(1, cx, cy, tileAt, seen, land));
        built++;
      } else if (square == null) {
        return false;
      }
    }
    square.used = _frame;
    canvas.drawVertices(square.vertices, ui.BlendMode.dst, Paint());
    return true;
  }

  void clear() {
    for (final s in _squares.values) {
      s.dispose();
    }
    _squares.clear();
  }

  void _evict() {
    if (_squares.length <= _kept) return;
    final old = _squares.entries.where((e) => e.value.used != _frame).toList()..sort((a, b) => a.value.used.compareTo(b.value.used));
    for (final e in old.take(_squares.length - _kept)) {
      e.value.dispose();
      _squares.remove(e.key);
    }
  }

  /// Where the square lies, in base pixels.
  static Rect _bounds(int s, int cx, int cy) {
    final span = cells * s;
    final x0 = cx * span, y0 = cy * span;
    const hw = IsoProjection.halfW, hh = IsoProjection.halfH;
    return Rect.fromLTRB((x0 - y0 - span) * hw, (x0 + y0) * hh - TerrainChunk.topMargin, (x0 - y0 + span) * hw, (x0 + y0 + 2 * span) * hh);
  }

  /// A square in its quick form: every cell one flat colour of the tile in its middle (no heights, light or blending), with the land of
  /// its owner. Cheap enough to be there in the first frame it shows, in the same colours as the full one.
  ui.Vertices _quick(int s, int cx, int cy, TileLookup tileAt, SeenLookup? seen, CoarseLand? land) {
    final x0 = cx * cells * s, y0 = cy * cells * s;
    final mesh = _Mesh();
    for (var j = 0; j < cells; j++) {
      for (var i = 0; i < cells; i++) {
        final mx = x0 + i * s + s ~/ 2, my = y0 + j * s + s ~/ 2;
        final water = tileAt(mx, my).type == TileType.water;
        // (most water on the screen is open sea, so that is the colour of the quick form: deeper water, as the full one shows it)
        var c = water ? ColorMath.argb(Ui3dTheme.waterDeep) : _ground(tileAt, mx, my);
        if (seen != null && !seen(mx, my)) {
          c = ColorMath.fog(c, 0);
        } else if (land != null && land.fill) {
          final owner = land.ownerAt(mx, my);
          if (owner != null) c = ColorMath.mix(c, land.colorOf(owner), water ? _tintWater : _tint);
        }
        mesh.cell(
          [for (final (ci, cj) in [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]) IsoProjection.toBase((x0 + ci * s).toDouble(), (y0 + cj * s).toDouble())],
          [c, c, c, c],
        );
      }
    }
    return mesh.vertices();
  }

  /// How strongly the land of an owner is tinted (the tint of the whole land close up is as strong), and its border.
  static const double _tint = 0.17, _tintWater = 0.09;

  /// The strength of the border cells: as strong as the lines close up where a cell is a tile, lighter the more tiles a cell stands for
  /// (a border cell is then far wider than a line, and the whole land would turn into its borders).
  static double borderTint(int s) => s == 1 ? 0.55 : (s == 2 ? 0.42 : 0.28);

  static const int _canopy = 0xFF2F5A27, _foam = 0xFF9AD6DF;

  /// The colour of the ground of a land tile, seen from above (a forest darker than its floor by its trees), without light.
  static int _ground(TileLookup tileAt, int x, int y) {
    final t = tileAt(x, y);
    final n = PlaceNoise.unit(x, y, 3);
    switch (t.type) {
      case TileType.water:
        return ColorMath.argb(Ui3dTheme.sand);
      case TileType.grass:
        final patch = 0.55 * PlaceNoise.unit((x / 3).floor(), (y / 3).floor(), 5) +
            0.45 * PlaceNoise.unit(((x + 1) / 2).floor(), (y / 2).floor(), 6);
        return ColorMath.shade(
            ColorMath.mix(ColorMath.argb(Ui3dTheme.grass), ColorMath.argb(Ui3dTheme.grassDry), n * n * 0.8), 0.93 + 0.14 * patch);
      case TileType.forest:
        final floor = ColorMath.mix(ColorMath.argb(Ui3dTheme.forestFloor), ColorMath.argb(Ui3dTheme.grass), n * 0.25);
        return ColorMath.mix(floor, _canopy, 0.55);
      case TileType.mountain:
        final base = ColorMath.mix(ColorMath.argb(Ui3dTheme.rock), ColorMath.argb(Ui3dTheme.rockDark), n);
        final h = TerrainField(tileAt).tileHeight(x, y);
        return h > 1.2 ? ColorMath.mix(base, ColorMath.argb(Ui3dTheme.snow), ((h - 1.2) / 0.25).clamp(0, 0.85)) : base;
    }
  }

  /// The colour of a water tile: deeper the more water lies round it, looked at [step] tiles apart.
  static int _water(TileLookup tileAt, int x, int y, int step) {
    var water = 0, all = 0;
    for (var dy = -2; dy <= 2; dy += step == 1 ? 1 : 2) {
      for (var dx = -2; dx <= 2; dx += step == 1 ? 1 : 2) {
        all++;
        if (tileAt(x + dx * step, y + dy * step).type == TileType.water) water++;
      }
    }
    final t = ((water / all - 0.45) / 0.55).clamp(0.0, 1.0);
    return ColorMath.mix(ColorMath.argb(Ui3dTheme.waterShallow), ColorMath.argb(Ui3dTheme.waterDeep), t * t * (3 - 2 * t));
  }

  /// The mesh of one square: for each cell four points (their colours from the tiles round them, so that the land runs into one
  /// another as it does close up) and two triangles.
  ui.Vertices _build(int s, int cx, int cy, TileLookup mapAt, SeenLookup? seen, CoarseLand? land) {
    final x0 = cx * cells * s, y0 = cy * cells * s;
    // One cell a tile: the tiles are read once into a grid (with room for the corners, the water depth and the slopes round it).
    var tileAt = mapAt;
    if (s == 1) {
      const border = 6, n = cells + 2 * border;
      final grid = List<Tile>.generate(n * n, (i) => mapAt(x0 - border + i % n, y0 - border + i ~/ n), growable: false);
      tileAt = (x, y) {
        final lx = x - x0 + border, ly = y - y0 + border;
        return lx >= 0 && ly >= 0 && lx < n && ly < n ? grid[ly * n + lx] : mapAt(x, y);
      };
    }
    final field = TerrainField(tileAt);
    // How far the tiles round a corner that give it its colour lie from it.
    final d = math.max(1, s ~/ 4);
    final around = [(-d, -d), (d - 1, -d), (-d, d - 1), (d - 1, d - 1)];

    const points = cells + 3; // the corners -1 .. cells + 1
    final heights = Float64List(points * points);
    final tileHeights = <int, double>{};
    double tileHeight(int x, int y) => tileHeights[(y - y0 + 8) * 1024 + (x - x0 + 8)] ??= field.tileHeight(x, y);
    for (var j = 0; j < points; j++) {
      for (var i = 0; i < points; i++) {
        final px = x0 + (i - 1) * s, py = y0 + (j - 1) * s;
        var sum = 0.0, water = false;
        for (final (dx, dy) in around) {
          final type = tileAt(px + dx, py + dy).type;
          if (type == TileType.water) {
            water = true;
            break;
          }
          sum += s == 1 ? tileHeight(px + dx, py + dy) : field.rawHeight(px + dx, py + dy);
        }
        heights[j * points + i] = water ? 0 : sum / 4;
      }
    }
    double height(int i, int j) => heights[(j + 1) * points + (i + 1)];
    double light(int i, int j) =>
        TerrainChunk.slopeLight((height(i + 1, j) - height(i - 1, j)) / (2 * s), (height(i, j + 1) - height(i, j - 1)) / (2 * s));

    // The colours of the corners, as land sees them and as water sees them (worked out when a cell asks).
    final landColors = <int, int>{}, waterColors = <int, int>{};
    int landCorner(int i, int j) => landColors[(j + 1) * points + i + 1] ??= () {
          final px = x0 + i * s, py = y0 + j * s;
          var r = 0, g = 0, b = 0, water = 0;
          for (final (dx, dy) in around) {
            if (tileAt(px + dx, py + dy).type == TileType.water) water++;
            final c = _ground(tileAt, px + dx, py + dy);
            r += (c >> 16) & 0xFF;
            g += (c >> 8) & 0xFF;
            b += c & 0xFF;
          }
          var c = 0xFF000000 | ((r ~/ 4) << 16) | ((g ~/ 4) << 8) | (b ~/ 4);
          if (water > 0) c = ColorMath.mix(c, ColorMath.argb(Ui3dTheme.sand), 0.6);
          return ColorMath.shade(c, light(i, j));
        }();
    int waterCorner(int i, int j) => waterColors[(j + 1) * points + i + 1] ??= () {
          final px = x0 + i * s, py = y0 + j * s;
          var land = false;
          var r = 0, g = 0, b = 0, count = 0;
          for (final (dx, dy) in around) {
            if (tileAt(px + dx, py + dy).type != TileType.water) {
              land = true;
              continue;
            }
            final c = _water(tileAt, px + dx, py + dy, d);
            r += (c >> 16) & 0xFF;
            g += (c >> 8) & 0xFF;
            b += c & 0xFF;
            count++;
          }
          if (count == 0) return ColorMath.argb(Ui3dTheme.waterShallow);
          final avg = 0xFF000000 | ((r ~/ count) << 16) | ((g ~/ count) << 8) | (b ~/ count);
          return land ? ColorMath.mix(avg, _foam, 0.35) : avg;
        }();

    // Whose land each cell is (with a ring round the square, for the borders), by the tile in its middle.
    final owners = land == null
        ? null
        : List<String?>.generate((cells + 2) * (cells + 2), (k) {
            final i = k % (cells + 2) - 1, j = k ~/ (cells + 2) - 1;
            return land.ownerAt(x0 + i * s + s ~/ 2, y0 + j * s + s ~/ 2);
          }, growable: false);

    bool isWater(int i, int j) {
      final x = x0 + i * s, y = y0 + j * s;
      if (s == 1) return tileAt(x, y).type == TileType.water;
      var water = 0;
      for (final (dx, dy) in [(s ~/ 2, s ~/ 2), (s ~/ 4, s ~/ 4), (3 * s ~/ 4, s ~/ 4), (s ~/ 4, 3 * s ~/ 4), (3 * s ~/ 4, 3 * s ~/ 4)]) {
        if (tileAt(x + dx, y + dy).type == TileType.water) water++;
      }
      return water >= 2;
    }

    final mesh = _Mesh();
    for (var j = 0; j < cells; j++) {
      for (var i = 0; i < cells; i++) {
        final water = isWater(i, j);
        final explored = seen == null || seen(x0 + i * s + s ~/ 2, y0 + j * s + s ~/ 2);
        var tint = 0.0, owner = 0;
        final name = owners?[(j + 1) * (cells + 2) + i + 1];
        if (name != null && explored) {
          final border = [(1, 0), (-1, 0), (0, 1), (0, -1)].any((n) {
            final other = owners![(j + 1 + n.$2) * (cells + 2) + i + 1 + n.$1];
            return other != null ? other != name : !isWater(i + n.$1, j + n.$2);
          });
          tint = border && !water ? borderTint(s) : (!land!.fill ? 0 : (water ? _tintWater : _tint));
          owner = land!.colorOf(name);
        }
        final corners = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)];
        mesh.cell(
          [for (final (ci, cj) in corners) IsoProjection.toBase((x0 + ci * s).toDouble(), (y0 + cj * s).toDouble(), water ? 0 : height(ci, cj))],
          [
            for (final (ci, cj) in corners)
              () {
                var c = water ? waterCorner(ci, cj) : landCorner(ci, cj);
                if (!explored) c = ColorMath.fog(c, 0);
                return tint > 0 ? ColorMath.mix(c, owner, tint) : c;
              }(),
          ],
        );
      }
    }
    return mesh.vertices();
  }
}

/// The points of one square, cell by cell: four points and two triangles each.
class _Mesh {
  final Float32List _positions = Float32List(TerrainCoarse.cells * TerrainCoarse.cells * 8);
  final Int32List _colors = Int32List(TerrainCoarse.cells * TerrainCoarse.cells * 4);
  final Uint16List _indices = Uint16List(TerrainCoarse.cells * TerrainCoarse.cells * 6);
  int _cells = 0;

  /// The next cell: its north, east, south and west corner in base pixels, and their colours.
  void cell(List<Offset> corners, List<int> colors) {
    final first = _cells * 4, q = _cells * 6;
    for (var k = 0; k < 4; k++) {
      _positions[2 * (first + k)] = corners[k].dx;
      _positions[2 * (first + k) + 1] = corners[k].dy;
      _colors[first + k] = colors[k];
    }
    _indices.setAll(q, [first, first + 1, first + 2, first, first + 2, first + 3]);
    _cells++;
  }

  ui.Vertices vertices() => ui.Vertices.raw(ui.VertexMode.triangles, _positions, colors: _colors, indices: _indices);
}

class _Square {
  _Square(this.stamp, this.vertices, {this.quick = false});

  final Object stamp;
  final ui.Vertices vertices;

  /// Made in the quick form: to be made in full when there is time.
  final bool quick;
  int used = 0;

  void dispose() => vertices.dispose();
}

/// Paints the land of the far levels of one camera (the same layer as the near terrain, with fewer points).
class TerrainCoarsePainter extends CustomPainter {
  TerrainCoarsePainter({
    required this.coarse,
    required this.camera,
    required this.tileAt,
    required this.seen,
    required this.mapStamp,
    required this.seenStamp,
    required this.land,
    required this.tick,
    required this.onError,
  }) : super(repaint: tick);

  final TerrainCoarse coarse;
  final IsoCamera camera;
  final TileLookup tileAt;
  final SeenLookup? seen;
  final Object mapStamp;
  final int seenStamp;
  final CoarseLand? land;
  final RepaintTick tick;
  final void Function(Object error, StackTrace stack) onError;

  @override
  void paint(Canvas canvas, Size size) {
    try {
      canvas.drawRect(Offset.zero & size, Paint()..color = Ui3dTheme.background);
      canvas.save();
      canvas.clipRect(Offset.zero & size);
      final cam = camera.copy()..viewport = size;
      canvas.translate(size.width / 2, size.height / 2);
      canvas.scale(cam.zoom);
      final c = cam.centerBase;
      canvas.translate(-c.dx, -c.dy);
      coarse.paint(canvas, cam, tileAt: tileAt, seen: seen, mapStamp: mapStamp, seenStamp: seenStamp, land: land);
      canvas.restore();
      if (coarse.pending > 0) tick.requestFrame();
    } catch (e, s) {
      onError(e, s);
    }
  }

  @override
  bool shouldRepaint(covariant TerrainCoarsePainter old) =>
      old.camera.centerX != camera.centerX ||
      old.camera.centerY != camera.centerY ||
      old.camera.zoom != camera.zoom ||
      old.camera.viewport != camera.viewport ||
      !identical(old.mapStamp, mapStamp) ||
      old.seenStamp != seenStamp ||
      old.land?.stamp != land?.stamp;
}
