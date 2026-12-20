import '../../world/region.dart';
import '../../world/region_layer.dart';
import 'europe_data.dart';
import 'europe_raster.dart';
import 'europe_world.dart';

/// The countries of Europe today as a region layer (interim, until Phase M turns the Europe data into map files):
/// the table of `europeNations` and the raster of `EuropeRaster`, whose ids are those of a layer (0 sea, 1 free
/// land, 2 + index a country). The strength of a country is its gross domestic product.
RegionLayer buildEuropeModernLayer(String id, String terrainId) => RegionLayer(
      id: id,
      terrainId: terrainId,
      frame: EuropeWorld.instance.frame,
      regions: [
        for (final n in europeNations)
          Region(
            id: n.id,
            name: n.name,
            anchorX: n.capital.x,
            anchorY: n.capital.y,
            strength: n.gdp,
            sites: [for (final s in n.sites) RegionSite(s.name, s.x, s.y)],
          ),
      ],
      rasterAt: EuropeRaster.instance.idAt,
    );
