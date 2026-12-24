/// Draws the map of a mission: a field of grass with the sea around it, then patches on it. See `SketchWorld` for
/// the characters.
final class Sketch {
  Sketch(int width, int height)
      : _rows = [
          for (var y = 0; y < height; y++)
            [for (var x = 0; x < width; x++) x == 0 || y == 0 || x == width - 1 || y == height - 1 ? '~' : '.'],
        ];

  final List<List<String>> _rows;

  Sketch _fill(String tile, int left, int top, int right, int bottom) {
    for (var y = top; y <= bottom; y++) {
      for (var x = left; x <= right; x++) {
        _rows[y][x] = tile;
      }
    }
    return this;
  }

  Sketch grass(int l, int t, [int? r, int? b]) => _fill('.', l, t, r ?? l, b ?? t);
  Sketch water(int l, int t, [int? r, int? b]) => _fill('~', l, t, r ?? l, b ?? t);
  Sketch mountain(int l, int t, [int? r, int? b]) => _fill('^', l, t, r ?? l, b ?? t);
  Sketch iron(int l, int t, [int? r, int? b]) => _fill('I', l, t, r ?? l, b ?? t);
  Sketch forest(int l, int t, [int? r, int? b]) => _fill('f', l, t, r ?? l, b ?? t);
  Sketch stone(int l, int t, [int? r, int? b]) => _fill('s', l, t, r ?? l, b ?? t);
  Sketch food(int l, int t, [int? r, int? b]) => _fill('w', l, t, r ?? l, b ?? t);

  List<String> get rows => [for (final row in _rows) row.join()];
}
