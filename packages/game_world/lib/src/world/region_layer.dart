import 'dart:typed_data';

import 'chunked_plane.dart';
import 'map_codec.dart';
import 'region.dart';
import 'region_table.dart';
import 'world_frame.dart';

/// The politics of a map: which region every tile belongs to, and what is known about each region.
///
/// A layer has exactly the frame and the resolution of the terrain map it is made for ([terrainId]); a
/// scenario or a date (modern borders, 1914, 1250) is one layer, so a land with several scenarios has one
/// terrain map and several layers. It lives below the engine because engine code that runs during play
/// (the names of cities) reads it.
final class RegionLayer {
  RegionLayer({
    required this.id,
    required this.terrainId,
    required this.frame,
    required this.regions,
    required int Function(int x, int y) rasterAt,
    this.nameOverrides = const {},
    this.namePool = const [],
    this.terrainHash = 0,
    this.contentHash = 0,
  })  : _rasterAt = rasterAt,
        _byId = {for (var i = 0; i < regions.length; i++) regions[i].id: i};

  /// A layer read from the bytes of a region layer file (see [MapCodec]); the chunks of the raster are decoded
  /// when a tile in them is first asked for.
  factory RegionLayer.fromBytes(Uint8List bytes, {int cacheLimit = ChunkedPlane.defaultCacheLimit}) {
    final h = MapCodec.readHeader(bytes);
    if (h.kind != MapCodec.kindRegions) throw MapFormatError('not a region layer file');
    late final int limit; // set when the table, which follows the chunks, has been read
    final located = ChunkedPlane.read(bytes, h, planesPerChunk: 1, wide: true, cacheLimit: cacheLimit, verify: (chunk) {
      for (final v in chunk) {
        if (v >= limit && v > freeLand) throw MapFormatError('a tile belongs to the region $v, but the table has ${limit - firstRegion} regions');
      }
    });
    final table = readRegionTable(bytes, located.end);
    limit = firstRegion + table.regions.length;
    final plane = located.planes.single;
    return RegionLayer(
      id: h.id,
      terrainId: h.terrainId,
      terrainHash: h.terrainHash,
      contentHash: h.contentHash,
      frame: h.frame,
      regions: table.regions,
      rasterAt: plane.valueAt,
      nameOverrides: table.nameOverrides,
      namePool: table.namePool,
    );
  }

  /// What the raster says about a tile that no region owns, and about free land.
  static const int none = 0, freeLand = 1;

  /// The raster id of the first region (region `i` has the raster id `firstRegion + i`).
  static const int firstRegion = 2;

  final String id;

  /// The terrain map this layer is made for, and that file's content hash (0 for a built-in layer).
  final String terrainId;
  final int terrainHash;

  /// The content hash of the file this layer was read from (0 for a built-in layer).
  final int contentHash;
  final WorldFrame frame;
  final List<Region> regions;

  /// Names that replace the real name of a site in this layer (Constantinople for Istanbul), by the plain name.
  final Map<String, String> nameOverrides;

  /// Names for the cities founded later, in place of the English pool of the engine (empty: use the engine's).
  final List<String> namePool;

  final int Function(int x, int y) _rasterAt;
  final Map<String, int> _byId;

  /// The raster id of the tile ([x], [y]): [none], [freeLand] or `firstRegion + index`.
  int rasterAt(int x, int y) => frame.contains(x, y) ? _rasterAt(x, y) : none;

  /// The index in [regions] of the region that owns the tile, or -1 (sea, free land, outside the frame).
  int regionIndexAt(int x, int y) {
    final r = rasterAt(x, y);
    return r < firstRegion ? -1 : r - firstRegion;
  }

  /// The index of the region with this id, or -1.
  int indexOf(String regionId) => _byId[regionId] ?? -1;

  /// The name a site of this layer is shown with: the override when there is one.
  String nameOfSite(RegionSite site) => nameOverrides[site.name] ?? site.name;
}
