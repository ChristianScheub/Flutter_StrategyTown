import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' show Canvas, Color, Offset, Paint, PaintingStyle, Path, Rect;

import 'package:game_core/game_core.dart';

import '../camera/iso_camera.dart';
import '../theme/ui3d_theme.dart';
import 'resource_look.dart';
import 'terrain_field.dart';

/// Tells whether the player has seen a tile; null: everything is seen.
typedef SeenLookup = bool Function(int x, int y);

/// The terrain of 16 x 16 tiles, drawn once into a picture.
///
/// Every chunk also draws the row of tiles just in front of it on both
/// front sides (the "apron", terrain only). The chunk in front draws over
/// it, so the edges of two chunk images never leave a gap.
class TerrainChunk {
  TerrainChunk._();

  static const int size = 16;

  /// Margin above the chunk for peaks and trees, in base pixels.
  static const double topMargin = TerrainField.maxHeight * IsoProjection.heightPx + 26;
  static const double bottomMargin = 4;

  /// Tiles read around the chunk (corners, apron and water depth).
  static const int _border = 3;

  /// The chunk that holds tile (x, y).
  static (int, int) chunkOf(int x, int y) => (_floorDiv(x, size), _floorDiv(y, size));

  static int _floorDiv(int a, int b) => (a / b).floor();

  /// Where the chunk's picture lies, in base pixels.
  static Rect bounds(int cx, int cy) {
    final x0 = cx * size, y0 = cy * size;
    const hw = IsoProjection.halfW, hh = IsoProjection.halfH;
    final left = (x0 - y0 - size - 1) * hw;
    final right = (x0 - y0 + size + 1) * hw;
    final top = (x0 + y0) * hh - topMargin;
    final bottom = (x0 + y0 + 2 * size + 2) * hh + bottomMargin;
    return Rect.fromLTRB(left, top, right, bottom);
  }

  /// A number that changes whenever anything the chunk shows changes.
  static int signature(int cx, int cy, TileLookup tileAt, SeenLookup? seen) {
    final x0 = cx * size - _border, y0 = cy * size - _border;
    const n = size + 2 * _border + 1;
    var h = 17;
    for (var y = y0; y < y0 + n; y++) {
      for (var x = x0; x < x0 + n; x++) {
        final t = tileAt(x, y);
        var code = t.type.index | ((t.resourceType?.index ?? 7) << 2) | ((t.hasBuilding ? 1 : 0) << 5);
        // How much is left shows too (a harvested tile looks emptier).
        code |= ResourceLook.stage(t) << 7;
        if (seen != null && seen(x, y)) code |= 1 << 6;
        h = (h * 31 + code) & 0x3fffffff;
      }
    }
    return h;
  }

  /// Brightness of ground rising by [gx] per tile towards +x and [gy] towards +y (1: as bright as flat ground), as the terrain lights it.
  static double slopeLight(double gx, double gy) => _ChunkData.slopeLight(gx, gy);

  /// Draws the chunk into a picture whose (0, 0) is [bounds].topLeft.
  static ui.Picture record(int cx, int cy, TileLookup tileAt, SeenLookup? seen) {
    final data = _ChunkData(cx, cy, tileAt, seen);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final origin = bounds(cx, cy).topLeft;
    canvas.translate(-origin.dx, -origin.dy);
    _ChunkPainter(data, canvas).draw();
    return recorder.endRecording();
  }
}

/// Everything about the tiles of one chunk, read once.
class _ChunkData {
  final int cx, cy;
  final int x0, y0; // first tile of the chunk
  final int ox, oy; // first tile read
  static const int n = TerrainChunk.size + 2 * TerrainChunk._border + 1;
  final List<Tile> tiles;
  final Float64List height = Float64List(n * n);
  final Float64List seenTile = Float64List(n * n);
  final bool fog;

  _ChunkData(this.cx, this.cy, TileLookup tileAt, SeenLookup? seen)
      : x0 = cx * TerrainChunk.size,
        y0 = cy * TerrainChunk.size,
        ox = cx * TerrainChunk.size - TerrainChunk._border,
        oy = cy * TerrainChunk.size - TerrainChunk._border,
        fog = seen != null,
        tiles = List<Tile>.generate(
          n * n,
          (i) => tileAt(cx * TerrainChunk.size - TerrainChunk._border + i % n,
              cy * TerrainChunk.size - TerrainChunk._border + i ~/ n),
          growable: false,
        ) {
    // The same heights as TerrainField gives everywhere else (picking,
    // units), read from the tiles in hand where possible.
    final field = TerrainField((x, y) {
      final lx = x - ox, ly = y - oy;
      if (lx >= 0 && ly >= 0 && lx < n && ly < n) return tiles[ly * n + lx];
      return tileAt(x, y);
    });
    for (var i = 0; i < n * n; i++) {
      final x = ox + i % n, y = oy + i ~/ n;
      final inner = i % n > 0 && i ~/ n > 0 && i % n < n - 1 && i ~/ n < n - 1;
      height[i] = inner ? field.tileHeight(x, y) : 0;
      seenTile[i] = seen == null || seen(x, y) ? 1 : 0;
    }
  }

  int _i(int x, int y) => (y - oy) * n + (x - ox);

  Tile tile(int x, int y) => tiles[_i(x, y)];
  double tileHeight(int x, int y) => height[_i(x, y)];
  double seen(int x, int y) => seenTile[_i(x, y)];
  bool isWater(int x, int y) => tiles[_i(x, y)].type == TileType.water;

  // Corners are shared by four tiles: work each out once.
  final Float64List _cornerH = Float64List(n * n)..fillRange(0, n * n, double.nan);
  final Int32List _landC = Int32List(n * n);
  final Int32List _waterC = Int32List(n * n);

  double cornerHeight(int cx, int cy) {
    final i = _i(cx, cy);
    final cached = _cornerH[i];
    if (!cached.isNaN) return cached;
    return _cornerH[i] = _cornerHeight(cx, cy);
  }

  double _cornerHeight(int cx, int cy) {
    var sum = 0.0;
    for (var dy = -1; dy <= 0; dy++) {
      for (var dx = -1; dx <= 0; dx++) {
        if (isWater(cx + dx, cy + dy)) return 0;
        sum += tileHeight(cx + dx, cy + dy);
      }
    }
    return sum / 4;
  }

  final Float64List _cornerLight = Float64List(n * n)..fillRange(0, n * n, double.nan);

  /// How brightly the ground at a corner is lit, from the slope around it
  /// (the corners next to it), so light changes smoothly across tiles
  /// instead of jumping from triangle to triangle.
  double cornerLight(int cx, int cy) {
    final i = _i(cx, cy);
    final cached = _cornerLight[i];
    if (!cached.isNaN) return cached;
    final gx = (cornerHeight(cx + 1, cy) - cornerHeight(cx - 1, cy)) / 2;
    final gy = (cornerHeight(cx, cy + 1) - cornerHeight(cx, cy - 1)) / 2;
    return _cornerLight[i] = slopeLight(gx, gy);
  }

  /// Brightness of ground rising by [gx] per tile towards +x and [gy]
  /// towards +y (1: as bright as flat ground).
  static double slopeLight(double gx, double gy) {
    const z = _ChunkPainter.zScale;
    final nx = -gx * z, ny = -gy * z;
    final len = math.sqrt(nx * nx + ny * ny + 1);
    final l = Ui3dTheme.light;
    final dot = (nx * l.x + ny * l.y + l.z) / len;
    return ((Ui3dTheme.ambient + Ui3dTheme.diffuse * math.max(0, dot)) / Ui3dTheme.flatBrightness).clamp(0.6, 1.25);
  }

  /// How much of a corner is explored, from the four tiles around it and,
  /// more weakly, the ring of twelve behind them: the edge of the explored
  /// area fades over about two tiles instead of one.
  double cornerSeen(int cx, int cy) {
    final i = _i(cx, cy);
    final cached = _cornerS[i];
    if (!cached.isNaN) return cached;
    if (!fog) return _cornerS[i] = 1;
    var sum = 0.0, weight = 0.0;
    for (var dy = -2; dy <= 1; dy++) {
      final ly = cy + dy - oy;
      if (ly < 0 || ly >= n) continue;
      final wy = dy == -2 || dy == 1 ? 1.0 : 3.0;
      for (var dx = -2; dx <= 1; dx++) {
        final lx = cx + dx - ox;
        if (lx < 0 || lx >= n) continue;
        final w = wy * (dx == -2 || dx == 1 ? 1.0 : 3.0);
        sum += seenTile[ly * n + lx] * w;
        weight += w;
      }
    }
    // Only along the edge: a little fixed noise, so the edge of a square of
    // sight wanders like a cloud bank instead of running straight. Then
    // eased, so the explored side stays clear and the dark side settles.
    var s = sum / weight;
    if (s > 0 && s < 1) {
      final wobble = 0.65 * PlaceNoise.unit(cx ~/ 3, cy ~/ 3, 47) + 0.35 * PlaceNoise.unit(cx, cy, 48) - 0.5;
      s = (s + wobble * 1.6 * s * (1 - s)).clamp(0.0, 1.0);
    }
    return _cornerS[i] = s * s * (3 - 2 * s);
  }

  final Float64List _cornerS = Float64List(n * n)..fillRange(0, n * n, double.nan);

  /// Fraction of water around a water tile: 1 is open sea.
  double depth(int x, int y) {
    var water = 0;
    for (var dy = -2; dy <= 2; dy++) {
      for (var dx = -2; dx <= 2; dx++) {
        if (isWater(x + dx, y + dy)) water++;
      }
    }
    return water / 25;
  }

  /// Colour of the ground of a land tile (water counts as beach).
  int landColor(int x, int y) {
    final t = tile(x, y);
    final n = PlaceNoise.unit(x, y, 3);
    switch (t.type) {
      case TileType.water:
        return ColorMath.argb(Ui3dTheme.sand);
      case TileType.grass:
        // Meadows: patches a few tiles wide are a little lighter or darker,
        // so open land is not one flat green.
        final patch = 0.55 * PlaceNoise.unit((x / 3).floor(), (y / 3).floor(), 5) +
            0.45 * PlaceNoise.unit(((x + 1) / 2).floor(), (y / 2).floor(), 6);
        return ColorMath.shade(
            ColorMath.mix(ColorMath.argb(Ui3dTheme.grass), ColorMath.argb(Ui3dTheme.grassDry), n * n * 0.8),
            0.93 + 0.14 * patch);
      case TileType.forest:
        return ColorMath.mix(ColorMath.argb(Ui3dTheme.forestFloor), ColorMath.argb(Ui3dTheme.grass), n * 0.25);
      case TileType.mountain:
        final base = ColorMath.mix(ColorMath.argb(Ui3dTheme.rock), ColorMath.argb(Ui3dTheme.rockDark), n);
        final h = tileHeight(x, y);
        return h > 1.2 ? ColorMath.mix(base, ColorMath.argb(Ui3dTheme.snow), ((h - 1.2) / 0.25).clamp(0, 0.85)) : base;
    }
  }

  int waterColor(int x, int y) {
    final d = depth(x, y);
    final t = ((d - 0.45) / 0.55).clamp(0.0, 1.0);
    return ColorMath.mix(
        ColorMath.argb(Ui3dTheme.waterShallow), ColorMath.argb(Ui3dTheme.waterDeep), t * t * (3 - 2 * t));
  }

  /// Colour of a corner as land triangles use it.
  int landCorner(int cx, int cy) {
    final i = _i(cx, cy);
    final cached = _landC[i];
    if (cached != 0) return cached;
    return _landC[i] = _landCorner(cx, cy);
  }

  int _landCorner(int cx, int cy) {
    var r = 0, g = 0, b = 0, water = 0, rock = 0;
    for (var dy = -1; dy <= 0; dy++) {
      for (var dx = -1; dx <= 0; dx++) {
        final c = landColor(cx + dx, cy + dy);
        if (isWater(cx + dx, cy + dy)) water++;
        if (tile(cx + dx, cy + dy).type == TileType.mountain) rock++;
        r += (c >> 16) & 0xFF;
        g += (c >> 8) & 0xFF;
        b += c & 0xFF;
      }
    }
    var c = 0xFF000000 | ((r ~/ 4) << 16) | ((g ~/ 4) << 8) | (b ~/ 4);
    // A shore corner is beach; a corner with a mountain is stony.
    // (uneven, so a shore is not a drawn frame)
    if (water > 0) c = ColorMath.mix(c, ColorMath.argb(Ui3dTheme.sand), 0.35 + 0.35 * PlaceNoise.unit(cx, cy, 9));
    if (rock > 0 && rock < 4) c = ColorMath.mix(c, ColorMath.argb(Ui3dTheme.rock), 0.25);
    return c;
  }

  /// Colour of a corner as water triangles use it.
  int waterCorner(int cx, int cy) {
    final i = _i(cx, cy);
    final cached = _waterC[i];
    if (cached != 0) return cached;
    return _waterC[i] = _waterCorner(cx, cy);
  }

  int _waterCorner(int cx, int cy) {
    var land = false;
    var r = 0, g = 0, b = 0, count = 0;
    for (var dy = -1; dy <= 0; dy++) {
      for (var dx = -1; dx <= 0; dx++) {
        if (!isWater(cx + dx, cy + dy)) {
          land = true;
          continue;
        }
        final c = waterColor(cx + dx, cy + dy);
        r += (c >> 16) & 0xFF;
        g += (c >> 8) & 0xFF;
        b += c & 0xFF;
        count++;
      }
    }
    final avg = 0xFF000000 | ((r ~/ count) << 16) | ((g ~/ count) << 8) | (b ~/ count);
    return land ? ColorMath.mix(avg, 0xFF84A0A0, 0.45) : avg;
  }
}

/// Triangles with one colour each, drawn with one call.
class _Batch {
  final List<double> pos = [];
  final List<int> col = [];

  bool get isEmpty => pos.isEmpty;

  void tri(Offset a, Offset b, Offset c, int color) {
    pos
      ..add(a.dx)
      ..add(a.dy)
      ..add(b.dx)
      ..add(b.dy)
      ..add(c.dx)
      ..add(c.dy);
    col
      ..add(color)
      ..add(color)
      ..add(color);
  }

  void quad(Offset a, Offset b, Offset c, Offset d, int color) {
    tri(a, b, c, color);
    tri(a, c, d, color);
  }

  void rect(double l, double t, double w, double h, int color) =>
      quad(Offset(l, t), Offset(l + w, t), Offset(l + w, t + h), Offset(l, t + h), color);

  /// A filled ellipse as a fan of [segments] triangles.
  void ellipse(Offset c, double rx, double ry, int color, {int segments = 10}) {
    var prev = Offset(c.dx + rx, c.dy);
    for (var i = 1; i <= segments; i++) {
      final a = i / segments * 2 * math.pi;
      final next = Offset(c.dx + rx * math.cos(a), c.dy + ry * math.sin(a));
      tri(c, prev, next, color);
      prev = next;
    }
  }

  /// The outline of an ellipse, [w] wide.
  void ring(Offset c, double rx, double ry, double w, int color, {int segments = 14}) {
    Offset at(double a, double grow) => Offset(c.dx + (rx + grow) * math.cos(a), c.dy + (ry + grow) * math.sin(a));
    for (var i = 0; i < segments; i++) {
      final a0 = i / segments * 2 * math.pi, a1 = (i + 1) / segments * 2 * math.pi;
      quad(at(a0, -w / 2), at(a0, w / 2), at(a1, w / 2), at(a1, -w / 2), color);
    }
  }

  /// A straight line [w] wide.
  void line(Offset a, Offset b, double w, int color) {
    final d = b - a;
    final len = d.distance;
    if (len == 0) return;
    final n = Offset(-d.dy / len, d.dx / len) * (w / 2);
    quad(a + n, b + n, b - n, a - n, color);
  }

  void flush(Canvas canvas, Paint paint) {
    if (pos.isEmpty) return;
    final v = ui.Vertices.raw(ui.VertexMode.triangles, Float32List.fromList(pos), colors: Int32List.fromList(col));
    canvas.drawVertices(v, ui.BlendMode.dst, paint);
    v.dispose();
    pos.clear();
    col.clear();
  }
}

class _ChunkPainter {
  final _ChunkData d;
  final Canvas canvas;
  final Paint paint = Paint()..isAntiAlias = true;

  /// What stands on the tiles of the current diagonal.
  final _Batch things = _Batch();

  _ChunkPainter(this.d, this.canvas);

  static const int size = TerrainChunk.size;
  static const double zScale = 0.9;

  void draw() {
    // Back to front, one diagonal (x + y = const) at a time: first its
    // ground, then what stands on it; each of the two is one draw call.
    for (var diag = 0; diag <= 2 * size; diag++) {
      final positions = <double>[];
      final colors = <int>[];
      final onTop = <(int, int)>[];
      for (var lx = 0; lx <= size; lx++) {
        final ly = diag - lx;
        if (ly < 0 || ly > size) continue;
        final x = d.x0 + lx, y = d.y0 + ly;
        _tile(x, y, positions, colors);
        final apron = lx == size || ly == size;
        if (!apron) onTop.add((x, y));
      }
      if (positions.isNotEmpty) {
        final v = ui.Vertices.raw(
          ui.VertexMode.triangles,
          Float32List.fromList(positions),
          colors: Int32List.fromList(colors),
        );
        canvas.drawVertices(v, ui.BlendMode.dst, paint);
        v.dispose();
      }
      _grid(onTop);
      for (final (x, y) in onTop) {
        _decorate(x, y);
      }
      things.flush(canvas, paint);
    }
  }

  // Ground ------------------------------------------------------------------

  final Paint _gridPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.7
    ..color = const Color(0x17000000);

  /// A faint outline of each explored land tile (its north and west edges;
  /// the others come with the neighbours): tiles are easy to tell apart and
  /// to aim at, as on a board. One path for the whole diagonal.
  void _grid(List<(int, int)> tiles) {
    final path = Path();
    var any = false;
    Offset at(int cx, int cy) => IsoProjection.toBase(cx.toDouble(), cy.toDouble(), d.cornerHeight(cx, cy));
    for (final (x, y) in tiles) {
      if (d.isWater(x, y) || d.seen(x, y) < 1) continue;
      final n = at(x, y), e = at(x + 1, y), w = at(x, y + 1);
      path
        ..moveTo(w.dx, w.dy)
        ..lineTo(n.dx, n.dy)
        ..lineTo(e.dx, e.dy);
      any = true;
    }
    if (any) canvas.drawPath(path, _gridPaint);
  }

  void _tile(int x, int y, List<double> pos, List<int> col) {
    final water = d.isWater(x, y);
    final hc = water ? 0.0 : d.tileHeight(x, y);
    final hn = d.cornerHeight(x, y), he = d.cornerHeight(x + 1, y);
    final hs = d.cornerHeight(x + 1, y + 1), hw = d.cornerHeight(x, y + 1);
    // The centre's fog is the mean of its corners (each the mean of four
    // tiles), so the stepped edge of the explored area becomes a soft line.
    final seenC =
        (d.cornerSeen(x, y) + d.cornerSeen(x + 1, y) + d.cornerSeen(x + 1, y + 1) + d.cornerSeen(x, y + 1)) / 4;
    int fogged(int c, double s) => d.fog ? ColorMath.fog(c, s) : c;
    final cc = fogged(water ? d.waterColor(x, y) : d.landColor(x, y), seenC);
    int corner(int cx, int cy) => fogged(water ? d.waterCorner(cx, cy) : d.landCorner(cx, cy), d.cornerSeen(cx, cy));
    final cn = corner(x, y), ce = corner(x + 1, y), cs = corner(x + 1, y + 1), cw = corner(x, y + 1);

    // Land is lit per corner and blended across the triangles (smooth
    // shading); water stays flat.
    var ln = cn, le = ce, ls = cs, lw = cw, lc = cc;
    if (!water) {
      ln = ColorMath.shade(cn, d.cornerLight(x, y));
      le = ColorMath.shade(ce, d.cornerLight(x + 1, y));
      ls = ColorMath.shade(cs, d.cornerLight(x + 1, y + 1));
      lw = ColorMath.shade(cw, d.cornerLight(x, y + 1));
      // The centre leans with its own tile: a peak or a dip still shows.
      final gx = ((he + hs) - (hn + hw)) / 2, gy = ((hs + hw) - (hn + he)) / 2;
      lc = ColorMath.shade(cc, _ChunkData.slopeLight(gx, gy));
    }
    final c = (x + 0.5, y + 0.5, hc), n = (x + 0.0, y + 0.0, hn), e = (x + 1.0, y + 0.0, he);
    final s = (x + 1.0, y + 1.0, hs), w = (x + 0.0, y + 1.0, hw);
    // north, west, east, south: back to front
    _tri(pos, col, n, e, c, ln, le, lc);
    _tri(pos, col, w, n, c, lw, ln, lc);
    _tri(pos, col, e, s, c, le, ls, lc);
    _tri(pos, col, s, w, c, ls, lw, lc);
  }

  void _tri(List<double> pos, List<int> col, (double, double, double) a, (double, double, double) b,
      (double, double, double) c, int ca, int cb, int cc) {
    for (final (p, color) in [(a, ca), (b, cb), (c, cc)]) {
      final o = IsoProjection.toBase(p.$1, p.$2, p.$3);
      pos
        ..add(o.dx)
        ..add(o.dy);
      col.add(color);
    }
  }

  // Things on the ground -------------------------------------------------------

  double _surface(int x, int y, double u, double v) {
    final s = TileSurface(x, y, d.isWater(x, y) ? 0 : d.tileHeight(x, y), d.cornerHeight(x, y),
        d.cornerHeight(x + 1, y), d.cornerHeight(x + 1, y + 1), d.cornerHeight(x, y + 1));
    return s.heightAt(x + u, y + v);
  }

  Offset _at(int x, int y, double u, double v) => IsoProjection.toBase(x + u, y + v, _surface(x, y, u, v));

  /// Where two sides of a water tile that meet are land, the ground reaches
  /// round the corner: no hard diamonds, and coasts without sharp steps.
  void _banks(int x, int y) {
    for (var i = 0; i < 4; i++) {
      final cu = i == 1 || i == 2 ? 1 : 0, cv = i >= 2 ? 1 : 0;
      final du = cu == 0 ? 1 : -1, dv = cv == 0 ? 1 : -1;
      if (d.isWater(x - du, y) || d.isWater(x, y - dv)) continue;
      final r = PlaceNoise.unit(x + cu, y + cv, 61);
      Offset at(double a, double b) => _at(x, y, cu + du * a, cv + dv * b);
      final color = _c(d.landCorner(x + cu, y + cv), d.cornerSeen(x + cu, y + cv));
      final corner = at(0, 0);
      final one = at(0.5 + 0.2 * r, 0), two = at(0, 0.66 - 0.2 * r);
      final bend = at(0.12 + 0.12 * r, 0.24 - 0.12 * r);
      things.tri(corner, one, bend, color);
      things.tri(corner, bend, two, color);
    }
  }

  /// [argb] as the player sees it ([seen] 0: unexplored).
  int _c(int argb, double seen) => d.fog ? ColorMath.fog(argb, seen) : argb;

  void _decorate(int x, int y) {
    final t = d.tile(x, y);
    final seen = d.seen(x, y);
    if (t.hasBuilding) return; // the building stands here
    // Unknown land is only its shape and colour: trees and stones there
    // would be dark noise.
    if (seen == 0) return;
    final stage = ResourceLook.stage(t);
    switch (t.type) {
      case TileType.forest:
        // Three looks: wood to harvest (bright mixed wood with a log pile),
        // wild forest without wood (dark pines only), and cut forest (wood
        // was there and is gone: stumps).
        if (t.resourceType == ResourceType.wood) {
          _forest(x, y, seen, stage);
        } else {
          _forest(x, y, seen, 3, wild: true);
        }
      case TileType.grass:
        // A field or a quarry takes the tile (also once it is used up);
        // grass tufts only elsewhere.
        if (t.resourceType == null) _grass(x, y, seen);
      case TileType.mountain:
        _mountain(x, y, seen, bare: t.resourceType == null);
      case TileType.water:
        _banks(x, y);
    }
    if (stage == 0) {
      // Used up, but the tile keeps its kind and what can be built there:
      // an empty quarry pit or a stubble field, never plain grass.
      switch (t.resourceType) {
        case ResourceType.stone:
          _quarry(x, y, seen, 0, ColorMath.argb(Ui3dTheme.stone), ore: false);
        case ResourceType.iron:
          _quarry(x, y, seen, 0, 0xFF77706A, ore: true);
        case ResourceType.food when t.type != TileType.water:
          _field(x, y, seen, 0);
        default:
          break;
      }
      return;
    }
    switch (t.resourceType) {
      case ResourceType.stone:
        _quarry(x, y, seen, stage, ColorMath.argb(Ui3dTheme.stone), ore: false);
      case ResourceType.iron:
        _quarry(x, y, seen, stage, 0xFF77706A, ore: true);
      case ResourceType.food:
        if (t.type == TileType.water) {
          _fish(x, y, seen, stage);
        } else {
          _field(x, y, seen, stage);
        }
      case ResourceType.wood:
      case null:
        break;
    }
  }

  /// Trees by how much wood is left: a dense wood (3), thinned out (2), a
  /// few trees among stumps and a log pile (1), stumps and one tree where
  /// nothing is left to cut (0).
  void _forest(int x, int y, double seen, int stage, {bool wild = false}) {
    final r = PlaceNoise.randomFor(x, y, 21);
    final count = switch (stage) { 3 => 6 + r.nextInt(2), 2 => 4, 1 => 2, _ => 1 };
    final stumps = switch (stage) { 3 => 0, 2 => 1, 1 => 3, _ => 3 };
    // Places on a jittered grid, so trees do not pile up.
    final spots = <(double, double)>[
      for (var i = 0; i < 3; i++)
        for (var j = 0; j < 3; j++)
          (0.2 + i * 0.3 + (r.nextDouble() - 0.5) * 0.16, 0.2 + j * 0.3 + (r.nextDouble() - 0.5) * 0.16)
    ];
    for (var i = spots.length - 1; i > 0; i--) {
      final k = r.nextInt(i + 1);
      final tmp = spots[i];
      spots[i] = spots[k];
      spots[k] = tmp;
    }
    final items = <(double, double, int, double)>[]; // u, v, kind (0 pine, 1 leaf, 2 stump, 3 logs), size
    for (var i = 0; i < count && i < spots.length; i++) {
      // Wood to harvest is mostly leafy; a wild forest is dark pines only.
      final kind = wild ? 4 : (r.nextDouble() < 0.35 ? 0 : 1);
      items.add((spots[i].$1, spots[i].$2, kind, 0.8 + r.nextDouble() * 0.45));
    }
    for (var i = 0; i < stumps && count + i < spots.length; i++) {
      items.add((spots[count + i].$1, spots[count + i].$2, 2, 0.8 + r.nextDouble() * 0.4));
    }
    // A pile of cut logs in front of about every other tile, a little off
    // the same spot each time: wood can be harvested here, without a
    // pile on every tile marching across the wood in a grid.
    final pile = PlaceNoise.unit(x, y, 49);
    if (!wild && stage >= 1 && pile < 0.5) items.add((0.7 + 0.3 * pile, 0.85 - 0.3 * pile, 3, 1.0));
    // A forest floor under a standing forest: from afar the wood reads as
    // wood. Wild forest gets a darker, colder floor than wood to harvest.
    if (count >= 4) {
      things.ellipse(_at(x, y, 0.5, 0.5), IsoProjection.halfW * 0.7, IsoProjection.halfH * 0.7,
          ColorMath.withAlpha(_c(wild ? 0xFF14261C : 0xFF2C4420, seen), wild ? 0x70 : 0x40),
          segments: 12);
    }
    items.sort((a, b) => (a.$1 + a.$2).compareTo(b.$1 + b.$2));
    for (final (u, v, kind, size) in items) {
      final p = _at(x, y, u, v);
      switch (kind) {
        case 0:
          _pine(p, size, seen);
        case 1:
          _broadleaf(p, size, seen);
        case 2:
          _stump(p, size, seen);
        case 4:
          _pine(p, size * 1.08, seen, dark: true);
        default:
          _logs(p, seen);
      }
    }
  }

  void _stump(Offset p, double s, double seen) {
    final bark = _c(ColorMath.argb(Ui3dTheme.trunk), seen);
    things.ellipse(p + Offset(1.5 * s, 0.4), 2.6 * s, 1.1 * s, 0x33000000, segments: 8);
    things.quad(p + Offset(-2.2 * s, 0.3 * s), p + Offset(-1.3 * s, -2.4 * s), p + Offset(1.3 * s, -2.4 * s),
        p + Offset(2.2 * s, 0.3 * s), bark);
    things.ellipse(p + Offset(0, -2.4 * s), 1.4 * s, 0.7 * s, _c(0xFFA8865C, seen), segments: 8);
  }

  /// A small stack of cut logs: wood is being taken here.
  void _logs(Offset p, double seen) {
    final bark = _c(0xFF584029, seen), barkDark = _c(0xFF3C2B1B, seen);
    final cut = _c(0xFFA98B62, seen), ring = _c(0xFF7C613F, seen);
    things.ellipse(p + const Offset(2, 1.5), 10, 3.4, 0x33000000, segments: 8);
    for (final (dx, dy) in const [(-4.0, 0.0), (4.0, 0.0), (0.0, -4.2)]) {
      final c = p + Offset(dx, dy - 2.2);
      // A log lying across the view: a bar with its cut end facing us.
      things.quad(c + const Offset(0, -2.3), c + const Offset(8, -6.2), c + const Offset(8, -1.6),
          c + const Offset(0, 2.3), bark);
      things.line(c + const Offset(0.5, 1.2), c + const Offset(8, -2.6), 0.9, barkDark);
      things.ellipse(c, 2.4, 2.4, cut, segments: 10);
      things.ring(c, 1.2, 1.2, 0.5, ring, segments: 8);
    }
  }

  void _treeShadow(Offset p, double s) {
    things.ellipse(p + Offset(4 * s, 0.5), 5.5 * s, 2.25 * s, 0x40000000, segments: 6);
  }

  /// [dark]: a deep, cold green for wild forest that has no wood to take.
  void _pine(Offset p, double s, double seen, {bool dark = false}) {
    _treeShadow(p, s);
    things.rect(p.dx - 0.8 * s, p.dy - 4 * s, 1.6 * s, 4 * s, _c(ColorMath.argb(Ui3dTheme.trunk), seen));
    final shadeSide = dark ? 0xFF17291F : ColorMath.argb(Ui3dTheme.pine);
    final litSide = dark ? 0xFF29422F : ColorMath.argb(Ui3dTheme.pineLight);
    final dark0 = _c(shadeSide, seen), light = _c(litSide, seen);
    // Three tiers of drooping boughs, the shaded side hanging a little higher.
    for (var k = 0; k < 3; k++) {
      final base = p.dy - (3 + k * 3.9) * s;
      final top = Offset(p.dx, base - (8.2 - k * 0.7) * s);
      final half = (6 - k * 1.45) * s;
      final foot = Offset(p.dx, base - 0.4 * s);
      things.tri(top, Offset(p.dx - half, base + 1.1 * s), foot, light);
      things.tri(top, foot, Offset(p.dx + half, base + 0.3 * s), dark0);
    }
  }

  void _broadleaf(Offset p, double s, double seen) {
    _treeShadow(p, s);
    final bark = _c(ColorMath.argb(Ui3dTheme.trunk), seen);
    things.quad(p + Offset(-1.2 * s, 0), p + Offset(-0.6 * s, -7 * s), p + Offset(0.6 * s, -7 * s),
        p + Offset(1.2 * s, 0), bark);
    final c = p + Offset(0, -10.5 * s);
    final leaf = ColorMath.argb(Ui3dTheme.leaf), lit = ColorMath.argb(Ui3dTheme.leafLight);
    // A crown of several clumps of leaves, darker below and to the right,
    // lit from the upper left; no two trees quite alike.
    final turn = (p.dx * 0.37 + p.dy * 0.73) % 1.0;
    void clump(double dx, double dy, double radius, int color) =>
        things.ellipse(c + Offset(dx * s, dy * s), radius * s, radius * s * 0.86, _c(color, seen), segments: 6);
    clump(2.2, 1.4 + turn, 4.6, ColorMath.shade(leaf, 0.74));
    clump(-2.6, 0.6, 4.3, ColorMath.shade(leaf, 0.92));
    clump(0.4 + turn, -1.8, 5.0, leaf);
    clump(-1.8, -3.0 + turn, 3.1, lit);
  }

  void _grass(int x, int y, double seen) {
    final r = PlaceNoise.randomFor(x, y, 31);
    final tufts = r.nextInt(3);
    final green = _c(0xFF55682F, seen);
    for (var i = 0; i < tufts; i++) {
      final p = _at(x, y, 0.2 + r.nextDouble() * 0.6, 0.2 + r.nextDouble() * 0.6);
      things.line(p, p + const Offset(-1.2, -2.6), 0.8, green);
      things.line(p, p + const Offset(0, -3.2), 0.8, green);
      things.line(p, p + const Offset(1.2, -2.6), 0.8, green);
    }
    if (r.nextDouble() < 0.12) {
      final p = _at(x, y, 0.3 + r.nextDouble() * 0.4, 0.3 + r.nextDouble() * 0.4);
      things.ellipse(p + const Offset(0, -1), 1.1, 1.1, _c(r.nextBool() ? 0xFFC7B66A : 0xFFD2D0C4, seen), segments: 6);
    }
  }

  void _mountain(int x, int y, double seen, {required bool bare}) {
    final r = PlaceNoise.randomFor(x, y, 41);
    for (var i = 0; i < 2; i++) {
      final p = _at(x, y, 0.25 + r.nextDouble() * 0.5, 0.25 + r.nextDouble() * 0.5);
      things.line(p, p + Offset(3 + r.nextDouble() * 3, 1.5), 0.9, _c(0x55302A25, seen));
    }
    if (!bare) return; // a quarry takes the tile
    // A peak (sometimes two) with a lit and a shaded face and, up high, a
    // cap of snow: mountains read as mountains, not as grey ground.
    final h = d.tileHeight(x, y);
    final snow = h > 1.0;
    // A skirt of scree joins the foot of the peaks into one ridge.
    things.ellipse(_at(x, y, 0.48, 0.5) + const Offset(0, 2), 19, 8, _c(0x4A7F7769, seen), segments: 9);
    // Heights vary from tile to tile, so a range does not read as a row of
    // identical cones.
    final tall = 0.75 + r.nextDouble() * 0.55;
    if (r.nextDouble() < 0.45) {
      _peak(_at(x, y, 0.32, 0.36), 9 + r.nextDouble() * 3, (10 + 6 * h) * (0.8 + r.nextDouble() * 0.4), snow, seen, r);
    }
    _peak(_at(x, y, 0.55, 0.55), 12 + r.nextDouble() * 4, (14 + 10 * h) * tall, snow, seen, r);
    // A few boulders in front, so rocky land reads as rock.
    final n = r.nextInt(2);
    final rocks = [
      for (var i = 0; i < n; i++) (0.25 + r.nextDouble() * 0.5, 0.25 + r.nextDouble() * 0.5, 3.2 + r.nextDouble() * 2.6)
    ]..sort((a, b) => (a.$1 + a.$2).compareTo(b.$1 + b.$2));
    for (final (u, v, size) in rocks) {
      _rock(_at(x, y, u, v), size, ColorMath.argb(Ui3dTheme.rock), seen, r);
    }
  }

  /// Stone (or ore) to break: big angular blocks on a patch of gravel and
  /// rubble. The more has been taken, the fewer and smaller the blocks.
  void _quarry(int x, int y, double seen, int stage, int color, {required bool ore}) {
    final r = PlaceNoise.randomFor(x, y, 51);
    final gravel = _c(ColorMath.mix(color, 0xFF6E6457, 0.45), seen);
    final c = _at(x, y, 0.5, 0.5);
    things.ellipse(c + const Offset(0, 1), 17, 7.5, ColorMath.withAlpha(gravel, 0x99), segments: 12);
    final blocks = <(double, double, double)>[];
    final big = switch (stage) { 3 => 3, 2 => 2, 1 => 1, _ => 0 };
    const spots = [(0.42, 0.38), (0.62, 0.5), (0.36, 0.62), (0.58, 0.28), (0.3, 0.45)];
    for (var i = 0; i < big; i++) {
      final (u, v) = spots[i];
      final size = (stage == 1 ? 3.6 : 5.0) + r.nextDouble() * (stage == 3 ? 2.6 : 1.4);
      blocks.add((u + (r.nextDouble() - 0.5) * 0.06, v + (r.nextDouble() - 0.5) * 0.06, size));
    }
    for (var i = 0; i < 3 + (3 - stage); i++) {
      blocks.add((0.25 + r.nextDouble() * 0.5, 0.3 + r.nextDouble() * 0.45, 1.2 + r.nextDouble() * 1.2));
    }
    if (stage == 0) {
      // An empty pit: a darker hollow with a rim of spoil, and a stake
      // with a marker cloth so the site can be told from bare ground.
      things.ellipse(
          c + const Offset(0, 1), 10, 4.4, _c(ColorMath.shade(ColorMath.mix(color, 0xFF6E6457, 0.45), 0.62), seen),
          segments: 12);
      final stake = _at(x, y, 0.7, 0.32);
      things.line(stake, stake + const Offset(0, -9), 1.1, _c(0xFF6B4F2C, seen));
      things.tri(stake + const Offset(0, -9), stake + const Offset(4.5, -7.6), stake + const Offset(0, -6.2),
          _c(ore ? 0xFFB0704A : 0xFFC4BEB0, seen));
    }
    blocks.sort((a, b) => (a.$1 + a.$2).compareTo(b.$1 + b.$2));
    for (final (u, v, size) in blocks) {
      _rock(_at(x, y, u, v), size, color, seen, r, ore: ore && size > 3);
    }
  }

  /// A mountain seen from the front, in one of three shapes: a sharp peak,
  /// a ridge of two summits or a blunt crag. Slopes that rise from the left
  /// are lit, falling ones shaded; with [snow] the high summits are white.
  void _peak(Offset c, double w, double height, bool snow, double seen, math.Random r) {
    Offset at(double dx, double dy) =>
        c + Offset((dx + (r.nextDouble() - 0.5) * 0.14) * w, -(dy + (r.nextDouble() - 0.5) * 0.08) * height);
    final shape = r.nextInt(3);
    // the skyline from the left foot to the right one
    final sky = [
      c + Offset(-w, 0),
      ...switch (shape) {
        0 => [at(-0.55, 0.42), at(-0.05, 1.0), at(0.45, 0.48)],
        1 => [at(-0.45, 0.9), at(-0.1, 0.56), at(0.3, 0.74), at(0.62, 0.34)],
        _ => [at(-0.6, 0.55), at(-0.3, 0.78), at(0.22, 0.7), at(0.55, 0.45)],
      },
      c + Offset(w, 0),
    ];
    final front = c + Offset(w * 0.08, w * 0.45);
    final inner = c + Offset((r.nextDouble() - 0.5) * w * 0.3, -height * 0.3);
    things.ellipse(c + Offset(w * 0.4, w * 0.25), w * 1.25, w * 0.45, 0x38000000, segments: 8);
    final lit = _c(0xFF948B7E, seen), mid = _c(0xFF7F776C, seen);
    final shade = _c(0xFF5D574F, seen), deep = _c(0xFF4C4741, seen);
    for (var i = 0; i + 1 < sky.length; i++) {
      final rising = sky[i + 1].dy < sky[i].dy;
      things.tri(sky[i], sky[i + 1], inner, rising ? (i.isEven ? lit : mid) : (i.isEven ? shade : deep));
    }
    things.tri(sky.first, inner, front, lit);
    things.tri(inner, sky.last, front, shade);
    if (!snow) return;
    final white = _c(0xFFE6E9EC, seen), blue = _c(0xFFADB7C4, seen);
    for (var i = 1; i + 1 < sky.length; i++) {
      final top = sky[i];
      // only on a summit high enough
      if (top.dy > sky[i - 1].dy || top.dy > sky[i + 1].dy || c.dy - top.dy < height * 0.68) continue;
      final a = Offset.lerp(top, sky[i - 1], 0.38)!, b = Offset.lerp(top, sky[i + 1], 0.38)!;
      final m = Offset.lerp(top, inner, 0.34)!;
      things.tri(top, a, m, white);
      things.tri(top, m, b, blue);
    }
  }

  /// One block of rock: a light top, a lit left side and a dark right side.
  void _rock(Offset p, double s, int color, double seen, math.Random r, {bool ore = false}) {
    final w = s * (1.0 + r.nextDouble() * 0.3), h = s * (0.8 + r.nextDouble() * 0.6);
    things.ellipse(p + Offset(w * 0.5, 0.6), w * 1.3, w * 0.5, 0x40000000, segments: 8);
    double j() => (r.nextDouble() - 0.5) * s * 0.35;
    // Base (wider) and top (narrower, jittered) diamonds.
    final bl = p + Offset(-w, 0), bf = p + Offset(0, w * 0.5), br = p + Offset(w, 0);
    final t = p + Offset(j(), -h);
    final tl = t + Offset(-w * 0.72 + j(), j() * 0.4), tf = t + Offset(j() * 0.5, w * 0.36);
    final tr = t + Offset(w * 0.7 + j(), j() * 0.4), tb = t + Offset(j() * 0.5, -w * 0.36);
    // Shoulders that bulge out make a boulder of the block.
    final ml = Offset.lerp(tl, bl, 0.45)! + Offset(-w * 0.2, j() * 0.3);
    final mr = Offset.lerp(tr, br, 0.5)! + Offset(w * 0.18, j() * 0.3);
    final lit = _c(ColorMath.shade(color, 0.86), seen), shade = _c(ColorMath.shade(color, 0.6), seen);
    things.quad(tl, tf, bf, ml, lit);
    things.tri(ml, bf, bl, _c(ColorMath.shade(color, 0.72), seen));
    things.quad(tf, tr, mr, bf, shade);
    things.tri(mr, br, bf, _c(ColorMath.shade(color, 0.5), seen));
    things.quad(tb, tr, tf, tl, _c(ColorMath.shade(color, 1.14), seen));
    if (ore) {
      final vein = _c(ColorMath.argb(Ui3dTheme.iron), seen);
      for (var i = 0; i < 3; i++) {
        final a = Offset.lerp(Offset.lerp(tl, bl, 0.3 + 0.2 * i)!, Offset.lerp(tf, bf, 0.4)!, r.nextDouble())!;
        things.ellipse(a, 0.9, 0.7, vein, segments: 5);
      }
      things.ellipse(Offset.lerp(tb, tf, 0.5)!, 1.1, 0.6, _c(0xFFB0704A, seen), segments: 6);
    }
  }

  /// A field: brown furrows and golden grain. A harvested part is bare
  /// stubble; the last row stands alone before the field is empty.
  void _field(int x, int y, double seen, int stage) {
    const a = 0.12, b = 0.88;
    final soil = _c(0xFF75603F, seen), furrow = _c(0xFF59472E, seen), stubble = _c(0xFF9C8B62, seen);
    final grain = _c(0xFFB59B55, seen), grainDark = _c(0xFF8C7538, seen), grainLight = _c(0xFFD0BA74, seen);
    things.quad(_at(x, y, a, a), _at(x, y, b, a), _at(x, y, b, b), _at(x, y, a, b), soil);
    // Rows run along v; the ripe ones are those with u above the cut.
    const rows = 5;
    final ripe = switch (stage) { 3 => rows, 2 => 3, 1 => 1, _ => 0 };
    for (var i = 0; i < rows; i++) {
      final u = a + (i + 0.5) * (b - a) / rows;
      final standing = i >= rows - ripe;
      things.line(_at(x, y, u, a + 0.02), _at(x, y, u, b - 0.02), 2.2, standing ? grainDark : furrow);
    }
    for (var i = 0; i < rows; i++) {
      final u = a + (i + 0.5) * (b - a) / rows;
      if (i < rows - ripe) {
        // a harvested row: short stubble
        for (var k = 0; k < 4; k++) {
          final p = _at(x, y, u, a + (k + 0.5) * (b - a) / 4);
          things.line(p, p + const Offset(0, -1.4), 0.8, stubble);
        }
        continue;
      }
      // standing grain: a solid band with a side that casts its shade and a
      // ragged edge of ears
      const half = (b - a) / rows * 0.36, rise = Offset(0, -3.6);
      final p0 = _at(x, y, u - half, a), p1 = _at(x, y, u - half, b);
      final q0 = _at(x, y, u + half, a), q1 = _at(x, y, u + half, b);
      things.quad(q0, q1, q1 + rise, q0 + rise, grainDark);
      things.quad(p1, q1, q1 + rise, p1 + rise, grainDark);
      things.quad(p0 + rise, p1 + rise, q1 + rise, q0 + rise, grain);
      for (var k = 0; k < 4; k++) {
        final v = a + (k + 0.2 + 0.6 * ((i + k + x + y) % 3) / 3) * (b - a) / 4;
        final ear = _at(x, y, u, v) + rise;
        things.line(ear, ear + const Offset(0.6, -2.2), 1.1, grainLight);
      }
    }
    // A sheaf at the edge once the harvest has begun.
    if (stage > 0 && stage < 3) {
      final p = _at(x, y, a + 0.06, b - 0.1);
      things.tri(p + const Offset(-2.6, 0.5), p + const Offset(0, -7), p + const Offset(2.6, 0.5), grain);
      things.line(p + const Offset(-2.2, -2.2), p + const Offset(2.2, -2.2), 0.9, grainDark);
    }
  }

  /// Fish under the surface: a school that thins out as it is fished.
  void _fish(int x, int y, double seen, int stage) {
    final c = _at(x, y, 0.5, 0.5);
    final body = _c(0xD8B4C2C8, seen), back = _c(0xD85F7887, seen);
    const places = [(0.0, -1.0, 1.0), (-6.5, 3.0, -1.0), (5.5, 3.6, 1.0)];
    for (var i = 0; i < stage; i++) {
      final (dx, dy, dir) = places[i];
      final p = c + Offset(dx, dy);
      final nose = p + Offset(-4.6 * dir, 0), root = p + Offset(2.6 * dir, 0);
      things.tri(nose, p + Offset(-1.0 * dir, -1.8), root, back);
      things.tri(nose, root, p + Offset(-1.0 * dir, 1.6), body);
      things.tri(root + Offset(-0.6 * dir, 0), p + Offset(5.2 * dir, -2.0), p + Offset(5.2 * dir, 1.8), body);
    }
  }
}
