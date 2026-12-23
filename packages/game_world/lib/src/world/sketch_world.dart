import 'world_frame.dart';
import 'world_gen.dart';
import 'world_source.dart';

/// A small world drawn by hand, one character per tile, row by row from the top. Every tile is exactly what the
/// sketch says (nothing is generated on it); everything outside the sketch is sea.
///
/// `.` grass, `~` water, `^` mountain, `I` mountain with iron, `f` forest with wood, `s` stone, `w` wild food.
final class SketchWorld extends WorldSource {
  SketchWorld(this.rows)
      : assert(rows.isNotEmpty),
        frame = WorldFrame(originX: 0, originY: 0, width: rows.first.length, height: rows.length) {
    for (var y = 0; y < rows.length; y++) {
      if (rows[y].length != frame.width) throw ArgumentError('row $y of the sketch has ${rows[y].length} tiles, not ${frame.width}');
      for (var x = 0; x < rows[y].length; x++) {
        if (!_legend.containsKey(rows[y][x])) throw ArgumentError('unknown tile "${rows[y][x]}" at $x,$y of the sketch');
      }
    }
  }

  final List<String> rows;

  @override
  final WorldFrame frame;

  static const Map<String, GroundKind> _legend = {
    '.': GroundKind.grass,
    '~': GroundKind.water,
    '^': GroundKind.mountain,
    'I': GroundKind.iron,
    'f': GroundKind.forest,
    's': GroundKind.stone,
    'w': GroundKind.food,
  };

  @override
  GroundKind groundAt(int x, int y) => frame.contains(x, y) ? _legend[rows[y][x]]! : GroundKind.water;

  @override
  int kindAt(int x, int y) => groundAt(x, y) == GroundKind.water ? WorldKind.sea : WorldKind.land;
}
