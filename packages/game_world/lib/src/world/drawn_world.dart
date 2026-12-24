import 'drawn_map.dart';
import 'world_frame.dart';
import 'world_gen.dart';
import 'world_source.dart';

/// The world of a [DrawnMap]: every tile is exactly what the map says (nothing is generated on it) and everything outside
/// its frame is sea.
final class DrawnWorld extends WorldSource {
  DrawnWorld(this.map) : frame = map.frame;

  final DrawnMap map;

  @override
  final WorldFrame frame;

  @override
  GroundKind groundAt(int x, int y) =>
      frame.contains(x, y) ? DrawnMap.legend[map.rows[y - frame.originY][x - frame.originX]]! : GroundKind.water;

  @override
  int kindAt(int x, int y) {
    final ground = groundAt(x, y);
    return ground == GroundKind.water || ground == GroundKind.fish ? WorldKind.sea : WorldKind.land;
  }
}
