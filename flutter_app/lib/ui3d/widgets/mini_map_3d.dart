import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../widgets/mini_map.dart' show ExploredArea;
import '../hud/nation_view.dart';
import '../camera/iso_camera.dart';
import '../render/profile.dart';

/// The mini map of the 3D map: the known world turned like the main view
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
  final IsoCamera camera;
  final Size size;
  final void Function(Position p) onJump;

  const MiniMap3D({
    super.key,
    required this.map,
    required this.explored,
    required this.myBuildings,
    required this.myUnits,
    required this.enemyBuildings,
    required this.camera,
    required this.onJump,
    this.size = const Size(184, 112),
  });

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
  ui.Image? _image;
  Object? _imageKey;
  int _ix0 = 0, _iy0 = 0;

  static const _colors = {
    TileType.grass: Color(0xFF7FA35A),
    TileType.forest: Color(0xFF3E6B3A),
    TileType.water: Color(0xFF3C6E9E),
    TileType.mountain: Color(0xFF8C877F),
  };

  final _MiniMapDots _dots = _MiniMapDots();

  @override
  void dispose() {
    _image?.dispose();
    _dots.dispose();
    super.dispose();
  }

  void _ensureImage() {
    final e = widget.explored;
    if (e.count == 0) return;
    // The map by identity: hashing its tiles for every frame cost more than
    // drawing the image anew when a map with the same tiles comes along.
    // Without fog of war the whole world is drawn (see ExploredArea.showWorld): only its box
    // and the world matter then, not the map by identity (a building does not change a tile's
    // type, and the map of a game changes with every building).
    final key = e.showAll && e.box != null
        ? Object.hash('all', e.frameMinX, e.frameMaxX, e.frameMinY, e.frameMaxY, widget.map.seed, widget.map.scenario)
        : Object.hash(e.count, e.minX, e.maxX, e.minY, e.maxY, identityHashCode(widget.map));
    if (key == _imageKey && _image != null) return;
    final w = e.frameMaxX - e.frameMinX + 1, h = e.frameMaxY - e.frameMinY + 1;
    if (w <= 0 || h <= 0 || w > 4096 || h > 4096) return;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    // One pixel per tile, a square point on its pixel (exactly the pixel a
    // 1x1 rectangle there fills); the tiles of one colour in one call: a call
    // per tile cost more than everything else of a new round on large maps.
    final byColour = <Color, List<double>>{};
    final tinted = widget.map.scenario != null;
    for (final p in e.shownTiles) {
      var colour = _colors[widget.map.getTile(p).type] ?? const Color(0xFF555555);
      if (tinted) {
        // The countries of the Europe scenario, each in its colour.
        final i = widget.map.nationIndexAt(p.x, p.y);
        if (i >= 0) colour = NationView.tint(colour, i);
      }
      (byColour[colour] ??= [])
        ..add(p.x - e.frameMinX + 0.5)
        ..add(p.y - e.frameMinY + 0.5);
    }
    final paint = Paint()
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.square;
    for (final entry in byColour.entries) {
      paint.color = entry.key;
      canvas.drawRawPoints(ui.PointMode.points, Float32List.fromList(entry.value), paint);
    }
    final pic = recorder.endRecording();
    final img = pic.toImageSync(w, h);
    pic.dispose();
    _image?.dispose();
    _image = img;
    _imageKey = key;
    _ix0 = e.frameMinX;
    _iy0 = e.frameMinY;
  }

  MiniMapFit _fit() {
    final e = widget.explored;
    final c = widget.camera;
    var x0 = c.centerX - 12, x1 = c.centerX + 12, y0 = c.centerY - 12, y1 = c.centerY + 12;
    if (e.count > 0) {
      x0 = x0 < e.frameMinX ? x0 : e.frameMinX.toDouble();
      y0 = y0 < e.frameMinY ? y0 : e.frameMinY.toDouble();
      x1 = x1 > e.frameMaxX + 1 ? x1 : e.frameMaxX + 1.0;
      y1 = y1 > e.frameMaxY + 1 ? y1 : e.frameMaxY + 1.0;
    }
    return MiniMapFit.of(x0 - 2, y0 - 2, x1 + 2, y1 + 2, widget.size);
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
        border: Border.all(color: const Color(0x59E3C27E)),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 10, offset: Offset(0, 3))],
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) => _jump(d.localPosition, fit),
        onPanUpdate: (d) => _jump(d.localPosition, fit),
        child: RepaintBoundary(
          child: CustomPaint(
            size: widget.size,
            painter: _MiniMap3DPainter(
              image: _image,
              ix0: _ix0,
              iy0: _iy0,
              fit: fit,
              camera: widget.camera.copy(),
              myBuildings: widget.myBuildings,
              myUnits: widget.myUnits,
              enemyBuildings: widget.enemyBuildings,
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
  final MiniMapFit fit;
  final IsoCamera camera;
  final List<Building> myBuildings;
  final List<Unit> myUnits;
  final List<Building> enemyBuildings;
  final ExploredArea explored;
  final _MiniMapDots dots;
  final double devicePixelRatio;

  _MiniMap3DPainter({
    required this.dots,
    required this.image,
    required this.ix0,
    required this.iy0,
    required this.fit,
    required this.camera,
    required this.myBuildings,
    required this.myUnits,
    required this.enemyBuildings,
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
      canvas.drawImage(img, Offset(ix0.toDouble(), iy0.toDouble()), Paint()..filterQuality = FilterQuality.none);
      canvas.restore();
    }
    // The dots change with the game only, not with the camera: drawn again
    // only when one of them moved.
    dots.paint(canvas, size, devicePixelRatio, _dotList(), fit);
    // What the main view shows.
    final v = camera.viewport;
    if (v.width > 0) {
      Offset corner(double sx, double sy) {
        final (x, y) = IsoProjection.toWorld(camera.screenToBase(Offset(sx, sy)));
        return fit.toBox(x, y);
      }

      final path = Path()
        ..addPolygon([corner(0, 0), corner(v.width, 0), corner(v.width, v.height), corner(0, v.height)], true);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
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
      dot(b.position, explored.showAll ? 1.3 : (b.type == BuildingType.cityCenter ? 3.2 : 1.6), const Color(0xFFE5574B));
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
      old.camera.centerX != camera.centerX ||
      old.camera.centerY != camera.centerY ||
      old.camera.zoom != camera.zoom ||
      old.camera.viewport != camera.viewport ||
      old.devicePixelRatio != devicePixelRatio ||
      old.myUnits != myUnits ||
      old.myBuildings != myBuildings ||
      old.enemyBuildings != enemyBuildings ||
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
