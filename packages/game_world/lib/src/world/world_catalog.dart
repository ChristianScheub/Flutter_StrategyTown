import 'map_bytes_loader.dart';
import 'map_codec.dart';
import 'map_not_loaded_error.dart';
import 'raster_world.dart';
import 'region_layer.dart';

/// The maps that have been loaded from files (process-wide; the built-in maps are not here, see `Maps`).
///
/// A game that uses a map file calls [ensureLoaded] first (the start adapter, the load of a save, a tool);
/// everything after that reads the maps synchronously through `Maps.worldOf` and `Maps.layerOf`. A load is
/// memoised: two callers that ask for the same file share one read, and a load that failed can be tried again.
abstract final class WorldCatalog {
  static final Map<String, RasterWorld> _terrains = {};
  static final Map<String, RegionLayer> _layers = {};
  static final Map<String, Future<void>> _once = {};

  // Raised by reset: a load that started before it must not write into the maps after it.
  static int _epoch = 0;

  /// The loaded terrain map [mapId], or null.
  static RasterWorld? terrain(String mapId) => _terrains[mapId];

  /// The loaded region layer [layerId], or null.
  static RegionLayer? layer(String layerId) => _layers[layerId];

  /// Loads the terrain map [mapId] and, when given, its region layer [layerId], through [loader]. Throws a
  /// [MapFormatError] for a file that is damaged or does not belong together with its terrain map.
  static Future<void> ensureLoaded(String mapId, {String? layerId, required MapBytesLoader loader}) async {
    await _memo('map:$mapId', () => _loadTerrain(mapId, loader));
    if (layerId != null) await _memo('layer:$mapId.$layerId', () => _loadLayer(mapId, layerId, loader));
  }

  /// Forgets everything that was loaded (for tests; the engine never unloads a map).
  static void reset() {
    _epoch++;
    _terrains.clear();
    _layers.clear();
    _once.clear();
  }

  static Future<void> _memo(String key, Future<void> Function() load) => _once[key] ??= () async {
        try {
          await load();
        } catch (_) {
          _once.remove(key);
          rethrow;
        }
      }();

  static Future<void> _loadTerrain(String mapId, MapBytesLoader loader) async {
    final epoch = _epoch;
    final world = RasterWorld.fromBytes(await loader(MapAssets.terrainKey(mapId)));
    if (world.id != mapId) throw MapFormatError('the file of the map "$mapId" holds the map "${world.id}"');
    if (epoch == _epoch) _terrains[mapId] = world;
  }

  static Future<void> _loadLayer(String mapId, String layerId, MapBytesLoader loader) async {
    final epoch = _epoch;
    final terrain = _terrains[mapId] ?? (throw MapNotLoadedError(mapId));
    final layer = RegionLayer.fromBytes(await loader(MapAssets.regionsKey(mapId, layerId)));
    final taken = _layers[layerId];
    if (taken != null && taken.terrainId != mapId) throw MapFormatError('the layer id "$layerId" is already used by a layer of the map "${taken.terrainId}"');
    if (layer.id != layerId) throw MapFormatError('the file of the layer "$layerId" holds the layer "${layer.id}"');
    if (layer.terrainId != mapId) throw MapFormatError('the layer "$layerId" is made for the map "${layer.terrainId}", not for "$mapId"');
    if (layer.terrainHash != terrain.contentHash) throw MapFormatError('the layer "$layerId" was made for another version of the map "$mapId"');
    if (layer.frame != terrain.frame) throw MapFormatError('the layer "$layerId" does not have the frame of the map "$mapId"');
    if (epoch == _epoch) _layers[layerId] = layer;
  }
}
