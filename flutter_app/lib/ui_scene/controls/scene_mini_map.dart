import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../ui3d/widgets/mini_map_3d.dart' show MiniMapFit;
import '../../widgets/explored_area.dart' show ExploredArea;
import '../camera/map_camera.dart';

/// Terrain colours of the mini map (the same as the classic mini map).
const Map<TileType, Color> _terrainColours = {
  TileType.grass: Color(0xFF7FA35A),
  TileType.forest: Color(0xFF3E6B3A),
  TileType.water: Color(0xFF3C6E9E),
  TileType.mountain: Color(0xFF8C877F),
};

const Color _unknownColour = Color(0xFF555555);

/// The mini map of the realistic map: the known world turned like the main
/// view (a diamond), the part the main view shows as an outline, cities and
/// units as dots. A tap or a drag moves the camera there.
///
/// The terrain is recorded as a picture (one square per tile) only when the
/// known world changes; a frame draws that picture and the marks.
class SceneMiniMap extends StatefulWidget {
  final TileMap map;
  final ExploredArea explored;
  final List<Building> myBuildings;
  final List<Unit> myUnits;
  final List<Building> enemyBuildings;
  final MapCamera camera;
  final Size size;

  const SceneMiniMap({
    super.key,
    required this.map,
    required this.explored,
    required this.myBuildings,
    required this.myUnits,
    required this.enemyBuildings,
    required this.camera,
    this.size = const Size(184, 112),
  });

  /// The side of the view's square on the mini map at zoom 1, in tiles.
  static const double viewTiles = 14;

  /// The tiles the main view shows: a square of [viewTiles] a side at zoom 1,
  /// smaller when zoomed in, larger when zoomed out.
  static Rect viewOf(MapCamera camera) {
    final half = viewTiles / 2 / camera.zoom;
    final c = camera.centerTile;
    return Rect.fromLTRB(c.x + 0.5 - half, c.y + 0.5 - half, c.x + 0.5 + half, c.y + 0.5 + half);
  }

  /// Where tile coordinates land in a box of [size] for the explored area and
  /// the [view] (both are shown).
  static MiniMapFit fitFor(ExploredArea explored, Rect view, Size size) {
    var x0 = view.left, y0 = view.top, x1 = view.right, y1 = view.bottom;
    if (explored.count > 0) {
      x0 = math.min(x0, explored.minX.toDouble());
      y0 = math.min(y0, explored.minY.toDouble());
      x1 = math.max(x1, explored.maxX + 1.0);
      y1 = math.max(y1, explored.maxY + 1.0);
    }
    return MiniMapFit.of(x0 - 2, y0 - 2, x1 + 2, y1 + 2, size);
  }

  @override
  State<SceneMiniMap> createState() => _SceneMiniMapState();
}

class _Mark {
  final Position at;
  final double radius;
  final Color colour;
  const _Mark(this.at, this.radius, this.colour);
}

class _SceneMiniMapState extends State<SceneMiniMap> {
  ui.Picture? _terrain;
  Object? _terrainKey;

  @override
  void dispose() {
    _terrain?.dispose();
    super.dispose();
  }

  void _ensureTerrain() {
    final e = widget.explored;
    if (e.count == 0) return;
    // The map by identity: a map with the same tiles still costs a new picture.
    final key = Object.hash(e.count, e.minX, e.maxX, e.minY, e.maxY, identityHashCode(widget.map));
    if (key == _terrainKey && _terrain != null) return;
    final byColour = <Color, List<double>>{};
    for (final p in e.tiles) {
      final colour = _terrainColours[widget.map.getTile(p).type] ?? _unknownColour;
      (byColour[colour] ??= <double>[])
        ..add(p.x + 0.5)
        ..add(p.y + 0.5);
    }
    // Tile coordinates: the picture is transformed with the fit when it is drawn.
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final paint = Paint()
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.square;
    for (final entry in byColour.entries) {
      paint.color = entry.key;
      canvas.drawRawPoints(ui.PointMode.points, Float32List.fromList(entry.value), paint);
    }
    _terrain?.dispose();
    _terrain = recorder.endRecording();
    _terrainKey = key;
  }

  List<_Mark> _marks() {
    final explored = widget.explored;
    final out = <_Mark>[];
    for (final b in widget.enemyBuildings) {
      if (!explored.contains(b.position)) continue;
      out.add(_Mark(b.position, b.type == BuildingType.cityCenter ? 3.2 : 1.6, const Color(0xFFE5574B)));
    }
    for (final b in widget.myBuildings) {
      out.add(_Mark(b.position, b.type == BuildingType.cityCenter ? 3.2 : 1.6, const Color(0xFF5B9BE6)));
    }
    for (final u in widget.myUnits) {
      out.add(_Mark(u.position, 1.5, const Color(0xFFF4F1E8)));
    }
    return out;
  }

  void _jump(Offset local, MiniMapFit fit) {
    final (x, y) = fit.toTile(local);
    widget.camera.flyTo(Position(x: x.floor(), y: y.floor()));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.camera.changes,
      builder: (context, _) {
        _ensureTerrain();
        final view = SceneMiniMap.viewOf(widget.camera);
        final fit = SceneMiniMap.fitFor(widget.explored, view, widget.size);
        return Container(
          width: widget.size.width,
          height: widget.size.height,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: const Color(0xD9131A24),
            borderRadius: BorderRadius.circular(10),
            boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 10, offset: Offset(0, 3))],
          ),
          // Drawn over the child: a border in the decoration would inset the
          // child by its width and shift the taps by a pixel.
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0x59E3C27E)),
          ),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _jump(d.localPosition, fit),
            onPanUpdate: (d) => _jump(d.localPosition, fit),
            child: RepaintBoundary(
              child: CustomPaint(
                size: widget.size,
                painter: _SceneMiniMapPainter(terrain: _terrain, fit: fit, marks: _marks(), view: view),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SceneMiniMapPainter extends CustomPainter {
  final ui.Picture? terrain;
  final MiniMapFit fit;
  final List<_Mark> marks;
  final Rect view;

  _SceneMiniMapPainter({required this.terrain, required this.fit, required this.marks, required this.view});

  @override
  void paint(Canvas canvas, Size size) {
    final terrain = this.terrain;
    if (terrain != null) {
      canvas.save();
      canvas.transform(fit.matrix);
      canvas.drawPicture(terrain);
      canvas.restore();
    }
    for (final m in marks) {
      final o = fit.toBox(m.at.x + 0.5, m.at.y + 0.5);
      canvas.drawCircle(o, m.radius + 1, Paint()..color = const Color(0xAA000000));
      canvas.drawCircle(o, m.radius, Paint()..color = m.colour);
    }
    // What the main view shows.
    final corners = [view.topLeft, view.topRight, view.bottomRight, view.bottomLeft]
        .map((c) => fit.toBox(c.dx, c.dy))
        .toList();
    canvas.drawPath(
      Path()..addPolygon(corners, true),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0xFFE3C27E),
    );
  }

  @override
  bool shouldRepaint(covariant _SceneMiniMapPainter old) => true;
}
