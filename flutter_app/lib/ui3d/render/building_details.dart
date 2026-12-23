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
