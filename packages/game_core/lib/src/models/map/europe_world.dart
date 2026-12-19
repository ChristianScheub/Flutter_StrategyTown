import 'europe_raster.dart';
import 'world_gen.dart';
import 'world_source.dart';

/// The fixed map of the Europe scenario as the water layer of a [TileMap]:
/// the sea where the raster has sea (and everywhere outside it), land where it
/// has a country or free land. No rivers or lakes. Mountains, forests and
/// resources on the land are the ordinary generator's, as in the realistic world.
class EuropeWorld implements WorldSource {
  EuropeWorld._();

  /// The one map; the raster behind it is decoded when it is first asked.
  static final EuropeWorld instance = EuropeWorld._();

  @override
  int kindAt(int x, int y) => EuropeRaster.instance.isLand(x, y) ? WorldKind.land : WorldKind.sea;

  /// The index in `europeNations` of the country at the tile, or -1.
  int nationIndexAt(int x, int y) => EuropeRaster.instance.nationIndexAt(x, y);
}
