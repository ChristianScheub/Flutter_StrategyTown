import 'package:flutter/foundation.dart' show ValueNotifier;

import 'scene_debug.dart';
import 'scene_warm_up.dart';
import '../models/marks_layer.dart';
import '../models/model_manifest.dart';
import '../models/model_table.dart';
import '../models/objects/badge_plan.dart';
import '../models/objects_layer.dart';
import '../quality/quality_profile.dart';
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
Future<List<SceneLayer>> buildSceneLayers(
    {ValueNotifier<List<PlacedBadge>>? badges, QualityProfile quality = QualityProfile.high}) async {
  final kit = await SceneWarmUp.kit();
  final table = kit.table;
  final library = kit.library;
  return [
    if (!SceneDebug.off('noterrain'))
      TerrainLayer(
        baker: RecipeGroundBaker(),
        textureSize: quality.groundTexture,
        coarseSize: quality.groundCoarse,
        fineRadius: quality.fineRadius,
        cacheBytes: quality.groundCacheBytes,
      ),
    if (!SceneDebug.off('noprops'))
      PropsLayer(
        farFrom: quality.farPlantDistance,
        smallShare: quality.smallPlants,
        bushShare: quality.bushes,
        shadows: quality.plantShadows,
      ),
    if (!SceneDebug.off('noobjects'))
      ObjectsLayer(
          library: library, table: _TableLookup(table), badges: badges, unitShadows: quality.unitShadows),
    WallsLayer(library: library, table: _TableLookup(table)),
    TileMarksLayer(),
    MarksLayer(library: library, table: _TableLookup(table)),
    ...overlayLayers(),
  ];
}
