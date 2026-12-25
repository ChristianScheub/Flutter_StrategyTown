import 'dart:ui' show Offset, Rect;

import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/semantics.dart' show SemanticsBinding;
import 'package:game_core/game_core.dart';

import '../../ui3d/widgets/game_map_3d.dart' show GameMap3DState, afterPanels;
import '../../widgets/map_controller.dart';
import 'map_camera.dart';
import 'view_geometry.dart';

/// Connects the camera to the game's [GameMapController] and hands the view over
/// when the map style is switched in the running game.
///
/// Both renderers share the controller: each sets its `jumpToPosition` and
/// `setZoom` while it is on screen. A renderer that is replaced passes its place
/// and zoom to whoever has taken the controller over (the classic map does this
/// in its own dispose), and so does this link. If the other map is not there yet
/// (the 3D map waits a frame for its engine) the view waits in
/// [GameMapController.leftView]. The controller's zoom (1 = default, 0.1 to 2.5)
/// means the same size on the screen on both maps.
class CameraHandover {

  /// For the first moments after the link is made, a jump is a jump (the map
  /// that started takes over the place of the one that left; no flight).
  static const Duration settle = Duration(seconds: 1);

  final GameMapController controller;
  final SceneMapCamera camera;
  final Stopwatch _age = Stopwatch()..start();

  late final void Function(Position) _jump = _onJump;
  late final void Function(double) _zoom = _onZoom;
  bool _released = false;

  /// Told when the player moves the view through the controller.
  final void Function()? onMove;

  late final void Function(Offset) _pan = _onPan;
  late final void Function(double) _zoomBy = _onZoomBy;
  late final void Function(Position, {required double zoom, double lift, Duration? duration}) _view = _onView;

  /// Where the panels of the screen cover the map.
  final List<Rect> Function()? covered;

  CameraHandover(this.controller, this.camera, {this.onMove, this.covered}) {
    controller.panBy = _pan;
    controller.zoomBy = _zoomBy;
    controller.closeOverlay = null;
    controller.jumpToPosition = _jump;
    controller.show = _show;
    // (this map cannot tell where a tile is: it jumps to it)
    controller.reveal = null;
    controller.setZoom = _zoom;
    // This map has no place for a tile on the screen to tell (the classic map's closure must not outlive it).
    controller.screenOf = null;
    controller.flyToView = _view;
    final left = controller.leftView;
    if (left != null) {
      controller.leftView = null;
      camera.setControllerZoom(left.zoom);
      camera.jumpTo(left.tile);
    }
  }

  void _onJump(Position p) {
    if (_age.elapsed < settle) {
      camera.jumpTo(p);
    } else {
      camera.flyTo(p);
    }
  }

  /// A jump of the engine ("Find settler", "Go to city"): goes to [p], and once the panels of what it selected are
  /// there, moves it out from under them. Without a flight where the person asked for no motion.
  void _show(Position p) {
    final still = SemanticsBinding.instance.disableAnimations;
    still ? camera.jumpTo(p) : _jump(p);
    afterPanels(() {
      final panels = covered?.call() ?? const <Rect>[];
      if (_released || !camera.hasView || panels.isEmpty) return;
      // The player, or another jump, has taken the view elsewhere in the meantime.
      if (camera.destination != Offset(p.x.toDouble(), p.y.toDouble())) return;
      final at = ViewGeometry.freeCenter(camera.viewSize, camera.insets);
      final shift = GameMap3DState.keepClearShift([at], panels, at, camera.viewSize);
      if (shift == Offset.zero) return;
      final from = camera.center;
      camera.jumpTo(p);
      camera.panByScreen(-shift);
      if (still || _age.elapsed < settle) return;
      final to = camera.center;
      camera.center = from;
      camera.flyToPoint(to);
    });
  }

  /// Zooms and goes to [p] so that it stands [lift] pixels above the middle; without a [duration] at once.
  void _onView(Position p, {required double zoom, double lift = 0, Duration? duration}) {
    camera.setControllerZoom(zoom);
    camera.stopMotion();
    final from = camera.center;
    camera.jumpTo(p);
    camera.panByScreen(Offset(0, -lift));
    if (duration == null) return;
    final to = camera.center;
    camera.center = from;
    camera.flyTo(Position(x: to.dx.round(), y: to.dy.round()));
  }

  void _onPan(Offset delta) {
    onMove?.call();
    camera.stopMotion();
    camera.panByScreen(delta);
  }

  void _onZoomBy(double factor) {
    onMove?.call();
    camera.stopMotion();
    camera.zoomBy(factor);
  }

  void _onZoom(double z) => camera.setControllerZoom(z);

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
    final zoom = camera.controllerZoom.clamp(0.1, 2.5).toDouble();
    void finish() {
      if (owns) {
        controller.leftView = (tile: tile, zoom: zoom);
        controller.jumpToPosition = null;
        controller.show = null;
        controller.setZoom = null;
        if (identical(controller.flyToView, _view)) controller.flyToView = null;
        if (identical(controller.panBy, _pan)) controller.panBy = null;
        if (identical(controller.zoomBy, _zoomBy)) controller.zoomBy = null;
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
