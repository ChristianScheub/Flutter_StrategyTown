import 'dart:ui' show Offset;

import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:game_core/game_core.dart';

import '../../widgets/map_controller.dart';
import 'map_camera.dart';
import 'scene_reveal.dart';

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

  /// Keeps what is selected free of the panels (null: jumps go straight to their tile).
  final SceneReveal? reveal;

  /// From a place on the map's own picture to the screen (null: the map has no place on the screen yet).
  final Offset? Function(Offset)? toScreen;

  late final Offset? Function(Position) _point = _onPoint;

  CameraHandover(this.controller, this.camera, {this.onMove, this.reveal, this.toScreen}) {
    controller.pointOf = _point;
    controller.panBy = _pan;
    controller.zoomBy = _zoomBy;
    controller.closeOverlay = null;
    controller.jumpToPosition = _jump;
    controller.show = reveal?.show ?? _jump;
    controller.reveal = reveal?.reveal;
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

  Offset? _onPoint(Position p) {
    final x = p.x.toDouble(), y = p.y.toDouble();
    final local = camera.screenOf(Offset(x, y), camera.heightAt?.call(x, y) ?? 0, at: camera.center);
    return local == null ? null : toScreen?.call(local);
  }

  void _onJump(Position p) {
    // (the same place as a jump that waits for its panels: that one flies there)
    if (reveal?.queue.waitsFor(p) ?? false) return;
    reveal?.sentAway();
    if (_age.elapsed < settle) {
      camera.jumpTo(p);
    } else {
      camera.flyTo(p);
    }
  }

  /// Zooms and goes to [p] so that it stands [lift] pixels above the middle; without a [duration] at once.
  void _onView(Position p, {required double zoom, double lift = 0, Duration? duration}) {
    reveal?.sentAway();
    camera.setControllerZoom(zoom);
    camera.stopMotion();
    final from = camera.center;
    camera.jumpTo(p);
    camera.panByScreen(Offset(0, -lift));
    // (with reduced motion it stays where it is set down, exactly: a flight ends on a whole tile)
    if (duration == null || SceneMapCamera.reducedMotion) return;
    final to = camera.center;
    camera.center = from;
    camera.flyTo(Position(x: to.dx.round(), y: to.dy.round()));
  }

  void _onPan(Offset delta) {
    reveal?.playerMoved();
    onMove?.call();
    camera.stopMotion();
    camera.panByScreen(delta);
  }

  void _onZoomBy(double factor) {
    reveal?.playerMoved();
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
        controller.reveal = null;
        controller.setZoom = null;
        if (identical(controller.flyToView, _view)) controller.flyToView = null;
        if (identical(controller.panBy, _pan)) controller.panBy = null;
        if (identical(controller.zoomBy, _zoomBy)) controller.zoomBy = null;
        if (identical(controller.pointOf, _point)) controller.pointOf = null;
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
