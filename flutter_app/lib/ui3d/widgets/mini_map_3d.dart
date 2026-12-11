import 'dart:typed_data';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../widgets/mini_map.dart' show ExploredArea;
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
    final key = Object.hash(e.count, e.minX, e.maxX, e.minY, e.maxY, identityHashCode(widget.map));
    if (key == _imageKey && _image != null) return;
    final w = e.maxX - e.minX + 1, h = e.maxY - e.minY + 1;
    if (w <= 0 || h <= 0 || w > 4096 || h > 4096) return;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    // One pixel per tile, a square point on its pixel (exactly the pixel a
    // 1x1 rectangle there fills); the tiles of one colour in one call: a call
    // per tile cost more than everything else of a new round on large maps.
    final byColour = <Color, List<double>>{};
    for (final p in e.tiles) {
      final colour = _colors[widget.map.getTile(p).type] ?? const Color(0xFF555555);
      (byColour[colour] ??= [])
        ..add(p.x - e.minX + 0.5)
        ..add(p.y - e.minY + 0.5);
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
    _ix0 = e.minX;
    _iy0 = e.minY;
  }

  MiniMapFit _fit() {
    final e = widget.explored;
    final c = widget.camera;
    var x0 = c.centerX - 12, x1 = c.centerX + 12, y0 = c.centerY - 12, y1 = c.centerY + 12;
    if (e.count > 0) {
      x0 = x0 < e.minX ? x0 : e.minX.toDouble();
      y0 = y0 < e.minY ? y0 : e.minY.toDouble();
      x1 = x1 > e.maxX + 1 ? x1 : e.maxX + 1.0;
      y1 = y1 > e.maxY + 1 ? y1 : e.maxY + 1.0;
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

  _MiniMap3DPainter({
    required this.image,
    required this.ix0,
    required this.iy0,
    required this.fit,
    required this.camera,
    required this.myBuildings,
    required this.myUnits,
    required this.enemyBuildings,
    required this.explored,
    required this.dots,
  });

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
    // The dots change with the game only, not with the camera: drawn once.
    canvas.drawPicture(dots.of(
        [enemyBuildings, myBuildings, myUnits, explored, explored.count, fit.scale, fit.tx, fit.ty], _dots));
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

  void _dots(Canvas canvas) {
    void dot(Position p, double r, Color c) {
      final o = fit.toBox(p.x + 0.5, p.y + 0.5);
      canvas.drawCircle(o, r + 1, Paint()..color = const Color(0xAA000000));
      canvas.drawCircle(o, r, Paint()..color = c);
    }

    for (final b in enemyBuildings) {
      if (!explored.contains(b.position)) continue;
      dot(b.position, b.type == BuildingType.cityCenter ? 3.2 : 1.6, const Color(0xFFE5574B));
    }
    for (final b in myBuildings) {
      dot(b.position, b.type == BuildingType.cityCenter ? 3.2 : 1.6, const Color(0xFF5B9BE6));
    }
    for (final u in myUnits) {
      dot(u.position, 1.5, const Color(0xFFF4F1E8));
    }
  }

  @override
  bool shouldRepaint(covariant _MiniMap3DPainter old) =>
      old.image != image ||
      old.camera.centerX != camera.centerX ||
      old.camera.centerY != camera.centerY ||
      old.camera.zoom != camera.zoom ||
      old.camera.viewport != camera.viewport ||
      old.myUnits != myUnits ||
      old.myBuildings != myBuildings ||
      old.enemyBuildings != enemyBuildings ||
      old.fit.scale != fit.scale;
}

/// The dots of the mini map as a picture, made again only when what it
/// shows changed (the lists, what is explored, the fit).
class _MiniMapDots {
  List<Object?>? _key;
  ui.Picture? _picture;

  ui.Picture of(List<Object?> key, void Function(Canvas canvas) draw) {
    final old = _key;
    final picture = _picture;
    if (picture != null && old != null && _same(old, key)) return picture;
    picture?.dispose();
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder));
    _key = key;
    return _picture = recorder.endRecording();
  }

  static bool _same(List<Object?> a, List<Object?> b) {
    for (var i = 0; i < a.length; i++) {
      final x = a[i], y = b[i];
      if (x is num ? x != y : !identical(x, y)) return false;
    }
    return true;
  }

  void dispose() {
    _picture?.dispose();
    _picture = null;
  }
}
