import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

/// Where the app's map files are bundled (declared once in `pubspec.yaml`; the packer `packages/game_world/tool/pack_maps.dart`
/// writes them).
const String mapAssetFolder = 'assets/maps';

/// The map files out of the app's bundle: what a start or a load of a game on a map file asks for.
Future<Uint8List> loadMapAsset(String assetKey) async {
  final data = await rootBundle.load('$mapAssetFolder/$assetKey');
  return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}

/// The overrides every entry point of the app gives its `ProviderScope`.
List<Override> get appOverrides => [mapBytesLoaderProvider.overrideWithValue(loadMapAsset)];
