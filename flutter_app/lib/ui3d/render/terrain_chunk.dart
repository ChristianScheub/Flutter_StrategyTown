import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' show Canvas, Offset, Paint, Path, Rect;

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

  double cornerHeight(int cx, int cy) {
    var sum = 0.0;
    for (var dy = -1; dy <= 0; dy++) {
      for (var dx = -1; dx <= 0; dx++) {
        if (isWater(cx + dx, cy + dy)) return 0;
        sum += tileHeight(cx + dx, cy + dy);
      }
    }
    return sum / 4;
  }

  double cornerSeen(int cx, int cy) =>
      (seen(cx - 1, cy - 1) + seen(cx, cy - 1) + seen(cx - 1, cy) + seen(cx, cy)) / 4;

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
    return ColorMath.mix(ColorMath.argb(Ui3dTheme.waterShallow), ColorMath.argb(Ui3dTheme.waterDeep), t * t * (3 - 2 * t));
  }

  /// Colour of a corner as land triangles use it.
  int landCorner(int cx, int cy) {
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

class _ChunkPainter {
  final _ChunkData d;
  final Canvas canvas;
  final Paint paint = Paint()..isAntiAlias = true;

  _ChunkPainter(this.d, this.canvas);

  static const int size = TerrainChunk.size;
  static const double zScale = 0.9;

  void draw() {
    // Back to front, one diagonal (x + y = const) at a time: first its
    // ground, then what stands on it.
    for (var diag = 0; diag <= 2 * size; diag++) {
      final positions = <double>[];
      final colors = <int>[];
      final things = <(int, int)>[];
      for (var lx = 0; lx <= size; lx++) {
        final ly = diag - lx;
        if (ly < 0 || ly > size) continue;
        final x = d.x0 + lx, y = d.y0 + ly;
        _tile(x, y, positions, colors);
        final apron = lx == size || ly == size;
        if (!apron) things.add((x, y));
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
      for (final (x, y) in things) {
        _decorate(x, y);
      }
    }
  }

  // Ground ------------------------------------------------------------------

  void _tile(int x, int y, List<double> pos, List<int> col) {
    final water = d.isWater(x, y);
    final hc = water ? 0.0 : d.tileHeight(x, y);
    final hn = d.cornerHeight(x, y), he = d.cornerHeight(x + 1, y);
    final hs = d.cornerHeight(x + 1, y + 1), hw = d.cornerHeight(x, y + 1);
    // The centre's fog is softened by its corners, so the fog edge has no
    // pattern of dark tile centres.
    final seenC = (2 * d.seen(x, y) +
            d.cornerSeen(x, y) +
            d.cornerSeen(x + 1, y) +
            d.cornerSeen(x + 1, y + 1) +
            d.cornerSeen(x, y + 1)) /
        6;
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

  void _color(int argb, double seen) {
    paint.color = ui.Color(d.fog ? ColorMath.fog(argb, seen) : argb);
  }

  void _decorate(int x, int y) {
    final t = d.tile(x, y);
    final seen = d.seen(x, y);
    if (t.hasBuilding) return; // the building stands here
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
      trees.add((0.15 + r.nextDouble() * 0.7, 0.15 + r.nextDouble() * 0.7, 0.8 + r.nextDouble() * 0.45, r.nextDouble() < 0.6));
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

  void _treeShadow(Offset p, double s, double seen) {
    _color(0x40000000, 1);
    canvas.drawOval(Rect.fromCenter(center: p + Offset(4 * s, 0.5), width: 11 * s, height: 4.5 * s), paint);
  }

  void _pine(Offset p, double s, double seen) {
    _treeShadow(p, s, seen);
    _color(ColorMath.argb(Ui3dTheme.trunk), seen);
    canvas.drawRect(Rect.fromLTWH(p.dx - 0.9 * s, p.dy - 4 * s, 1.8 * s, 4 * s), paint);
    final dark = ColorMath.argb(Ui3dTheme.pine), light = ColorMath.argb(Ui3dTheme.pineLight);
    for (var k = 0; k < 2; k++) {
      final base = p.dy - (3 + k * 5) * s;
      final top = base - (11 - k * 2) * s;
      final half = (5.5 - k * 1.4) * s;
      _color(light, seen);
      canvas.drawPath(
          Path()
            ..moveTo(p.dx, top)
            ..lineTo(p.dx - half, base)
            ..lineTo(p.dx, base + 0.8 * s)
            ..close(),
          paint);
      _color(dark, seen);
      canvas.drawPath(
          Path()
            ..moveTo(p.dx, top)
            ..lineTo(p.dx, base + 0.8 * s)
            ..lineTo(p.dx + half, base)
            ..close(),
          paint);
    }
  }

  void _broadleaf(Offset p, double s, double seen) {
    _treeShadow(p, s, seen);
    _color(ColorMath.argb(Ui3dTheme.trunk), seen);
    canvas.drawRect(Rect.fromLTWH(p.dx - 1 * s, p.dy - 6 * s, 2 * s, 6 * s), paint);
    final c = p + Offset(0, -10 * s);
    _color(ColorMath.argb(Ui3dTheme.leaf), seen);
    canvas.drawCircle(c, 6 * s, paint);
    _color(ColorMath.argb(Ui3dTheme.leafLight), seen);
    canvas.drawCircle(c + Offset(-1.8 * s, -1.8 * s), 3.6 * s, paint);
  }

  void _grass(int x, int y, double seen) {
    final r = PlaceNoise.randomFor(x, y, 31);
    final tufts = r.nextInt(3);
    paint
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 0.8;
    for (var i = 0; i < tufts; i++) {
      final p = _at(x, y, 0.2 + r.nextDouble() * 0.6, 0.2 + r.nextDouble() * 0.6);
      _color(0xFF4F8A2E, seen);
      canvas.drawLine(p, p + const Offset(-1.2, -2.6), paint);
      canvas.drawLine(p, p + const Offset(0, -3.2), paint);
      canvas.drawLine(p, p + const Offset(1.2, -2.6), paint);
    }
    paint.style = ui.PaintingStyle.fill;
    if (r.nextDouble() < 0.12) {
      final p = _at(x, y, 0.3 + r.nextDouble() * 0.4, 0.3 + r.nextDouble() * 0.4);
      _color(r.nextBool() ? 0xFFF4E04D : 0xFFF2F2F2, seen);
      canvas.drawCircle(p + const Offset(0, -1), 1.1, paint);
    }
  }

  void _mountain(int x, int y, double seen) {
    final r = PlaceNoise.randomFor(x, y, 41);
    paint
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 0.9;
    for (var i = 0; i < 2; i++) {
      final p = _at(x, y, 0.25 + r.nextDouble() * 0.5, 0.25 + r.nextDouble() * 0.5);
      _color(0x55302A25, seen);
      canvas.drawLine(p, p + Offset(3 + r.nextDouble() * 3, 1.5), paint);
    }
    paint.style = ui.PaintingStyle.fill;
  }

  void _boulders(int x, int y, double seen, int color) {
    final r = PlaceNoise.randomFor(x, y, 51);
    for (var i = 0; i < 3; i++) {
      final p = _at(x, y, 0.3 + r.nextDouble() * 0.4, 0.3 + r.nextDouble() * 0.4);
      final s = 2.2 + r.nextDouble() * 1.6;
      _color(ColorMath.shade(color, 0.7), seen);
      canvas.drawOval(Rect.fromCenter(center: p + Offset(0, -s * 0.5), width: s * 2.4, height: s * 1.7), paint);
      _color(color, seen);
      canvas.drawOval(Rect.fromCenter(center: p + Offset(-s * 0.3, -s * 0.8), width: s * 1.6, height: s * 1.1), paint);
    }
  }

  void _berries(int x, int y, double seen) {
    final p = _at(x, y, 0.5, 0.5);
    _color(0xFF3E7A2A, seen);
    canvas.drawOval(Rect.fromCenter(center: p + const Offset(0, -3), width: 11, height: 7), paint);
    final r = PlaceNoise.randomFor(x, y, 61);
    _color(ColorMath.argb(Ui3dTheme.berry), seen);
    for (var i = 0; i < 5; i++) {
      canvas.drawCircle(p + Offset(-4 + r.nextDouble() * 8, -5 + r.nextDouble() * 3.5), 0.9, paint);
    }
  }

  void _fish(int x, int y, double seen) {
    final p = _at(x, y, 0.5, 0.5);
    paint
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 0.8;
    _color(0x88FFFFFF, seen);
    canvas.drawOval(Rect.fromCenter(center: p, width: 14, height: 6), paint);
    paint.style = ui.PaintingStyle.fill;
    _color(ColorMath.argb(Ui3dTheme.fish), seen);
    canvas.drawPath(
        Path()
          ..moveTo(p.dx - 4, p.dy - 1)
          ..quadraticBezierTo(p.dx, p.dy - 4, p.dx + 3, p.dy - 1)
          ..quadraticBezierTo(p.dx, p.dy + 1.5, p.dx - 4, p.dy - 1)
          ..moveTo(p.dx + 3, p.dy - 1)
          ..lineTo(p.dx + 5.5, p.dy - 3)
          ..lineTo(p.dx + 5.5, p.dy + 0.8)
          ..close(),
        paint);
  }
}
