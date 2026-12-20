// Writes the map files of the interim built-in maps (today only Europe) into the folder the app bundles:
//
//   dart run tool/pack_maps.dart [folder]       (default: flutter_app/assets/maps of the repository)
//
// The files are committed; `test/map_assets_test.dart` fails when they are not what this tool writes (a change of the data
// that was not packed), and when they do not decode to the built-in world.
import 'dart:io';

import 'package:game_world/game_world.dart';
import 'package:game_world/io.dart';

Future<void> main(List<String> args) async {
  final folder = args.isNotEmpty ? args.first : (await FileMapLoader.inRepository()).folder;
  Directory(folder).createSync(recursive: true);
  for (final (mapId, layerId) in builtInFiles) {
    final packed = MapPacker.pack(
      mapId: mapId,
      world: Maps.worldOf(mapId),
      layer: Maps.layerOf(layerId),
      meta: const {'tool': 'game_world/tool/pack_maps.dart', 'source': 'the built-in data of the map'},
    );
    File('$folder/${MapAssets.terrainKey(mapId)}').writeAsBytesSync(packed.terrain);
    File('$folder/${MapAssets.regionsKey(mapId, layerId)}').writeAsBytesSync(packed.regions);
    stdout.writeln('$mapId: ${packed.terrain.length} bytes of terrain, $layerId: ${packed.regions.length} bytes of regions -> $folder');
  }
}

/// The built-in maps and their layers that have files.
const builtInFiles = [(Maps.europe, Maps.europeModern)];
