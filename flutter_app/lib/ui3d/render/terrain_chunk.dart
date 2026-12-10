import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' show Canvas, Offset, Paint, Rect;

import 'package:game_core/game_core.dart';

import '../camera/iso_camera.dart';
import '../theme/ui3d_theme.dart';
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
        if (seen != null && seen(x, y)) code |= 1 << 6;
        h = (h * 31 + code) & 0x3fffffff;
      }
    }
    return h;
  }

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

  double cornerSeen(int cx, int cy) => (seen(cx - 1, cy - 1) + seen(cx, cy - 1) + seen(cx - 1, cy) + seen(cx, cy)) / 4;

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
        return ColorMath.mix(ColorMath.argb(Ui3dTheme.grass), ColorMath.argb(Ui3dTheme.grassDry), n * n * 0.8);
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
    if (water > 0) c = ColorMath.mix(c, ColorMath.argb(Ui3dTheme.sand), 0.75);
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
    return land ? ColorMath.mix(avg, 0xFF9AD6DF, 0.55) : avg;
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
      for (final (x, y) in onTop) {
        _decorate(x, y);
      }
      things.flush(canvas, paint);
    }
  }

  // Ground ------------------------------------------------------------------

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

    final c = (x + 0.5, y + 0.5, hc), n = (x + 0.0, y + 0.0, hn), e = (x + 1.0, y + 0.0, he);
    final s = (x + 1.0, y + 1.0, hs), w = (x + 0.0, y + 1.0, hw);
    // north, west, east, south: back to front
    _tri(pos, col, n, e, c, cn, ce, cc, water);
    _tri(pos, col, w, n, c, cw, cn, cc, water);
    _tri(pos, col, e, s, c, ce, cs, cc, water);
    _tri(pos, col, s, w, c, cs, cw, cc, water);
  }

  void _tri(List<double> pos, List<int> col, (double, double, double) a, (double, double, double) b,
      (double, double, double) c, int ca, int cb, int cc, bool flat) {
    var shade = 1.0;
    if (!flat) {
      // Normal of the triangle (counter clockwise seen from above).
      final ux = b.$1 - a.$1, uy = b.$2 - a.$2, uz = (b.$3 - a.$3) * zScale;
      final vx = c.$1 - a.$1, vy = c.$2 - a.$2, vz = (c.$3 - a.$3) * zScale;
      var nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
      if (nz < 0) {
        nx = -nx;
        ny = -ny;
        nz = -nz;
      }
      final len = math.sqrt(nx * nx + ny * ny + nz * nz);
      final l = Ui3dTheme.light;
      final dot = (nx * l.x + ny * l.y + nz * l.z) / len;
      shade = ((Ui3dTheme.ambient + Ui3dTheme.diffuse * math.max(0, dot)) / Ui3dTheme.flatBrightness).clamp(0.6, 1.25);
    }
    for (final (p, color) in [(a, ca), (b, cb), (c, cc)]) {
      final o = IsoProjection.toBase(p.$1, p.$2, p.$3);
      pos
        ..add(o.dx)
        ..add(o.dy);
      col.add(flat ? color : ColorMath.shade(color, shade));
    }
  }

  // Things on the ground -------------------------------------------------------

  double _surface(int x, int y, double u, double v) {
    final s = TileSurface(x, y, d.isWater(x, y) ? 0 : d.tileHeight(x, y), d.cornerHeight(x, y),
        d.cornerHeight(x + 1, y), d.cornerHeight(x + 1, y + 1), d.cornerHeight(x, y + 1));
    return s.heightAt(x + u, y + v);
  }

  Offset _at(int x, int y, double u, double v) => IsoProjection.toBase(x + u, y + v, _surface(x, y, u, v));

  /// [argb] as the player sees it ([seen] 0: unexplored).
  int _c(int argb, double seen) => d.fog ? ColorMath.fog(argb, seen) : argb;

  void _decorate(int x, int y) {
    final t = d.tile(x, y);
    final seen = d.seen(x, y);
    if (t.hasBuilding) return; // the building stands here
    // Unknown land is only its shape and colour: trees and stones there
    // would be dark noise.
    if (seen == 0) return;
    switch (t.type) {
      case TileType.forest:
        _forest(x, y, seen);
      case TileType.grass:
        _grass(x, y, seen);
      case TileType.mountain:
        _mountain(x, y, seen);
      case TileType.water:
        break;
    }
    switch (t.resourceType) {
      case ResourceType.stone:
        _boulders(x, y, seen, ColorMath.argb(Ui3dTheme.stone));
      case ResourceType.iron:
        _boulders(x, y, seen, ColorMath.argb(Ui3dTheme.iron));
      case ResourceType.food:
        if (t.type == TileType.water) {
          _fish(x, y, seen);
        } else {
          _berries(x, y, seen);
        }
      case ResourceType.wood:
      case null:
        break;
    }
  }

  void _forest(int x, int y, double seen) {
    final r = PlaceNoise.randomFor(x, y, 21);
    final count = 3 + r.nextInt(3);
    final trees = <(double, double, double, bool)>[];
    for (var i = 0; i < count; i++) {
      trees.add((
        0.15 + r.nextDouble() * 0.7,
        0.15 + r.nextDouble() * 0.7,
        0.8 + r.nextDouble() * 0.45,
        r.nextDouble() < 0.6
      ));
    }
    trees.sort((a, b) => (a.$1 + a.$2).compareTo(b.$1 + b.$2));
    for (final (u, v, s, pine) in trees) {
      final p = _at(x, y, u, v);
      if (pine) {
        _pine(p, s, seen);
      } else {
        _broadleaf(p, s, seen);
      }
    }
  }

  void _treeShadow(Offset p, double s) {
    things.ellipse(p + Offset(4 * s, 0.5), 5.5 * s, 2.25 * s, 0x40000000, segments: 8);
  }

  void _pine(Offset p, double s, double seen) {
    _treeShadow(p, s);
    things.rect(p.dx - 0.9 * s, p.dy - 4 * s, 1.8 * s, 4 * s, _c(ColorMath.argb(Ui3dTheme.trunk), seen));
    final dark = _c(ColorMath.argb(Ui3dTheme.pine), seen), light = _c(ColorMath.argb(Ui3dTheme.pineLight), seen);
    for (var k = 0; k < 2; k++) {
      final base = p.dy - (3 + k * 5) * s;
      final top = base - (11 - k * 2) * s;
      final half = (5.5 - k * 1.4) * s;
      things.tri(Offset(p.dx, top), Offset(p.dx - half, base), Offset(p.dx, base + 0.8 * s), light);
      things.tri(Offset(p.dx, top), Offset(p.dx, base + 0.8 * s), Offset(p.dx + half, base), dark);
    }
  }

  void _broadleaf(Offset p, double s, double seen) {
    _treeShadow(p, s);
    things.rect(p.dx - 1 * s, p.dy - 6 * s, 2 * s, 6 * s, _c(ColorMath.argb(Ui3dTheme.trunk), seen));
    final c = p + Offset(0, -10 * s);
    things.ellipse(c, 6 * s, 6 * s, _c(ColorMath.argb(Ui3dTheme.leaf), seen), segments: 12);
    things.ellipse(c + Offset(-1.8 * s, -1.8 * s), 3.6 * s, 3.6 * s, _c(ColorMath.argb(Ui3dTheme.leafLight), seen),
        segments: 10);
  }

  void _grass(int x, int y, double seen) {
    final r = PlaceNoise.randomFor(x, y, 31);
    final tufts = r.nextInt(3);
    final green = _c(0xFF4F8A2E, seen);
    for (var i = 0; i < tufts; i++) {
      final p = _at(x, y, 0.2 + r.nextDouble() * 0.6, 0.2 + r.nextDouble() * 0.6);
      things.line(p, p + const Offset(-1.2, -2.6), 0.8, green);
      things.line(p, p + const Offset(0, -3.2), 0.8, green);
      things.line(p, p + const Offset(1.2, -2.6), 0.8, green);
    }
    if (r.nextDouble() < 0.12) {
      final p = _at(x, y, 0.3 + r.nextDouble() * 0.4, 0.3 + r.nextDouble() * 0.4);
      things.ellipse(p + const Offset(0, -1), 1.1, 1.1, _c(r.nextBool() ? 0xFFF4E04D : 0xFFF2F2F2, seen), segments: 6);
    }
  }

  void _mountain(int x, int y, double seen) {
    final r = PlaceNoise.randomFor(x, y, 41);
    for (var i = 0; i < 2; i++) {
      final p = _at(x, y, 0.25 + r.nextDouble() * 0.5, 0.25 + r.nextDouble() * 0.5);
      things.line(p, p + Offset(3 + r.nextDouble() * 3, 1.5), 0.9, _c(0x55302A25, seen));
    }
  }

  void _boulders(int x, int y, double seen, int color) {
    final r = PlaceNoise.randomFor(x, y, 51);
    for (var i = 0; i < 3; i++) {
      final p = _at(x, y, 0.3 + r.nextDouble() * 0.4, 0.3 + r.nextDouble() * 0.4);
      final s = 2.2 + r.nextDouble() * 1.6;
      things.ellipse(p + Offset(0, -s * 0.5), s * 1.2, s * 0.85, _c(ColorMath.shade(color, 0.7), seen), segments: 8);
      things.ellipse(p + Offset(-s * 0.3, -s * 0.8), s * 0.8, s * 0.55, _c(color, seen), segments: 8);
    }
  }

  void _berries(int x, int y, double seen) {
    final p = _at(x, y, 0.5, 0.5);
    things.ellipse(p + const Offset(0, -3), 5.5, 3.5, _c(0xFF3E7A2A, seen));
    final r = PlaceNoise.randomFor(x, y, 61);
    final berry = _c(ColorMath.argb(Ui3dTheme.berry), seen);
    for (var i = 0; i < 5; i++) {
      things.ellipse(p + Offset(-4 + r.nextDouble() * 8, -5 + r.nextDouble() * 3.5), 0.9, 0.9, berry, segments: 5);
    }
  }

  void _fish(int x, int y, double seen) {
    final p = _at(x, y, 0.5, 0.5);
    things.ring(p, 7, 3, 0.8, _c(0x55FFFFFF, seen));
    final body = _c(0xB0DDE8EE, seen);
    things.ellipse(Offset(p.dx - 0.5, p.dy - 1), 3.5, 1.6, body, segments: 8);
    things.tri(Offset(p.dx + 2.5, p.dy - 1), Offset(p.dx + 5.5, p.dy - 3), Offset(p.dx + 5.5, p.dy + 0.8), body);
  }
}
