import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:game_core/game_core.dart';

import '../../widgets/game_map.dart' show GameMapController;
import 'map_camera.dart';

/// Connects the camera to the game's [GameMapController] and hands the view over
/// when the map style is switched in the running game.
///
/// Both renderers share the controller: each sets its `jumpToPosition` and
/// `setZoom` while it is on screen. A renderer that is replaced passes its place
/// and zoom to whoever has taken the controller over (the classic map does this
/// in its own dispose), and so does this link, so the other renderer starts at
/// the same place and zoom. The zoom is the controller's flat-map zoom
/// (1 = default, 0.1 to 2.5); the camera's zoom uses the same scale, so a
/// default view stays a default view.
class CameraHandover {
  /// The controller zoom (flat map) for a camera zoom and back.
  static double toControllerZoom(double cameraZoom) => cameraZoom.clamp(0.1, 2.5).toDouble();
  static double fromControllerZoom(double controllerZoom) => controllerZoom;

  /// For the first moments after the link is made, a jump is a jump (the map
  /// that started takes over the place of the one that left; no flight).
  static const Duration settle = Duration(seconds: 1);

  final GameMapController controller;
  final SceneMapCamera camera;
  final Stopwatch _age = Stopwatch()..start();

  late final void Function(Position) _jump = _onJump;
  late final void Function(double) _zoom = _onZoom;
  bool _released = false;

  CameraHandover(this.controller, this.camera) {
    controller.jumpToPosition = _jump;
    controller.setZoom = _zoom;
    // This map has no place for a tile on the screen to tell (the classic map's closure must not outlive it).
    controller.screenOf = null;
  }

  void _onJump(Position p) {
    if (_age.elapsed < settle) {
      camera.jumpTo(p);
    } else {
      camera.flyTo(p);
    }
  }

  void _onZoom(double z) => camera.setZoom(fromControllerZoom(z));

  /// True while the controller still holds this link's callbacks.
  bool get owns => identical(controller.jumpToPosition, _jump) && identical(controller.setZoom, _zoom);

  /// Ends the link. If another map took over the controller meanwhile, it is
  /// told where this view was; otherwise the callbacks are cleared. [later]
  /// runs the step after the frame (the other map attaches in this frame);
  /// the default is a post-frame callback.
  void release({void Function(void Function())? later}) {
    if (_released) return;
    _released = true;
    final tile = camera.centerTile;
    final zoom = toControllerZoom(camera.zoom);
    void finish() {
      if (owns) {
        controller.jumpToPosition = null;
        controller.setZoom = null;
        return;
      }
      controller.setZoom?.call(zoom);
      controller.jumpToPosition?.call(tile);
    }

    if (later != null) {
      later(finish);
    } else {
      SchedulerBinding.instance.addPostFrameCallback((_) => finish());
    }
  }
}
