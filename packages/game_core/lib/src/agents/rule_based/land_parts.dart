import '../../models/map/position.dart';
import '../../models/map/tile_map.dart';

/// Which tiles are joined by land (walkable tiles and dams), as far as it is cheap to know: the parts of the map that are
/// walked through once and kept. It answers whether a search of the land distances could find a way at all, however far
/// it looks. Good for as long as the same tiles can be walked on and the same dams stand (the caller's to watch, see
/// [clear]).
class LandParts {
  /// Tile key to the number of its part; [_open] for a part too large to walk through.
  final Map<int, int> _part = {};
  static const _open = 0;
  int _parts = 0;

  /// The most tiles of one part that are walked through: an island or a small continent.
  static const largest = 60000;

  void clear() {
    _part.clear();
    _parts = 0;
  }

  /// True only when no way by land leads from [from] to [goal] (or to a tile next to it). False where there is one, where
  /// both lie on parts too large to tell, and on a generated world, which has no end.
  bool cutOff(TileMap map, Set<int> dams, Position from, Position goal) {
    if (map.frame == null || (from.x == goal.x && from.y == goal.y)) return false;
    // A search steps only on land (and starts at the goal, whatever that is).
    if (!_land(map, dams, from.x, from.y)) return true;
    final own = _partOf(map, dams, from.x, from.y);
    for (final (dx, dy) in const [(0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)]) {
      final x = goal.x + dx, y = goal.y + dy;
      if (_land(map, dams, x, y) && _partOf(map, dams, x, y) == own) return false;
    }
    return true;
  }

  static int _key(int x, int y) => (x + 16384) * 32768 + (y + 16384);

  static bool _land(TileMap map, Set<int> dams, int x, int y) =>
      map.isWalkableAt(x, y) || dams.isNotEmpty && dams.contains(_key(x, y));

  int _partOf(TileMap map, Set<int> dams, int x, int y) {
    final known = _part[_key(x, y)];
    if (known != null) return known;
    var part = ++_parts;
    final xs = [x], ys = [y];
    _part[_key(x, y)] = part;
    for (var head = 0; head < xs.length && part != _open; head++) {
      for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final nx = xs[head] + dx, ny = ys[head] + dy;
        final k = _key(nx, ny);
        final there = _part[k];
        if (there == part) continue;
        // Joined to a part found too large before, or too large itself.
        if (there == _open || (xs.length >= largest && _land(map, dams, nx, ny))) {
          part = _open;
          break;
        }
        if (!_land(map, dams, nx, ny)) continue;
        _part[k] = part;
        xs.add(nx);
        ys.add(ny);
      }
    }
    if (part == _open) {
      for (var i = 0; i < xs.length; i++) {
        _part[_key(xs[i], ys[i])] = _open;
      }
    }
    return part;
  }
}
