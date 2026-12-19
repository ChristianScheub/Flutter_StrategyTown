import 'europe_raster.dart';
import 'world_gen.dart';
import 'world_source.dart';

/// The fixed map of the Europe scenario as the water layer of a [TileMap]:
/// the sea where the raster has sea (and everywhere outside it), the big rivers
/// (with fords, tiles that can be walked) and lakes of the real map, land
/// elsewhere. The real mountain ranges are [isMountain]; the forests and
/// resources on the rest of the land are the ordinary generator's.
class EuropeWorld implements WorldSource {
  EuropeWorld._();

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

  /// Whether the tile is part of a real mountain range.
  bool isMountain(int x, int y) => EuropeRaster.instance.isMountain(x, y);

  /// The index in `europeNations` of the country at the tile, or -1.
  int nationIndexAt(int x, int y) => EuropeRaster.instance.nationIndexAt(x, y);
}
