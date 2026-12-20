import 'scene_debug.dart';
import '../models/model_library.dart';
import '../models/model_manifest.dart';
import '../models/model_manifest_asset.dart';
import '../models/model_table.dart';
import '../models/objects_layer.dart';
import '../overlays/tile_marks_layer.dart';
import '../overlays/overlays_layers.dart';
import '../props/props_layer.dart';
import '../scene_layer.dart';
import '../terrain/ground_recipe.dart';
import '../terrain/terrain_layer.dart';
import '../walls/walls_layer.dart';

/// Lets the objects layer read the model table.
class _TableLookup implements ModelLookup {
  final ModelTable table;
  const _TableLookup(this.table);

  @override
  ModelEntry? lookup(String kind, {int? era, int tier = 1}) => table.lookup(kind, era: era, tier: tier);
}

/// The layers of the realistic map, from the ground up. Each package adds its
/// layer here (one line); the order is the order of [SceneLayer.attach]. Reads the
/// model manifest, so it is asynchronous.
Future<List<SceneLayer>> buildSceneLayers() async {
  final manifest = await ModelManifestAsset.load();
  final table = ModelTable(manifest.entries);
  final library = SceneModelLibrary(manifest);
  return [
    TerrainLayer(baker: RecipeGroundBaker()),
    if (!SceneDebug.off('noprops')) PropsLayer(),
    ObjectsLayer(library: library, table: _TableLookup(table)),
    WallsLayer(library: library, table: _TableLookup(table)),
    TileMarksLayer(),
    ...overlayLayers(),
  ];
}
