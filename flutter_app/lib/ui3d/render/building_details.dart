part of 'models.dart';

/// The fine work on the buildings: stone courses, planks, tiles and windows.
/// Each call draws all its lines as one path, so the detail costs one draw.
extension _BuildingDetails on ModelPainter {
  void _lines(Canvas canvas, Path path, Color c, double w) {
    _line
      ..color = c
      ..strokeWidth = w;
    canvas.drawPath(path, _line);
  }

  void _segment(Path path, Offset a, Offset b) => path
    ..moveTo(a.dx, a.dy)
    ..lineTo(b.dx, b.dy);

  /// Level joints round the two faces of a box that are seen (stone courses
  /// or planks), every [step] base pixels.
  void _courses(Canvas canvas, _Iso o, double ax, double ay, double h, {double z0 = 0, double step = 3.2}) {
    if (!_fine) return;
    final path = Path();
    for (var z = z0 + step; z < z0 + h - 1; z += step) {
      _segment(path, o.p(-ax, ay, z), o.p(ax, ay, z));
      _segment(path, o.p(ax, ay, z), o.p(ax, -ay, z));
    }
    _lines(canvas, path, const Color(0x2E241C14), 0.5);
  }

  /// Small dark windows with a light sill, spread over both seen faces from
  /// height [z]: [front] of them on the lit one, [side] on the shaded one.
  void _windows(Canvas canvas, _Iso o, double ax, double ay, double z, {int front = 2, int side = 2, double tall = 3.6}) {
    if (!_fine) return;
    final panes = Path(), sills = Path();
    void pane(Offset a, Offset b) {
      panes.addPolygon([a, b, b.translate(0, -tall * o.s), a.translate(0, -tall * o.s)], true);
      _segment(sills, a, b);
    }

    for (var i = 0; i < front; i++) {
      final x = -ax + 2 * ax * (i + 0.5) / front;
      pane(o.p(x - 0.022, ay + 0.002, z), o.p(x + 0.022, ay + 0.002, z));
    }
    for (var i = 0; i < side; i++) {
      final y = -ay + 2 * ay * (i + 0.5) / side;
      pane(o.p(ax + 0.002, y + 0.022, z), o.p(ax + 0.002, y - 0.022, z));
    }
    _p
      ..style = PaintingStyle.fill
      ..color = const Color(0xFF2E3336);
    canvas.drawPath(panes, _p);
    _lines(canvas, sills, const Color(0xB3E6DCC4), 0.7);
  }

  /// Rows of tiles on a roof slope between its eaves [a]-[b] and its top
  /// [c]-[d] (the same point twice for a hip).
  void _tiles(Canvas canvas, Offset a, Offset b, Offset c, Offset d, {int rows = 3}) {
    if (!_fine) return;
    final path = Path();
    for (var i = 1; i <= rows; i++) {
      final f = i / (rows + 1);
      _segment(path, Offset.lerp(a, c, f)!, Offset.lerp(b, d, f)!);
    }
    _lines(canvas, path, const Color(0x3D140C08), 0.55);
  }
}
