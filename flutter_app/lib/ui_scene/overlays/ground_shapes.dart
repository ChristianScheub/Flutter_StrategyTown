import 'dart:math' as math;
import 'dart:typed_data';

/// The height of the ground at world (x, z). The layers pass
/// `TerrainHeight.at` (clamped to the water level); tests pass any function.
typedef HeightFn = double Function(double x, double z);

/// A colour with straight alpha, in sRGB, each channel 0..1.
class OverlayColor {
  final double r, g, b, a;
  const OverlayColor(this.r, this.g, this.b, [this.a = 1]);

  /// From 0xAARRGGBB; [alpha] replaces the alpha of the value.
  factory OverlayColor.argb(int argb, {double? alpha}) => OverlayColor(
        ((argb >> 16) & 0xFF) / 255,
        ((argb >> 8) & 0xFF) / 255,
        (argb & 0xFF) / 255,
        alpha ?? ((argb >> 24) & 0xFF) / 255,
      );

  OverlayColor withAlpha(double alpha) => OverlayColor(r, g, b, alpha);

  @override
  bool operator ==(Object other) => other is OverlayColor && other.r == r && other.g == g && other.b == b && other.a == a;

  @override
  int get hashCode => Object.hash(r, g, b, a);

  static double _linear(double c) => c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
}

/// One mesh worth of vertices (kept below the 16 bit index limit).
class ShapePart {
  final List<double> positions = [];
  final List<double> colors = [];
  final List<int> indices = [];

  int get vertexCount => positions.length ~/ 3;
  int get triangleCount => indices.length ~/ 3;

  Float32List get positionData => Float32List.fromList(positions);
  Float32List get colorData => Float32List.fromList(colors);
}

/// A growing set of coloured triangles in world space (vertex colours, linear),
/// split into parts of at most [maxPartVertices] vertices. Pure Dart: the layers
/// turn the parts into meshes.
class ShapeBuffer {
  static const int maxPartVertices = 60000;

  final List<ShapePart> parts = [];
  ShapePart? _cur;

  bool get isEmpty => parts.every((p) => p.vertexCount == 0);
  int get vertexCount => parts.fold(0, (n, p) => n + p.vertexCount);
  int get triangleCount => parts.fold(0, (n, p) => n + p.triangleCount);

  /// Makes room for [count] vertices in the current part (a new part if they do
  /// not fit) and returns the part-local index of the first of them. The caller
  /// then adds exactly [count] vertices with [vertex] and their triangles with [tri].
  int begin(int count) {
    var part = _cur;
    if (part == null || part.vertexCount + count > maxPartVertices) {
      part = ShapePart();
      parts.add(part);
      _cur = part;
    }
    return part.vertexCount;
  }

  void vertex(double x, double y, double z, OverlayColor c) {
    final p = _cur!;
    p.positions
      ..add(x)
      ..add(y)
      ..add(z);
    p.colors
      ..add(OverlayColor._linear(c.r))
      ..add(OverlayColor._linear(c.g))
      ..add(OverlayColor._linear(c.b))
      ..add(c.a);
  }

  void tri(int a, int b, int c) => _cur!.indices
    ..add(a)
    ..add(b)
    ..add(c);
}

/// Shapes that lie on the ground (their vertices follow the height function) and
/// a few small standing ones. Front faces wind counter-clockwise seen from outside
/// (from above for the flat ones).
class GroundShapes {
  GroundShapes._();

  /// The square of tile (x, z) (centre at the world point), shrunk by [inset] on
  /// each side, as a grid of [sub] x [sub] cells that follows the ground.
  static void tile(ShapeBuffer out, HeightFn h, int x, int z, OverlayColor color,
      {double inset = 0, double lift = 0.03, int sub = 2}) {
    final half = 0.5 - inset;
    final step = 2 * half / sub;
    final side = sub + 1;
    final base = out.begin(side * side);
    for (var j = 0; j < side; j++) {
      for (var i = 0; i < side; i++) {
        final wx = x - half + i * step, wz = z - half + j * step;
        out.vertex(wx, h(wx, wz) + lift, wz, color);
      }
    }
    for (var j = 0; j < sub; j++) {
      for (var i = 0; i < sub; i++) {
        final a = base + j * side + i, b = a + side, c = b + 1, d = a + 1;
        out.tri(a, b, c);
        out.tri(a, c, d);
      }
    }
  }

  /// [pts] (x, z) with extra points so no piece is longer than [step].
  static List<(double, double)> subdivide(List<(double, double)> pts, double step, {bool closed = false}) {
    final out = <(double, double)>[];
    final n = closed ? pts.length : pts.length - 1;
    for (var i = 0; i < n; i++) {
      final a = pts[i], b = pts[(i + 1) % pts.length];
      final len = math.sqrt((b.$1 - a.$1) * (b.$1 - a.$1) + (b.$2 - a.$2) * (b.$2 - a.$2));
      final k = math.max(1, (len / step).ceil());
      for (var s = 0; s < k; s++) {
        final f = s / k;
        out.add((a.$1 + (b.$1 - a.$1) * f, a.$2 + (b.$2 - a.$2) * f));
      }
    }
    if (!closed) out.add(pts.last);
    return out;
  }

  /// A band of [width] along the polyline [pts] (x, z) that follows the ground.
  static void ribbon(ShapeBuffer out, HeightFn h, List<(double, double)> pts, double width, OverlayColor color,
      {double lift = 0.04, double step = 0.5, bool closed = false}) {
    if (pts.length < 2) return;
    final p = subdivide(pts, step, closed: closed);
    final n = p.length;
    if (n < 2) return;
    // Direction at each point: the average of its two segments.
    (double, double) seg(int i, int j) {
      final dx = p[j].$1 - p[i].$1, dz = p[j].$2 - p[i].$2;
      final l = math.sqrt(dx * dx + dz * dz);
      return l == 0 ? (0, 0) : (dx / l, dz / l);
    }

    final dirs = <(double, double)>[];
    for (var i = 0; i < n; i++) {
      final prev = i > 0 ? seg(i - 1, i) : (closed ? seg(n - 1, 0) : seg(0, 1));
      final next = i < n - 1 ? seg(i, i + 1) : (closed ? seg(n - 1, 0) : seg(n - 2, n - 1));
      var dx = prev.$1 + next.$1, dz = prev.$2 + next.$2;
      final l = math.sqrt(dx * dx + dz * dz);
      if (l < 1e-6) {
        dx = next.$1;
        dz = next.$2;
      } else {
        dx /= l;
        dz /= l;
      }
      dirs.add((dx, dz));
    }
    // A closed ribbon repeats its first pair at the end.
    final total = closed ? n + 1 : n;
    final base = out.begin(total * 2);
    for (var k = 0; k < total; k++) {
      final i = k % n;
      final d = dirs[i];
      // Widen at a corner so the band keeps its width (up to a limit).
      final prev = i > 0 ? seg(i - 1, i) : (closed ? seg(n - 1, 0) : d);
      final cos = (prev.$1 * d.$1 + prev.$2 * d.$2).clamp(0.55, 1.0);
      final w = width / 2 / cos;
      final nx = -d.$2 * w, nz = d.$1 * w;
      final x = p[i].$1, z = p[i].$2;
      out.vertex(x - nx, h(x - nx, z - nz) + lift, z - nz, color);
      out.vertex(x + nx, h(x + nx, z + nz) + lift, z + nz, color);
    }
    for (var k = 0; k < total - 1; k++) {
      final r0 = base + k * 2, l0 = r0 + 1, r1 = r0 + 2, l1 = r0 + 3;
      out.tri(r0, l0, l1);
      out.tri(r0, l1, r1);
    }
  }

  /// The pieces of the polyline [pts] that make dashes of length [dash] with
  /// gaps of [gap] (arc length in tiles), each a list of points.
  static List<List<(double, double)>> dashPieces(List<(double, double)> pts, double dash, double gap) {
    final pieces = <List<(double, double)>>[];
    var on = true;
    var left = dash;
    var cur = <(double, double)>[pts.first];
    for (var i = 0; i + 1 < pts.length; i++) {
      var a = pts[i];
      final b = pts[i + 1];
      var len = math.sqrt((b.$1 - a.$1) * (b.$1 - a.$1) + (b.$2 - a.$2) * (b.$2 - a.$2));
      while (len > 1e-9) {
        final use = math.min(len, left);
        final f = use / len;
        final q = (a.$1 + (b.$1 - a.$1) * f, a.$2 + (b.$2 - a.$2) * f);
        if (on) cur.add(q);
        left -= use;
        len -= use;
        a = q;
        if (left <= 1e-9) {
          if (on && cur.length >= 2) pieces.add(cur);
          on = !on;
          left = on ? dash : gap;
          cur = on ? [q] : <(double, double)>[];
        }
      }
    }
    if (on && cur.length >= 2) pieces.add(cur);
    return pieces;
  }

  /// A dashed band along [pts].
  static void dashed(ShapeBuffer out, HeightFn h, List<(double, double)> pts, double width, OverlayColor color,
      {double dash = 0.4, double gap = 0.3, double lift = 0.04, double step = 0.5}) {
    if (pts.length < 2) return;
    for (final piece in dashPieces(pts, dash, gap)) {
      ribbon(out, h, piece, width, color, lift: lift, step: step);
    }
  }

  /// Bands along the boundary [segments] (x0, z0, x1, z1) of a set of tiles. A
  /// solid band is lengthened by half its width so corners close; a dashed one
  /// keeps the middle of each edge.
  static void edges(ShapeBuffer out, HeightFn h, List<(double, double, double, double)> segments, double width,
      OverlayColor color,
      {bool dashed = false, double lift = 0.04}) {
    for (final s in segments) {
      var (x0, z0, x1, z1) = s;
      final dx = x1 - x0, dz = z1 - z0;
      final len = math.sqrt(dx * dx + dz * dz);
      if (len == 0) continue;
      final ux = dx / len, uz = dz / len;
      final cut = dashed ? len * 0.2 : -width / 2;
      x0 += ux * cut;
      z0 += uz * cut;
      x1 -= ux * cut;
      z1 -= uz * cut;
      ribbon(out, h, [(x0, z0), (x1, z1)], width, color, lift: lift);
    }
  }

  /// A flat disc of radius [r] on the ground.
  static void disc(ShapeBuffer out, HeightFn h, double cx, double cz, double r, OverlayColor color,
      {double lift = 0.05, int segments = 12}) {
    final base = out.begin(segments + 1);
    out.vertex(cx, h(cx, cz) + lift, cz, color);
    for (var i = 0; i < segments; i++) {
      final a = 2 * math.pi * i / segments;
      final x = cx + r * math.cos(a), z = cz + r * math.sin(a);
      out.vertex(x, h(x, z) + lift, z, color);
    }
    for (var i = 0; i < segments; i++) {
      out.tri(base, base + 1 + (i + 1) % segments, base + 1 + i);
    }
  }

  /// A circle of radius [r] drawn as a band.
  static void circle(ShapeBuffer out, HeightFn h, double cx, double cz, double r, double width, OverlayColor color,
      {double lift = 0.05, int segments = 20}) {
    final pts = [
      for (var i = 0; i < segments; i++)
        (cx + r * math.cos(2 * math.pi * i / segments), cz + r * math.sin(2 * math.pi * i / segments)),
    ];
    ribbon(out, h, pts, width, color, lift: lift, closed: true, step: 2 * math.pi * r / segments + 0.01);
  }

  /// A closed band round the square of tile (x, z), shrunk by [inset].
  static void tileOutline(ShapeBuffer out, HeightFn h, int x, int z, double width, OverlayColor color,
      {double inset = 0.06, double lift = 0.04}) {
    final e = 0.5 - inset - width / 2;
    ribbon(out, h, [(x - e, z - e), (x - e, z + e), (x + e, z + e), (x + e, z - e)], width, color, lift: lift, closed: true);
  }

  /// A box standing on the ground at (cx, cz): [sx] x [sz] on the ground, [sy]
  /// high, its foot [up] above the ground.
  static void box(ShapeBuffer out, HeightFn h, double cx, double cz, double sx, double sy, double sz, OverlayColor color,
      {double up = 0}) {
    final x0 = cx - sx / 2, x1 = cx + sx / 2, z0 = cz - sz / 2, z1 = cz + sz / 2;
    final yb = h(cx, cz) + up, yt = yb + sy;
    final base = out.begin(20);
    var n = 0;
    void quad(List<(double, double, double)> q) {
      for (final v in q) {
        out.vertex(v.$1, v.$2, v.$3, color);
      }
      final a = base + n;
      out.tri(a, a + 1, a + 2);
      out.tri(a, a + 2, a + 3);
      n += 4;
    }

    quad([(x0, yt, z0), (x0, yt, z1), (x1, yt, z1), (x1, yt, z0)]); // top
    quad([(x1, yb, z1), (x1, yb, z0), (x1, yt, z0), (x1, yt, z1)]); // +x
    quad([(x0, yb, z0), (x0, yb, z1), (x0, yt, z1), (x0, yt, z0)]); // -x
    quad([(x0, yb, z1), (x1, yb, z1), (x1, yt, z1), (x0, yt, z1)]); // +z
    quad([(x1, yb, z0), (x0, yb, z0), (x0, yt, z0), (x1, yt, z0)]); // -z
  }

  /// A small flag on a pole standing on the ground at (x, z).
  static void flag(ShapeBuffer out, HeightFn h, double x, double z, OverlayColor cloth, {double height = 0.8}) {
    const pole = OverlayColor(0.18, 0.13, 0.08, 1);
    box(out, h, x, z, 0.05, height, 0.05, pole);
    box(out, h, x + 0.17, z, 0.3, height * 0.28, 0.025, cloth, up: height * 0.68);
  }
}
