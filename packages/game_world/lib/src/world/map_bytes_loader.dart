import 'dart:typed_data';

/// Where the bytes of a map file come from: the app passes `rootBundle`, tools and tests a loader that reads a
/// folder. [assetKey] is the file name (see `MapAssets`).
typedef MapBytesLoader = Future<Uint8List> Function(String assetKey);

/// The names of the map files (one flat folder): the terrain map of a land and the region layers over it.
abstract final class MapAssets {
  static String terrainKey(String mapId) => '$mapId.terrain.bin';
  static String regionsKey(String mapId, String layerId) => '$mapId.$layerId.regions.bin';
}
