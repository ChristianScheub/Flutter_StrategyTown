import 'dart:convert';
import 'dart:typed_data';

import 'byte_io.dart';
import 'map_codec.dart';
import 'region.dart';

/// The region table that follows the chunks of a region layer file (internal to the package; the writer is
/// `MapCodec.encodeRegions`): `{"regions": [{"id", "name", "anchor": [x, y], "color", "strength", "sites": [[name, x, y]]}],
/// "nameOverrides": {name: name}, "namePool": [name]}`; every key but `id`, `name` and `regions` is optional.
({List<Region> regions, Map<String, String> nameOverrides, List<String> namePool}) readRegionTable(Uint8List bytes, int at) {
  final r = ByteReader(bytes, at);
  final text = r.text32();
  if (r.at != bytes.length) throw MapFormatError('the file has ${bytes.length - r.at} bytes after its region table');
  try {
    final json = jsonDecode(text) as Map<String, dynamic>;
    return (
      regions: [for (final e in (json['regions'] as List? ?? const [])) _regionFromJson(e as Map<String, dynamic>)],
      nameOverrides: {for (final e in (json['nameOverrides'] as Map<String, dynamic>? ?? const {}).entries) e.key: e.value as String},
      namePool: [for (final e in (json['namePool'] as List? ?? const [])) e as String],
    );
  } on FormatException catch (e) {
    throw MapFormatError('the region table is not valid JSON (${e.message})');
  } on TypeError {
    throw MapFormatError('the region table does not have the expected shape');
  } on RangeError {
    throw MapFormatError('the region table does not have the expected shape');
  }
}

Region _regionFromJson(Map<String, dynamic> j) {
  final anchor = j['anchor'] as List?;
  return Region(
    id: j['id'] as String,
    name: j['name'] as String,
    anchorX: anchor == null ? null : anchor[0] as int,
    anchorY: anchor == null ? null : anchor[1] as int,
    color: j['color'] as int?,
    strength: (j['strength'] as int?) ?? 0,
    sites: [for (final s in (j['sites'] as List? ?? const [])) RegionSite((s as List)[0] as String, s[1] as int, s[2] as int)],
  );
}

/// One region as `encodeRegions` writes it.
Map<String, Object?> regionToJson(Region r) => {
      'id': r.id,
      'name': r.name,
      if (r.anchorX != null) 'anchor': [r.anchorX, r.anchorY],
      if (r.color != null) 'color': r.color,
      if (r.strength != 0) 'strength': r.strength,
      if (r.sites.isNotEmpty) 'sites': [for (final s in r.sites) [s.name, s.x, s.y]],
    };
