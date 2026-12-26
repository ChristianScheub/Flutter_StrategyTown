import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../hud/arrival_news.dart';
import '../hud/waiting_units.dart';
import 'arrival_mark.dart';
import '../../widgets/explored_area.dart' show ExploredArea;
import '../camera/iso_camera.dart';
import '../render/profile.dart';
import '../render/world_picture.dart';
import '../hud/allies.dart';

/// What the main view shows, as the mini map draws it: the tile coordinates
/// of its middle and of the corners of its outline (empty before it has a size).
class MiniMapView {
  final Offset centre;
  final List<Offset> corners;

  /// Whether the outline is cut to the shown world (a perspective view reaches
  /// far beyond it and would run out of the box).
  final bool bounded;

  /// Whether the mini map stays on the shown world wherever the camera looks (else it reaches to where it looks).
  final bool held;
  const MiniMapView(this.centre, this.corners, {this.bounded = false, this.held = false});

  /// [polygon] cut to the rectangle [to] (Sutherland-Hodgman, one side after the other).
  static List<Offset> cut(List<Offset> polygon, Rect to) {
    var out = polygon;
    // (how far a point is inside each side of the rectangle)
    for (final inside in <double Function(Offset)>[
      (p) => p.dx - to.left,
      (p) => to.right - p.dx,
      (p) => p.dy - to.top,
      (p) => to.bottom - p.dy,
    ]) {
      final from = out;
      out = [];
      for (var i = 0; i < from.length; i++) {
        final a = from[i], b = from[(i + 1) % from.length];
        final da = inside(a), db = inside(b);
        if (da >= 0) out.add(a);
        if ((da >= 0) != (db >= 0)) out.add(Offset.lerp(a, b, da / (da - db))!);
      }
      if (out.isEmpty) break;
    }
    return out;
  }

  /// The view of the classic map.
  /// With [held] (an endless world whose shown part grows with looking around) the outline is cut to the shown world.
  factory MiniMapView.iso(IsoCamera camera, {bool held = false}) {
    final v = camera.viewport;
    Offset corner(double sx, double sy) {
      final (x, y) = IsoProjection.toWorld(camera.screenToBase(Offset(sx, sy)));
      return Offset(x, y);
    }

    return MiniMapView(Offset(camera.centerX, camera.centerY),
        v.width > 0 ? [corner(0, 0), corner(v.width, 0), corner(v.width, v.height), corner(0, v.height)] : const [],
        bounded: held,
        held: held);
  }
}

/// The player's cities (squares) and troops (discs) on the main map seen from far out, each of a fixed size on the screen
/// in the player's colour with a light rim; [strength] fades them in as the far view takes over.
class OwnMarksPainter extends CustomPainter {
  const OwnMarksPainter({required this.camera, required this.cities, required this.troops, required this.strength});

  final IsoCamera camera;
  final List<Position> cities, troops;
  final double strength;

  /// The side of a city's square and the width of a troop's disc.
  static const double citySide = 11, troopWidth = 9;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = const Color(0xFF5B9BE6).withValues(alpha: strength);
    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = const Color(0xFFF4F1E8).withValues(alpha: strength);
    final seen = (Offset.zero & size).inflate(citySide);
    for (final p in troops) {
      final at = camera.worldToScreen(p.x + 0.5, p.y + 0.5);
      if (!seen.contains(at)) continue;
      canvas.drawCircle(at, troopWidth / 2, fill);
      canvas.drawCircle(at, troopWidth / 2, rim);
    }
    for (final p in cities) {
      final at = camera.worldToScreen(p.x + 0.5, p.y + 0.5);
      if (!seen.contains(at)) continue;
      final square = RRect.fromRectAndRadius(Rect.fromCenter(center: at, width: citySide, height: citySide), const Radius.circular(2));
      canvas.drawRRect(square, fill);
      canvas.drawRRect(square, rim);
    }
  }

  @override
  bool shouldRepaint(OwnMarksPainter old) => true;
}

/// The place of [marks] whose point on the screen is nearest to [tap], within [reach] (null: none).
Position? nearestMark(List<Position> marks, Offset tap, Offset Function(Position) onScreen, double reach) {
  Position? best;
  var near = reach;
  for (final m in marks) {
    final d = (onScreen(m) - tap).distance;
    if (d < near || (d == near && best == null)) {
      best = m;
      near = d;
    }
  }
  return best;
}

/// The mini map of the maps: the known world turned like the main view
/// (a diamond), the part the main view shows as an outline, cities and
/// units as dots. Tap or drag to look somewhere else.
///
/// The terrain is drawn into a small image (one pixel per tile) only when
/// the known world changes; a frame draws that image and a few marks.
class MiniMap3D extends StatefulWidget {
  final TileMap map;
  final ExploredArea explored;
  final List<Building> myBuildings;
  final List<Unit> myUnits;
  final List<Building> enemyBuildings;
  final MiniMapView view;
  final List<Coming> arrivals;
  final List<WaitingUnit> waiting;
  final Size size;
  final void Function(Position p) onJump;

  /// The land of the game as the player knows it, tinted in the colours of its owners (null: none).
  final WorldLand? land;

  const MiniMap3D({
    super.key,
    required this.map,
    required this.explored,
    required this.myBuildings,
    required this.myUnits,
    required this.enemyBuildings,
    required this.view,
    required this.onJump,
    this.arrivals = const [],
    this.waiting = const [],
    this.size = const Size(184, 112),
    this.land,
  });

  /// From this width of the screen on the map is drawn at its full size; what stands under it asks the same.
  static const double largeFrom = 600;

  @override
  State<MiniMap3D> createState() => _MiniMap3DState();
}

/// Where tile coordinates land in the box of the mini map.
class MiniMapFit {
  final double scale, tx, ty;
  const MiniMapFit(this.scale, this.tx, this.ty);

  /// Fits the tiles [x0..x1] x [y0..y1] (diamond shaped) into [box].
  factory MiniMapFit.of(double x0, double y0, double x1, double y1, Size box, {double margin = 6}) {
    // u = x - y, v = (x + y) / 2 for the corners of the area.
    final us = [x0 - y0, x1 - y0, x0 - y1, x1 - y1];
    final vs = [(x0 + y0) / 2, (x1 + y0) / 2, (x0 + y1) / 2, (x1 + y1) / 2];
    final umin = us.reduce((a, b) => a < b ? a : b), umax = us.reduce((a, b) => a > b ? a : b);
    final vmin = vs.reduce((a, b) => a < b ? a : b), vmax = vs.reduce((a, b) => a > b ? a : b);
    final w = box.width - 2 * margin, h = box.height - 2 * margin;
    final s = [w / (umax - umin).clamp(1, double.infinity), h / (vmax - vmin).clamp(1, double.infinity)]
        .reduce((a, b) => a < b ? a : b);
    final ox = margin + (w - (umax - umin) * s) / 2;
    final oy = margin + (h - (vmax - vmin) * s) / 2;
    return MiniMapFit(s, ox - umin * s, oy - vmin * s);
  }

  Offset toBox(double x, double y) => Offset((x - y) * scale + tx, (x + y) / 2 * scale + ty);

  (double, double) toTile(Offset p) {
    final u = (p.dx - tx) / scale, v = (p.dy - ty) / scale;
    return ((u + 2 * v) / 2, (2 * v - u) / 2);
  }

  Float64List get matrix => Float64List.fromList([
        scale, scale / 2, 0, 0, //
        -scale, scale / 2, 0, 0, //
        0, 0, 1, 0, //
        tx, ty, 0, 1,
      ]);
}

class _MiniMap3DState extends State<MiniMap3D> {
  final WorldPicture _picture = WorldPicture();

  final _MiniMapDots _dots = _MiniMapDots();

  @override
  void initState() {
    super.initState();
    // (the land changes with the game, and the picture is made again in the background: it tells when the new one is there)
    _picture.addListener(_pictureMade);
  }

  void _pictureMade() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _picture.removeListener(_pictureMade);
    _picture.dispose();
    _dots.dispose();
    super.dispose();
  }

  /// The largest first picture, in pixels, that is made at once (a few milliseconds).
  static const int _atOnce = 20000;

  void _ensureImage() {
    // The picture of what is shown, in the colours of the owners of the land (no borders, no gold: at this size they only blur it). A
    // small first picture is made at once; a large one (a whole continent would hold up entering the game) and every later one (the
    // land changes with every round) in the background. Until the first one is there the mini map shows its marks on its dark box.
    final first = _picture.image == null;
    // A first picture is finished before the next one is begun: a game that keeps changing would otherwise start it again and again.
    if (first && _picture.working) return;
    final e = widget.explored;
    final large = (e.frameMaxX - e.frameMinX + 1) * (e.frameMaxY - e.frameMinY + 1) > _atOnce;
    _picture.ensure(widget.map, e, land: widget.land, borders: false, markOwn: false, background: !first || large);
  }

  /// How the world is laid into the box (for tests).
  @visibleForTesting
  MiniMapFit debugFit() => _fit();

  MiniMapFit _fit() {
    final e = widget.explored;
    final c = widget.view.centre;
    var x0 = c.dx - 12, x1 = c.dx + 12, y0 = c.dy - 12, y1 = c.dy + 12;
    if (widget.view.held && (e.count > 0 || e.showAll)) {
      x0 = e.frameMinX.toDouble();
      y0 = e.frameMinY.toDouble();
      x1 = e.frameMaxX + 1.0;
      y1 = e.frameMaxY + 1.0;
    } else if (e.count > 0) {
      x0 = x0 < e.frameMinX ? x0 : e.frameMinX.toDouble();
      y0 = y0 < e.frameMinY ? y0 : e.frameMinY.toDouble();
      x1 = x1 > e.frameMaxX + 1 ? x1 : e.frameMaxX + 1.0;
      y1 = y1 > e.frameMaxY + 1 ? y1 : e.frameMaxY + 1.0;
    }
    return MiniMapFit.of(x0 - 2, y0 - 2, x1 + 2, y1 + 2, widget.size);
  }

  /// How near to one of the player's own marks a tap goes to it, and from how many tiles across the shown world on (in a
  /// smaller one the land beside a city can be hit).
  static const double _nearMark = 24;
  static const int _wide = 512;

  /// After a tap: onto the player's own city or troop it was near.
  void _snap(Offset local, MiniMapFit fit) {
    final e = widget.explored;
    if (!widget.view.held || e.frameMaxX - e.frameMinX <= _wide) return;
    final own = nearestMark([
      for (final b in widget.myBuildings)
        if (b.type == BuildingType.cityCenter) b.position,
      for (final u in widget.myUnits) u.position,
    ], local, (p) => fit.toBox(p.x + 0.5, p.y + 0.5), _nearMark);
    if (own != null) widget.onJump(own);
  }

  void _jump(Offset local, MiniMapFit fit) {
    final (x, y) = fit.toTile(local);
    widget.onJump(Position(x: x.floor(), y: y.floor()));
  }

  @override
  Widget build(BuildContext context) {
    try {
      _ensureImage();
    } catch (_) {
      // Without synchronous images there is no terrain in the mini map.
    }
    final fit = _fit();
    return Container(
      width: widget.size.width,
      height: widget.size.height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xD9131A24),
        borderRadius: BorderRadius.circular(10),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 10, offset: Offset(0, 3))],
      ),
      // Drawn over the child: a border in the decoration would inset the child
      // by its width and shift the taps by a pixel.
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0x59E3C27E)),
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) => _jump(d.localPosition, fit),
        onTapUp: (d) => _snap(d.localPosition, fit),
        onPanUpdate: (d) => _jump(d.localPosition, fit),
        child: RepaintBoundary(
          child: CustomPaint(
            size: widget.size,
            painter: _MiniMap3DPainter(
              image: _picture.image,
              ix0: _picture.originX,
              iy0: _picture.originY,
              tilesPerPixel: _picture.tilesPerPixel,
              fit: fit,
              view: widget.view,
              myBuildings: widget.myBuildings,
              myUnits: widget.myUnits,
              enemyBuildings: widget.enemyBuildings,
              arrivals: widget.arrivals,
              waiting: widget.waiting,
              explored: widget.explored,
              dots: _dots,
              devicePixelRatio: MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0,
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniMap3DPainter extends CustomPainter {
  final ui.Image? image;
  final int ix0, iy0;

  /// How many tiles a pixel of [image] stands for on each side (more than one for a world wider than the picture).
  final int tilesPerPixel;
  final MiniMapFit fit;
  final MiniMapView view;
  final List<Building> myBuildings;
  final List<Unit> myUnits;
  final List<Building> enemyBuildings;
  final List<Coming> arrivals;
  final List<WaitingUnit> waiting;
  final ExploredArea explored;
  final _MiniMapDots dots;
  final double devicePixelRatio;

  _MiniMap3DPainter({
    required this.dots,
    required this.image,
    required this.ix0,
    required this.iy0,
    required this.tilesPerPixel,
    required this.fit,
    required this.view,
    required this.myBuildings,
    required this.myUnits,
    required this.enemyBuildings,
    required this.arrivals,
    required this.waiting,
    required this.explored,
    required this.devicePixelRatio,
  }) : super(repaint: dots);

  @override
  void paint(Canvas canvas, Size size) {
    final watch = Stopwatch()..start();
    final img = image;
    if (img != null) {
      canvas.save();
      canvas.transform(fit.matrix);
      canvas.drawImageRect(
          img,
          Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
          Rect.fromLTWH(ix0.toDouble(), iy0.toDouble(), (img.width * tilesPerPixel).toDouble(), (img.height * tilesPerPixel).toDouble()),
          Paint()..filterQuality = FilterQuality.none);
      canvas.restore();
    }
    // The dots change with the game only, not with the camera: drawn again
    // only when one of them moved.
    dots.paint(canvas, size, devicePixelRatio, _dotList(), fit);
    // What waits: a hollow grey ring.
    for (final unit in waiting) {
      canvas.drawCircle(
          fit.toBox(unit.place.x + 0.5, unit.place.y + 0.5),
          4,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = const Color(0xFFC9CCD1));
    }
    // What is on its way, in the same forms as on the map.
    for (final coming in arrivals) {
      paintArrivalMark(canvas, fit.toBox(coming.place.x + 0.5, coming.place.y + 0.5), coming.kind, coming.rounds, 14, number: false);
    }
    // What the main view shows.
    var outline = view.corners;
    if (view.bounded && (explored.count > 0 || explored.showAll)) {
      outline = MiniMapView.cut(
          outline,
          Rect.fromLTRB(explored.frameMinX.toDouble(), explored.frameMinY.toDouble(), explored.frameMaxX + 1.0,
              explored.frameMaxY + 1.0));
    }
    if (outline.isNotEmpty && view.held) {
      // In a world seen very wide the frame stays something to see: at least 6 px.
      final shape = Path()..addPolygon([for (final c in outline) fit.toBox(c.dx, c.dy)], true);
      final box = shape.getBounds();
      if (box.longestSide < 6) {
        canvas.drawRect(
            Rect.fromCenter(center: box.center, width: 6, height: 6),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.4
              ..color = const Color(0xFFE3C27E));
      }
    }
    if (outline.isNotEmpty) {
      canvas.drawPath(
        Path()..addPolygon([for (final c in outline) fit.toBox(c.dx, c.dy)], true),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = view.bounded ? 1.0 : 1.4
          ..color = const Color(0xFFE3C27E),
      );
    }
    Ui3dProfile.miniMapUs += watch.elapsedMicroseconds;
  }

  /// The dots in the order they are drawn, as x, y, radius and colour of each
  /// (in the box of the mini map).
  List<double> _dotList() {
    final out = <double>[];
    void dot(Position p, double r, Color c) {
      final o = fit.toBox(p.x + 0.5, p.y + 0.5);
      out
        ..add(o.dx)
        ..add(o.dy)
        ..add(r)
        ..add(c.toARGB32().toDouble());
    }

    for (final b in enemyBuildings) {
      if (!explored.shows(b.position)) continue;
      // Without fog of war every building of every rival is there (a scenario has thousands): only
      // their cities, small, so that the picture of the land stays.
      if (explored.showAll && b.type != BuildingType.cityCenter) continue;
      dot(b.position, explored.showAll ? 1.3 : (b.type == BuildingType.cityCenter ? 3.2 : 1.6), Allies.mark(b.ownerID, const Color(0xFFE5574B)));
    }
    for (final b in myBuildings) {
      dot(b.position, b.type == BuildingType.cityCenter ? 3.2 : 1.6, const Color(0xFF5B9BE6));
    }
    for (final u in myUnits) {
      dot(u.position, 1.5, const Color(0xFFF4F1E8));
    }
    return out;
  }

  @override
  bool shouldRepaint(covariant _MiniMap3DPainter old) =>
      old.image != image ||
      old.tilesPerPixel != tilesPerPixel ||
      old.view.centre != view.centre ||
      !listEquals(old.view.corners, view.corners) ||
      old.devicePixelRatio != devicePixelRatio ||
      old.myUnits != myUnits ||
      old.myBuildings != myBuildings ||
      old.enemyBuildings != enemyBuildings ||
      !listEquals(old.arrivals, arrivals) ||
      !listEquals(old.waiting, waiting) ||
      old.fit.scale != fit.scale;
}

/// The dots of the mini map, kept until a dot moves (or the fit changes).
///
/// Hundreds of units are hundreds of circles, each with its dark outline: more
/// to draw for the screen in every frame than the rest of the map's corner.
/// What the dots show is kept by what is in it, not by the lists it came in
/// (a game that plays on makes new lists all the time). A picture of them,
/// first; once they have stayed as they are for two more paints, or for [settle], an image
/// with a pixel for each pixel of the screen, which is one thing to draw. (A mini map that
/// nothing repaints stays as it was drawn, as a picture of hundreds of circles in every frame
/// of the map, if the image waited for paints alone: so the image is also made, and the mini
/// map told to repaint, a moment after the dots last changed.)
class _MiniMapDots extends ChangeNotifier {
  /// How long the dots stay as they are before they are made into an image on their own.
  static const Duration settle = Duration(milliseconds: 350);
  Timer? _timer;
  bool _disposed = false;

  List<double>? _dots;
  (double, double, double, double, double, double)? _key;
  ui.Picture? _picture;
  ui.Image? _image;
  int _still = 0;
  bool _imagesWork = true;

  void paint(Canvas canvas, Size size, double dpr, List<double> dots, MiniMapFit fit) {
    final key = (fit.scale, fit.tx, fit.ty, dpr, size.width, size.height);
    final old = _dots;
    if ((_image == null && _picture == null) || old == null || _key != key || !_same(old, dots)) {
      _dispose();
      _picture = _record(dots);
      _dots = dots;
      _key = key;
      _still = 0;
      _settleLater(size, dpr);
    } else if (_image == null && _imagesWork && ++_still >= 2) {
      _rasterise(size, dpr);
    }
    final image = _image;
    if (image != null) {
      canvas.drawImageRect(image, Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
          Offset.zero & Size(image.width / dpr, image.height / dpr), Paint()..filterQuality = FilterQuality.none);
    } else if (_picture != null) {
      canvas.drawPicture(_picture!);
    }
  }

  void _settleLater(Size size, double dpr) {
    _timer?.cancel();
    if (!_imagesWork) return;
    _timer = Timer(settle, () {
      _timer = null;
      if (_disposed || _image != null || _picture == null || !_imagesWork) return;
      _rasterise(size, dpr);
      if (_image != null) notifyListeners();
    });
  }

  static ui.Picture _record(List<double> dots) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    for (var i = 0; i < dots.length; i += 4) {
      final o = Offset(dots[i], dots[i + 1]);
      canvas.drawCircle(o, dots[i + 2] + 1, Paint()..color = const Color(0xAA000000));
      canvas.drawCircle(o, dots[i + 2], Paint()..color = Color(dots[i + 3].toInt()));
    }
    return recorder.endRecording();
  }

  void _rasterise(Size size, double dpr) {
    try {
      final flat = ui.PictureRecorder();
      final c = Canvas(flat);
      c.scale(dpr);
      c.drawPicture(_picture!);
      final scaled = flat.endRecording();
      try {
        _image = scaled.toImageSync((size.width * dpr).ceil(), (size.height * dpr).ceil());
      } finally {
        scaled.dispose();
      }
      _picture!.dispose();
      _picture = null;
      Ui3dProfile.miniMapImages++;
    } catch (_) {
      // No images made on the spot here: the picture stays.
      _imagesWork = false;
    }
  }

  static bool _same(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _dispose() {
    _timer?.cancel();
    _timer = null;
    _picture?.dispose();
    _picture = null;
    _image?.dispose();
    _image = null;
  }

  @override
  void dispose() {
    _disposed = true;
    _dispose();
    _dots = null;
    super.dispose();
  }
}
