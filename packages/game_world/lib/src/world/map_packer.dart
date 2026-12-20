import 'dart:typed_data';

import 'map_codec.dart';
import 'region_layer.dart';
import 'world_frame.dart';
import 'world_source.dart';

/// Writes a world that is in memory as map files (see [MapCodec]): the one packer behind every source of map data. A source
/// (the interim Dart data of Europe today, the output of the map pipeline tomorrow) hands over the world and the layer; the
/// packer reads every tile of the frame and encodes the terrain file and the region layer file bound to it.
abstract final class MapPacker {
  /// The terrain file of [world] ([frame] is its extent) and the region layer file of [layer] over it.
  static ({Uint8List terrain, Uint8List regions}) pack({
    required String mapId,
    required WorldSource world,
    required RegionLayer layer,
    Map<String, Object?> meta = const {},
  }) {
    final frame = world.frame ?? layer.frame;
    final cells = frame.width * frame.height;
    final kinds = Uint8List(cells), mountains = Uint8List(cells);
    final ids = Uint16List(cells);
    final relief = world.relief;
    var i = 0;
    for (var y = frame.minY; y <= frame.maxY; y++) {
      for (var x = frame.minX; x <= frame.maxX; x++, i++) {
        kinds[i] = world.kindAt(x, y);
        if (relief != null && relief.isMountain(x, y)) mountains[i] = 1;
        ids[i] = layer.rasterAt(x, y);
      }
    }
    final terrain = MapCodec.encodeTerrain(id: mapId, frame: frame, kinds: kinds, mountains: mountains, meta: meta);
    final regions = MapCodec.encodeRegions(
      id: layer.id,
      terrainId: mapId,
      terrainHash: MapCodec.readHeader(terrain).contentHash,
      frame: _same(frame, layer.frame) ? frame : layer.frame,
      rasterIds: ids,
      regions: layer.regions,
      nameOverrides: layer.nameOverrides,
      namePool: layer.namePool,
      meta: meta,
    );
    return (terrain: terrain, regions: regions);
  }

  static bool _same(WorldFrame a, WorldFrame b) => a == b;
}
