import 'drawn_map.dart';
import 'world_frame.dart';
import 'world_gen.dart';
import 'world_source.dart';

/// The world of a [DrawnMap]. Inside the map every tile is exactly what the map says (nothing is generated on it).
///
/// Without [outsideSeed] everything outside is sea and the world ends with the map's frame. With it the world is endless:
/// outside the map lies the generated world of that seed, as in a free game, and the world has no frame. In the [ring]
/// round the map the coast is carried on from the map's edge, so that no straight cut shows; only the kind of a tile (sea
/// or land) comes from the edge there, its forests and finds are the generator's.
final class DrawnWorld extends WorldSource {
  DrawnWorld(this.map, {int? outsideSeed})
      : _outside = outsideSeed == null ? null : WorldGen(outsideSeed),
        _seed = outsideSeed ?? 0;

  final DrawnMap map;
  final WorldGen? _outside;
  final int _seed;

  /// How far round the map its edge still shows, in tiles.
  static const int ring = 8;

  /// Whether the world goes on beyond the map.
  bool get endless => _outside != null;

  @override
  WorldFrame? get frame => endless ? null : map.frame;

  @override
  GroundKind? groundAt(int x, int y) => map.frame.contains(x, y) || !endless ? map.groundAt(x, y) : null;

  @override
  int kindAt(int x, int y) {
    final frame = map.frame;
    final outside = _outside;
    if (outside == null || frame.contains(x, y)) return _kindOfMap(x, y);
    final ex = x.clamp(frame.minX, frame.maxX), ey = y.clamp(frame.minY, frame.maxY);
    final dx = (x - ex).abs(), dy = (y - ey).abs();
    final d = dx > dy ? dx : dy;
    // The nearer the map, the likelier its edge wins over the generator.
    if (d <= ring && _smooth(x, y) * (ring + 1) < ring + 1 - d) return _kindOfMap(ex, ey);
    return outside.kindAt(x, y);
  }

  int _kindOfMap(int x, int y) {
    final ground = map.groundAt(x, y);
    return ground == GroundKind.water || ground == GroundKind.fish ? WorldKind.sea : WorldKind.land;
  }

  /// A value from 0 to 1 that changes slowly from tile to tile (given on a grid of 4 tiles and interpolated), so that the
  /// coast of the ring has no specks. Whole numbers until the last division: the same on the web.
  double _smooth(int x, int y) {
    final gx = (x / 4).floor(), gy = (y / 4).floor();
    final fx = x - gx * 4, fy = y - gy * 4;
    final top = _lattice(gx, gy) * (4 - fx) + _lattice(gx + 1, gy) * fx;
    final bottom = _lattice(gx, gy + 1) * (4 - fx) + _lattice(gx + 1, gy + 1) * fx;
    return (top * (4 - fy) + bottom * fy) / 16000;
  }

  int _lattice(int x, int y) {
    var h = (x * 374761 + y * 668265 + (_seed % 2147483629) * 31 + 4099) % 2147483629;
    h = (h * 48271 + 11) % 2147483629;
    h = h ^ (h >> 15);
    h = (h * 16807 + 7) % 2147483629;
    return h % 1001;
  }
}
