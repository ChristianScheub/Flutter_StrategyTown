import 'dart:async';

import '../../services/settings_service.dart';
import '../map_style.dart';
import '../models/model_library.dart';
import '../models/model_manifest_asset.dart';
import '../models/model_table.dart';
import '../quality/map_quality.dart';
import '../quality/session_watch.dart';
import '../props/props_layer.dart';
import 'scene_debug.dart';
import 'scene_support.dart';

/// What the realistic map needs that does not depend on the game: the model manifest and table and the library
/// that holds the loaded models. It lives as long as the app, so leaving the map and coming back finds all models ready.
class SceneKit {
  final ModelTable table;
  final SceneModelLibrary library;

  SceneKit(this.table, this.library);
}

/// Gets the realistic map ready before the game is: the engine's shaders, all building and plant models and their
/// textures are loaded in the background, a little at a time, while the player is still in the menus. None of it depends on
/// the map, the country or the number of opponents. The map then finds everything in memory.
class SceneWarmUp {
  SceneWarmUp._();

  static Future<SceneKit>? _kit;
  static Future<void>? _warm;

  /// The manifest, table and model library of the app (made on the first call).
  static Future<SceneKit> kit() => _kit ??= () async {
        final manifest = await ModelManifestAsset.load();
        return SceneKit(ModelTable(manifest.entries), SceneModelLibrary(manifest));
      }();

  /// Waits a moment so the app can draw and handle input between two models.
  static Future<void> _pause() => Future<void>.delayed(const Duration(milliseconds: 4));

  /// Starts the warm-up (once); the returned future ends when everything is loaded. Never throws.
  static Future<void> start() => _warm ??= _run();

  /// Starts the warm-up when the player's saved map style is the realistic one (nothing is loaded for the classic map).
  static Future<void> startIfRealistic() async {
    if (SceneDebug.off('warmup')) return;
    try {
      if (await SettingsService.loadMapStyle() == MapStyle.realistic.name) await start();
    } catch (_) {
      // The map loads what it needs itself.
    }
  }

  static Future<void> _run() async {
    final sw = Stopwatch()..start();
    LifeMark? mark;
    try {
      final quality = MapQualityControl.instance;
      await quality.ensureLoaded();
      await SceneSupport.ensure();
      // Loading everything is when a page runs out of memory: a death here must lower the level too.
      mark = LifeMark(quality);
      await mark.started;
      final kit = await SceneWarmUp.kit();
      // Buildings and units first (what the player sees first), then the plants. A weak device loads only what the map
      // shows: every model kept costs memory it does not have.
      // Models of one era only are loaded when the map first shows them: with a set per era, all of them at once would be
      // hundreds of megabytes.
      if (quality.profile.preloadModels) {
        await kit.library.preload([for (final e in kit.table.entries) if (e.era == null) e.id], pause: _pause);
      }
      await PropsLayer.warmUp(pause: _pause);
    } catch (_) {
      // The map loads what it needs itself.
    } finally {
      mark?.dispose();
    }
    // ignore: avoid_print
    if (SceneDebug.showFps) print('startup warm-up done after ${sw.elapsedMilliseconds} ms');
  }
}
