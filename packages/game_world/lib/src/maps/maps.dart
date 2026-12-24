import '../world/map_bytes_loader.dart';
import '../world/map_not_loaded_error.dart';
import '../world/region_layer.dart';
import '../world/world_catalog.dart';
import '../world/world_source.dart';
import 'europe/europe_regions.dart';
import 'europe/europe_world.dart';

/// The one plain way from an id to a world or a region layer: first the table of the built-in maps (today only the
/// interim Dart data of Europe), then the maps loaded from files (see [WorldCatalog]). The engine asks here when it
/// builds a map from an id, so the world layer never imports a map and nothing has to be registered before the first
/// map is made.
abstract final class Maps {
  /// The id of the map of Europe and of its region layer of the countries today.
  static const String europe = 'europe', europeModern = 'europe_modern';

  static final Map<String, WorldSource> _builtIn = {europe: EuropeWorld.instance};
  static final RegionLayer _europeModern = buildEuropeModernLayer(europeModern, europe);

  /// Adds a world made in code (the sketched maps of the missions); from then on it counts as built in, so nothing
  /// is loaded for it.
  static void register(String mapId, WorldSource world) => _builtIn[mapId] = world;

  /// Whether [mapId] names a built-in map.
  static bool isBuiltIn(String mapId) => _builtIn.containsKey(mapId);

  /// Whether [layerId] names a built-in region layer.
  static bool isBuiltInLayer(String layerId) => layerId == europeModern;

  /// Whether [mapId] is built in or has been loaded.
  static bool has(String mapId) => isBuiltIn(mapId) || WorldCatalog.terrain(mapId) != null;

  /// The world of the map [mapId]. Throws a [MapNotLoadedError] for a map that is neither built in nor loaded.
  static WorldSource worldOf(String mapId) => _builtIn[mapId] ?? WorldCatalog.terrain(mapId) ?? (throw MapNotLoadedError(mapId));

  /// The region layer [layerId]. Throws a [MapNotLoadedError] for a layer that is neither built in nor loaded.
  static RegionLayer layerOf(String layerId) =>
      (isBuiltInLayer(layerId) ? _europeModern : null) ?? WorldCatalog.layer(layerId) ?? (throw MapNotLoadedError(layerId, what: 'region layer'));

  /// The layer a game on the map [mapId] uses while the game does not say (interim: the countries of Europe on the
  /// map of Europe; it goes when `GameState.scenario` carries the layer id). Null: the map has none.
  static String? defaultLayerOf(String mapId) => mapId == europe ? europeModern : null;

  /// Loads the map [mapId] and its layer [layerId] from files through [loader] (see [WorldCatalog.ensureLoaded]). A
  /// built-in map and its built-in layers need nothing and return at once; a built-in map has no layer in a file.
  static Future<void> ensureLoaded(String mapId, {String? layerId, required MapBytesLoader loader}) {
    if (isBuiltIn(mapId)) {
      if (layerId != null && !isBuiltInLayer(layerId)) return Future.error(MapNotLoadedError(layerId, what: 'region layer'));
      return Future.value();
    }
    return WorldCatalog.ensureLoaded(mapId, layerId: layerId, loader: loader);
  }
}
