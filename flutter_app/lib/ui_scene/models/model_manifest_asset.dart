import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import 'model_manifest.dart';

/// Asset path of the model manifest, relative to the bundle root.
const String modelManifestAsset = 'assets/models/manifest.json';

/// Loading the manifest from the asset bundle.
///
/// Kept apart from `model_manifest.dart` so that the parser stays plain Dart
/// (the model report runs with `dart run`). Call it as
/// `ModelManifestAsset.load()`; it is the asset-bundle counterpart of
/// `ModelManifest.parse`.
extension ModelManifestAsset on ModelManifest {
  /// Loads and parses `assets/models/manifest.json` from the asset [bundle]
  /// (the root bundle by default).
  static Future<ModelManifest> load({AssetBundle? bundle}) async {
    final text = await (bundle ?? rootBundle).loadString(modelManifestAsset);
    return ModelManifest.parse(text);
  }
}
