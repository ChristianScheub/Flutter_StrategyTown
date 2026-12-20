import 'dart:math' as math;
import 'dart:ui';

/// The isometric projection in "base" pixels (the size at zoom 1).
///
/// World coordinates: tile (x, y) covers the square [x, x+1] x [y, y+1]; its
/// centre is (x + 0.5, y + 0.5). Heights are in height units (z), 0 is the
/// water surface. World x points down-right on the screen, world y
/// down-left.
class IsoProjection {
  IsoProjection._();

  /// Half of the width of a tile diamond.
  static const double halfW = 32;

  /// Half of the height of a tile diamond (2:1 isometric).
  static const double halfH = 16;

  /// Pixels a point rises per height unit.
  static const double heightPx = 22;

  /// Base point of the world point (wx, wy) at height z.
  static Offset toBase(double wx, double wy, [double z = 0]) =>
      Offset((wx - wy) * halfW, (wx + wy) * halfH - z * heightPx);

  /// The world point on the ground plane (z = 0) below the base point.
  static (double, double) toWorld(Offset base) {
    final a = base.dx / halfW; // x - y
    final b = base.dy / halfH; // x + y
    return ((a + b) / 2, (b - a) / 2);
  }

  /// The world point at height [z] that is drawn at the base point.
  static (double, double) toWorldAt(Offset base, double z) => toWorld(Offset(base.dx, base.dy + z * heightPx));

  /// Screen offset of a world vector (no translation), in base pixels.
  static Offset vector(double dx, double dy) => Offset((dx - dy) * halfW, (dx + dy) * halfH);
}

/// Inclusive range of tiles.
class TileRect {
  final int minX, minY, maxX, maxY;

  const TileRect(this.minX, this.minY, this.maxX, this.maxY);

  int get width => maxX - minX + 1;
  int get height => maxY - minY + 1;
  int get count => width * height;

  bool contains(int x, int y) => x >= minX && x <= maxX && y >= minY && y <= maxY;

  @override
  bool operator ==(Object other) =>
      other is TileRect && other.minX == minX && other.minY == minY && other.maxX == maxX && other.maxY == maxY;

  @override
  int get hashCode => Object.hash(minX, minY, maxX, maxY);

  @override
  String toString() => 'TileRect($minX, $minY .. $maxX, $maxY)';
}

/// Where the map is looked at from: a world point in the middle of the
/// screen and a zoom (screen pixels per base pixel). Pure maths, no state of
/// the game.
class IsoCamera {
  /// The lowest zoom of a map that shows no more than the terrain near by (and the lowest a
  /// camera goes by default); the map zooms out further, down to [worldMinZoom], once the world it
  /// shows is larger than this (see [zoomFloor] and [fitZoom]).
  static const double minZoom = 0.25;
  static const double farMinZoom = 0.01;

  /// The lowest zoom a camera goes to at all: far enough to frame a world of the largest size the engine holds (32,767 tiles
  /// across need about 0.0005). [fitZoom] goes down to it for a world that does not fit before.
  static const double worldMinZoom = 0.0002;
  static const double maxZoom = 4.0;

  /// The far view: from this zoom down to [farEnd] the picture of the whole world fades in over
  /// the terrain and the things standing on it fade out ([farAmount]).
  static const double farStart = 0.22, farEnd = 0.15;

  /// Below [flatStart] the world turns upright, like a map on a table, and is flat (north up,
  /// square tiles, as the world overview shows it) at [flatEnd] ([flatten]).
  static const double flatStart = 0.12, flatEnd = 0.06;

  static double _smooth(double t) {
    final c = t.clamp(0.0, 1.0);
    return c * c * (3 - 2 * c);
  }

  /// How far the far view has faded in at [zoom]: 0 (not at all) to 1 (the terrain and what stands on
  /// it are gone).
  static double farAmountAt(double zoom) => _smooth((farStart - zoom) / (farStart - farEnd));

  /// How far the world has turned upright at [zoom]: 0 (tilted, as always) to 1 (flat).
  static double flattenAt(double zoom) => _smooth((flatStart - zoom) / (flatStart - flatEnd));

  /// The old 2D map's zoom 1 shows tiles of 60 x 60 pixels. A tile diamond
  /// of this map at zoom z covers 64 x 32 * z^2 / 2; this factor gives about
  /// the same number of tiles on the screen.
  static const double fromFlatZoom = 1.8;

  /// World point in the middle of the screen.
  double centerX, centerY;

  /// Screen pixels per base pixel.
  double zoom;

  /// The lowest zoom the camera goes to ([zoomAt] clamps to it): [minZoom] until the map that
  /// uses the camera sets another (see [fitZoom]).
  double zoomFloor = minZoom;

  /// Size of the view in logical pixels.
  Size viewport;

  IsoCamera({
    required this.centerX,
    required this.centerY,
    this.zoom = 1,
    this.viewport = Size.zero,
  });

  /// A camera looking at the middle of tile (x, y).
  factory IsoCamera.atTile(int x, int y, {double zoom = 1, Size viewport = Size.zero}) =>
      IsoCamera(centerX: x + 0.5, centerY: y + 0.5, zoom: zoom, viewport: viewport);

  IsoCamera copy() => IsoCamera(centerX: centerX, centerY: centerY, zoom: zoom, viewport: viewport)..zoomFloor = zoomFloor;

  /// Base point in the middle of the screen.
  Offset get centerBase => IsoProjection.toBase(centerX, centerY);

  Offset get screenCenter => Offset(viewport.width / 2, viewport.height / 2);

  /// The tile in the middle of the screen.
  (int, int) get centerTile => (centerX.floor(), centerY.floor());

  /// How far the far view has faded in at the camera's zoom (see [farAmountAt]).
  double get farAmount => farAmountAt(zoom);

  /// How far the world has turned upright at the camera's zoom (see [flattenAt]).
  double get flatten => flattenAt(zoom);

  /// The map from world distances to base pixels at the flatten [f]: tilted (the isometric
  /// projection) at 0, a square grid of the same tile area at 1, a straight blend between. As
  /// (m00, m01, m10, m11): x' = m00 dx + m01 dy, y' = m10 dx + m11 dy.
  static (double, double, double, double) matrixAt(double f) =>
      (IsoProjection.halfW, -IsoProjection.halfW * (1 - f), IsoProjection.halfH * (1 - f), IsoProjection.halfH * (1 + f));

  /// The base pixels of the world distance ([dx], [dy]) at the camera's flatten.
  Offset worldVector(double dx, double dy) {
    final f = flatten;
    if (f == 0) return IsoProjection.vector(dx, dy);
    final (a, b, c, d) = matrixAt(f);
    return Offset(a * dx + b * dy, c * dx + d * dy);
  }

  /// The world distance that is the base distance [v] at the camera's flatten.
  (double, double) worldFromVector(Offset v) {
    final f = flatten;
    if (f == 0) return IsoProjection.toWorld(v);
    final (a, b, c, d) = matrixAt(f);
    final det = a * d - b * c;
    return ((d * v.dx - b * v.dy) / det, (a * v.dy - c * v.dx) / det);
  }

  /// Screen point of a base point. While the world is turned upright the heights are ignored and
  /// the base point is taken for a point on the ground.
  Offset baseToScreen(Offset base) {
    if (flatten == 0) return (base - centerBase) * zoom + screenCenter;
    final (wx, wy) = IsoProjection.toWorld(base);
    return worldToScreen(wx, wy);
  }

  /// The base point (of the ground, while the world is upright) at a screen point.
  Offset screenToBase(Offset screen) {
    if (flatten == 0) return (screen - screenCenter) / zoom + centerBase;
    final (wx, wy) = screenToGround(screen);
    return IsoProjection.toBase(wx, wy);
  }

  Offset worldToScreen(double wx, double wy, [double z = 0]) {
    if (flatten == 0) return baseToScreen(IsoProjection.toBase(wx, wy, z));
    return screenCenter + worldVector(wx - centerX, wy - centerY) * zoom;
  }

  /// Ground point (z = 0) below a screen point.
  (double, double) screenToGround(Offset screen) {
    if (flatten == 0) return IsoProjection.toWorld(screenToBase(screen));
    final (dx, dy) = worldFromVector((screen - screenCenter) / zoom);
    return (centerX + dx, centerY + dy);
  }

  /// Moves the view by a screen distance (dragging the map by [delta] moves
  /// the world the same way).
  void panBy(Offset delta) {
    final (dx, dy) = worldFromVector(delta / zoom);
    centerX -= dx;
    centerY -= dy;
  }

  /// Zooms by [factor] keeping the ground point below [focal] in place.
  void zoomAt(Offset focal, double factor) {
    final (bx, by) = screenToGround(focal);
    zoom = (zoom * factor).clamp(zoomFloor, maxZoom);
    final (ax, ay) = screenToGround(focal);
    centerX += bx - ax;
    centerY += by - ay;
  }

  /// The lowest zoom at which the tiles [world] (x0, y0 .. x1, y1; the corner beyond the last tile
  /// is x1, y1) fit the [viewport] (with a little room round them), taking the upright turn of
  /// the far view into account; [minZoom] when they fit at it, so that a small world keeps the
  /// zoom range it always had. At most as far as [worldMinZoom].
  double fitZoom(Rect world, {double fill = 0.94}) {
    if (viewport.isEmpty || world.isEmpty) return minZoom;
    for (var z = minZoom; z > worldMinZoom; z *= 0.97) {
      final (a, b, c, d) = matrixAt(flattenAt(z));
      var minX = double.infinity, maxX = -double.infinity, minY = double.infinity, maxY = -double.infinity;
      for (final (x, y) in [(world.left, world.top), (world.right, world.top), (world.left, world.bottom), (world.right, world.bottom)]) {
        final px = a * x + b * y, py = c * x + d * y;
        minX = math.min(minX, px);
        maxX = math.max(maxX, px);
        minY = math.min(minY, py);
        maxY = math.max(maxY, py);
      }
      if ((maxX - minX) * z <= viewport.width * fill && (maxY - minY) * z <= viewport.height * fill) return z;
    }
    return worldMinZoom;
  }

  /// Moves the view just far enough that no more than [slack] of the screen (a side of it) shows
  /// nothing of the tiles [world] on a side where the world is larger than the screen, and puts the
  /// world in the middle on a side where it is smaller. For the far view, where the whole world
  /// is on the screen and a drag must not lose it.
  void keepWorldInView(Rect world, {double slack = 0.15}) {
    if (viewport.isEmpty || world.isEmpty) return;
    var minX = double.infinity, maxX = -double.infinity, minY = double.infinity, maxY = -double.infinity;
    for (final (x, y) in [(world.left, world.top), (world.right, world.top), (world.left, world.bottom), (world.right, world.bottom)]) {
      final v = worldVector(x - centerX, y - centerY) * zoom;
      minX = math.min(minX, v.dx);
      maxX = math.max(maxX, v.dx);
      minY = math.min(minY, v.dy);
      maxY = math.max(maxY, v.dy);
    }
    // How far to move what is on the screen (the world's edges are relative to the screen's middle).
    double shift(double lo, double hi, double half) {
      final room = 2 * half * slack;
      if (hi - lo <= 2 * half - 2 * room) return -(lo + hi) / 2;
      if (lo > -half + room) return -half + room - lo;
      if (hi < half - room) return half - room - hi;
      return 0;
    }

    final sx = shift(minX, maxX, viewport.width / 2), sy = shift(minY, maxY, viewport.height / 2);
    if (sx == 0 && sy == 0) return;
    final (dx, dy) = worldFromVector(Offset(sx, sy) / zoom);
    centerX -= dx;
    centerY -= dy;
  }

  /// The visible part of the base plane.
  Rect get visibleBase {
    final tl = screenToBase(Offset.zero);
    final br = screenToBase(Offset(viewport.width, viewport.height));
    return Rect.fromPoints(tl, br);
  }

  /// All tiles that can show on the screen, for terrain between heights
  /// [minZ] and [maxZ] and things standing up to [above] base pixels above
  /// the ground. Generous by one tile on every side.
  TileRect visibleTiles({double minZ = 0, double maxZ = 2, double above = 64}) {
    final r = visibleBase;
    // A surface at height z drawn at base point p lies on the ground at p +
    // z * heightPx downwards; things above the ground reach upwards.
    final top = r.top + minZ * IsoProjection.heightPx;
    final bottom = r.bottom + maxZ * IsoProjection.heightPx + above;
    final corners = [
      Offset(r.left, top),
      Offset(r.right, top),
      Offset(r.left, bottom),
      Offset(r.right, bottom),
    ];
    var minX = double.infinity, minY = double.infinity, maxX = -double.infinity, maxY = -double.infinity;
    for (final c in corners) {
      final (x, y) = IsoProjection.toWorld(c);
      minX = math.min(minX, x);
      maxX = math.max(maxX, x);
      minY = math.min(minY, y);
      maxY = math.max(maxY, y);
    }
    return TileRect(minX.floor() - 1, minY.floor() - 1, maxX.floor() + 1, maxY.floor() + 1);
  }

  /// [tileMayShow] for many tiles: the screen is worked out once.
  bool Function(int x, int y) tilesMayShow({double maxZ = 2, double above = 64}) {
    final r = visibleBase;
    final up = maxZ * IsoProjection.heightPx + above;
    return (x, y) {
      final c = IsoProjection.toBase(x + 0.5, y + 0.5);
      return c.dx + IsoProjection.halfW >= r.left &&
          c.dx - IsoProjection.halfW <= r.right &&
          c.dy + IsoProjection.halfH >= r.top &&
          c.dy - IsoProjection.halfH - up <= r.bottom;
    };
  }

  /// Whether tile (x, y) can be on the screen at all (its diamond, raised
  /// by up to [maxZ] and with [above] pixels of things on it).
  bool tileMayShow(int x, int y, {double maxZ = 2, double above = 64}) {
    final r = visibleBase;
    final c = IsoProjection.toBase(x + 0.5, y + 0.5);
    return c.dx + IsoProjection.halfW >= r.left &&
        c.dx - IsoProjection.halfW <= r.right &&
        c.dy + IsoProjection.halfH >= r.top &&
        c.dy - IsoProjection.halfH - maxZ * IsoProjection.heightPx - above <= r.bottom;
  }

  /// How many tiles fit across and down the screen, as the old map's mini
  /// map expects it (a rectangle of the same area as the view).
  (double, double) get viewTiles {
    final tilePixels = 2 * IsoProjection.halfW * IsoProjection.halfH * zoom * zoom;
    if (tilePixels <= 0 || viewport.isEmpty) return (1, 1);
    final area = viewport.width * viewport.height / tilePixels;
    final aspect = viewport.width / viewport.height;
    final across = math.sqrt(area * aspect);
    return (across, area / across);
  }
}
