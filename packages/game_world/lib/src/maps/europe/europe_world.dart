import '../../world/relief_layer.dart';
import '../../world/world_frame.dart';
import '../../world/world_gen.dart';
import '../../world/world_source.dart';
import 'europe_data.dart';
import 'europe_raster.dart';

/// The fixed map of the Europe scenario as the water layer of a `TileMap`:
/// the sea where the raster has sea (and everywhere outside it), the big rivers
/// (with fords, tiles that can be walked) and lakes of the real map, land
/// elsewhere. The real mountain ranges are the [relief]; the forests and
/// resources on the rest of the land are the ordinary generator's.
class EuropeWorld extends WorldSource {
  const EuropeWorld._();

  /// The one map; the raster behind it is decoded when it is first asked.
  static final EuropeWorld instance = EuropeWorld._();

  @override
  int kindAt(int x, int y) {
    final r = EuropeRaster.instance;
    if (!r.isLand(x, y)) return WorldKind.sea;
    return switch (r.waterAt(x, y)) {
      1 => WorldKind.river,
      2 => WorldKind.lake,
      3 => WorldKind.ford,
      _ => WorldKind.land,
    };
  }

  @override
  final WorldFrame frame = const WorldFrame(
      originX: europeOriginX, originY: europeOriginY, width: europeWidth, height: europeHeight, kmPerTile: europeKmPerTile);

  /// The real mountain ranges (the Alps, the Pyrenees, ...), from the raster.
  @override
  ReliefLayer get relief => EuropeRaster.instance;

  @override
  int nationIndexAt(int x, int y) => EuropeRaster.instance.nationIndexAt(x, y);
}
