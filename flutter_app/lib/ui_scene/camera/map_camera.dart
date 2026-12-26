import 'dart:ui' show Offset, Size;

import 'package:flutter/foundation.dart' show ChangeNotifier, Listenable;
import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:flutter/semantics.dart' show SemanticsBinding;
import 'package:game_core/game_core.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'camera_motion.dart';
import 'view_geometry.dart';
import 'view_volume.dart';

/// The view of the realistic map as other parts (minimap, zoom buttons) see it.
abstract interface class MapCamera {
  /// The tile in the middle of the screen.
  Position get centerTile;

  /// 1 = default distance, 2 = twice as close.
  double get zoom;

  /// Notifies when centre or zoom change.
  Listenable get changes;

  /// A smooth flight to a tile.
  void flyTo(Position tile);

  /// Sets the zoom (clamped).
  void setZoom(double zoom);

  /// Multiplies the zoom by [factor] (clamped).
  void zoomBy(double factor);

  /// The tile under a screen point (null if none, e.g. the sky).
  Position? tileAt(Offset screenPoint);

  /// The corners of the ground the view shows, round the screen from the top
  /// left, in tile coordinates (tile x covers x to x + 1); empty before the view
  /// has a size.
  List<Offset> get groundCorners;
}

/// The real camera of the realistic map: a perspective camera over the ground,
/// looking down at the centre tile (see [ViewGeometry]). All the maths is pure;
/// the map view feeds it the view size, the HUD insets and the time ([tick]),
/// and reads [lookAt] and [eye] to place the engine camera.
class SceneMapCamera extends ChangeNotifier implements MapCamera {
  SceneMapCamera({Position start = const Position(x: 0, y: 0), double zoom = 1, this.heightAt})
      : _center = Offset(start.x.toDouble(), start.y.toDouble()),
        _zoom = ViewGeometry.clampZoom(zoom);

  /// The player asks for less motion: then no move of the game's own flies, the view stands there at once. (Their own
  /// swipe still glides.)
  static bool get reducedMotion => SemanticsBinding.instance.disableAnimations;

  /// The ground height (x, z -> y) for tile picking; null: a flat sea-level ground.
  double Function(double x, double z)? heightAt;

  Offset _center;
  double _zoom;
  Size _size = Size.zero;
  EdgeInsets _insets = EdgeInsets.zero;
  Flight? _flight;
  Glide? _glide;

  /// The size of the view in pixels and the HUD insets (set on layout).
  void setView(Size size, EdgeInsets insets) {
    if (size == _size && insets == _insets) return;
    final moved = _size != Size.zero;
    _size = size;
    _insets = insets;
    final wanted = _wantedControllerZoom;
    if (wanted != null && hasView) {
      _wantedControllerZoom = null;
      _zoom = ViewGeometry.clampZoom(ViewGeometry.zoomForController(wanted, size.height));
    }
    if (moved) notifyListeners();
  }

  double? _wantedControllerZoom;

  /// The zoom as the controller counts it (see [ViewGeometry.zoomForController]).
  double get controllerZoom => hasView ? ViewGeometry.controllerZoomFor(_zoom, _size.height) : _wantedControllerZoom ?? _zoom;

  /// Sets the controller's zoom; before the view has a size it is kept until it has one.
  void setControllerZoom(double zoom) {
    if (hasView) {
      setZoom(ViewGeometry.zoomForController(zoom, _size.height));
    } else {
      _wantedControllerZoom = zoom;
    }
  }

  Size get viewSize => _size;

  /// Where the view will stand: the end of the flight under way, else where it is.
  Offset get destination => _flight?.to ?? _center;

  /// Where the world point over tile place [tile] at height [y] is on the screen with the view standing at [at] (null
  /// behind the camera or before the view has a size).
  Offset? screenOf(Offset tile, double y, {required Offset at}) {
    if (!hasView) return null;
    final look = at + ViewGeometry.aimOffset(_size, _insets, _zoom);
    return ViewGeometry.project(vm.Vector3(tile.dx, y, tile.dy), _size, look.dx, look.dy, _zoom);
  }

  /// The place the view must stand at so that what is at [screen] (a point at height [y]) with the view at [at] moves
  /// by [move] on the screen.
  Offset movedBy(Offset at, Offset screen, Offset move, [double y = 0]) {
    final a = ViewGeometry.onPlane(screen, _size, 0, 0, _zoom, y);
    final b = ViewGeometry.onPlane(screen + move, _size, 0, 0, _zoom, y);
    return a == null || b == null ? at : at - (b - a);
  }

  /// Gives the flight under way another end without starting it anew; false when there is none to bend.
  bool bendTo(Offset to) {
    final bent = _flight?.bentTo(_center, to);
    if (bent == null) return false;
    _flight = bent;
    return true;
  }

  bool get gliding => _glide != null;

  void stopGlide() => _glide = null;
  EdgeInsets get insets => _insets;
  bool get hasView => _size.width > 1 && _size.height > 1;

  /// The exact centre (world x, z), not rounded to a tile.
  Offset get center => _center;
  set center(Offset value) {
    if (value == _center) return;
    _center = value;
    notifyListeners();
  }

  @override
  Position get centerTile => Position(x: _center.dx.round(), y: _center.dy.round());

  @override
  double get zoom => _zoom;

  @override
  Listenable get changes => this;

  bool get moving => _flight != null || _glide != null;

  /// The ground point the engine camera aims at (so that the centre appears in
  /// the middle of the free area).
  Offset get aim => hasView ? _center + ViewGeometry.aimOffset(_size, _insets, _zoom) : _center;

  vm.Vector3 get lookAt => vm.Vector3(aim.dx, 0, aim.dy);

  vm.Vector3 get eye => ViewGeometry.eye(aim.dx, aim.dy, _zoom);

  /// What is on the screen now; null before the view has a size.
  ViewVolume? get viewVolume => hasView ? ViewVolume(eye: eye, aspect: _size.width / _size.height) : null;

  @override
  List<Offset> get groundCorners {
    if (!hasView) return const [];
    final at = aim, out = <Offset>[];
    for (final s in [Offset.zero, Offset(_size.width, 0), Offset(_size.width, _size.height), Offset(0, _size.height)]) {
      final p = ViewGeometry.onPlane(s, _size, at.dx, at.dy, _zoom);
      if (p == null) return const [];
      // (world x is the middle of tile x)
      out.add(p + const Offset(0.5, 0.5));
    }
    return out;
  }

  /// How many tiles from the centre to the edge of the view.
  double get viewRadius => ViewGeometry.viewRadius(_zoom);

  @override
  void flyTo(Position tile) => flyToPoint(Offset(tile.x.toDouble(), tile.y.toDouble()));

  /// As [flyTo], to a place between tiles.
  void flyToPoint(Offset to) {
    _glide = null;
    if (!hasView || Flight.isFar(_center, to) || reducedMotion) {
      _flight = null;
      center = to;
      return;
    }
    _flight = Flight(_center, to);
  }

  /// Moves the centre at once (no flight).
  void jumpTo(Position tile) {
    stopMotion();
    center = Offset(tile.x.toDouble(), tile.y.toDouble());
  }

  @override
  void setZoom(double zoom) => _setZoom(ViewGeometry.clampZoom(zoom));

  @override
  void zoomBy(double factor) => _setZoom(ViewGeometry.clampZoom(_zoom * factor));

  void _setZoom(double z) {
    if (z == _zoom) return;
    _zoom = z;
    notifyListeners();
  }

  /// Zooms by [factor] keeping the ground under [focal] (a screen point) in place.
  void zoomAt(Offset focal, double factor) {
    final z = ViewGeometry.clampZoom(_zoom * factor);
    if (z == _zoom) return;
    if (!hasView) {
      _setZoom(z);
      return;
    }
    final before = ViewGeometry.onPlane(focal, _size, aim.dx, aim.dy, _zoom);
    _zoom = z;
    final after = ViewGeometry.onPlane(focal, _size, aim.dx, aim.dy, _zoom);
    if (before != null && after != null) _center += before - after;
    notifyListeners();
  }

  /// Pans so the ground follows a finger that moved by [delta] at [at].
  void panByScreen(Offset delta, [Offset? at]) {
    if (!hasView || delta == Offset.zero) return;
    final g = ViewGeometry.groundDelta(at ?? ViewGeometry.freeCenter(_size, _insets), delta, _size, _zoom);
    _center -= g;
    notifyListeners();
  }

  /// A swipe ends with [velocity] (pixels per second): the map keeps gliding.
  void fling(Offset velocity) {
    _flight = null;
    _glide = Glide.start(velocity);
  }

  void stopMotion() {
    _flight = null;
    _glide = null;
  }

  /// Advances flight and glide by [dt] seconds.
  void tick(double dt) {
    final f = _flight;
    if (f != null) {
      final c = f.step(dt);
      if (f.done) _flight = null;
      center = c;
    }
    final g = _glide;
    if (g != null) {
      final step = g.step(dt);
      if (g.done) _glide = null;
      panByScreen(step);
    }
  }

  @override
  Position? tileAt(Offset screenPoint) {
    if (!hasView) return null;
    final ray = ViewGeometry.ray(screenPoint, _size, aim.dx, aim.dy, _zoom);
    final h = heightAt;
    final hit = ViewGeometry.hitTerrain(ray, h ?? (_, _) => 0.0);
    if (hit == null) return null;
    return Position(x: hit.x.round(), y: hit.z.round());
  }

  /// The world point under a screen point (null: sky); for object picking.
  MapRay rayAt(Offset screenPoint) => ViewGeometry.ray(screenPoint, _size, aim.dx, aim.dy, _zoom);
}
