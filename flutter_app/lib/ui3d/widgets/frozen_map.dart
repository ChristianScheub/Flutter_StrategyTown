// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// The layers of the map kept as one image while the map stands still, so that a frame made for something else (the busy ring
/// of the end-turn button, a number in a panel) draws that image instead of all the map's shapes again: a browser keeps no
/// picture of a layer, and every frame would have the map drawn anew.
///
/// The image is made again after every build of the map and whenever one of [changes] tells; it is not made while the camera
/// moves, nor where its pixels would not fall on the screen's (then the layers are painted as ever). It shows what the layers
/// would paint.
class FrozenMap {
  final SnapshotController controller = SnapshotController();
  List<Listenable?> _changes = const [];
  (double, double, double)? _camera;

  void _again() => controller.clear();

  /// To be called in every build of the map: [still] as the map is now, [camera] where it looks, [size] and [pixelRatio] of
  /// the screen it is drawn on.
  void update(
      {required bool still,
      required (double, double, double) camera,
      required Size size,
      required double pixelRatio,
      required List<Listenable?> changes}) {
    if (!_same(changes)) {
      _forget();
      _changes = changes;
      for (final c in changes) {
        c?.addListener(_again);
      }
    }
    bool whole(double v) => (v * pixelRatio - (v * pixelRatio).round()).abs() < 1e-6;
    final moved = camera != _camera;
    _camera = camera;
    controller.clear();
    controller.allowSnapshotting = still && !moved && !size.isEmpty && whole(size.width) && whole(size.height);
  }

  bool _same(List<Listenable?> changes) {
    if (changes.length != _changes.length) return false;
    for (var i = 0; i < changes.length; i++) {
      if (!identical(changes[i], _changes[i])) return false;
    }
    return true;
  }

  void _forget() {
    for (final c in _changes) {
      c?.removeListener(_again);
    }
    _changes = const [];
  }

  void dispose() {
    _forget();
    controller.dispose();
  }
}
