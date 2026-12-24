import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter/animation.dart' show Curve, Curves;

/// A swipe that keeps the map sliding a little and slows down. Frame-rate
/// independent: the distance covered in a step is the exact integral of an
/// exponential slowdown, so many small steps and one big step agree.
class Glide {
  /// How fast a glide slows down (per second, exponential); as the classic map.
  static const double friction = 4.5;

  /// Fastest start speed (pixels per second) and the speeds below which a swipe
  /// does not glide / a glide ends.
  static const double maxSpeed = 4000;
  static const double startSpeed = 200;
  static const double endSpeed = 15;

  /// A step longer than this is cut (a stalled frame must not throw the map).
  static const double maxStep = 0.05;

  Offset _velocity;

  Glide._(this._velocity);

  /// A glide for a swipe ending at [velocity] (pixels per second); null if the
  /// swipe was too slow.
  static Glide? start(Offset velocity) {
    if (velocity.distance < startSpeed) return null;
    return Glide._(velocity.distance > maxSpeed ? velocity / velocity.distance * maxSpeed : velocity);
  }

  Offset get velocity => _velocity;

  bool get done => _velocity.distance < endSpeed;

  /// Advances by [dt] seconds and returns how far the map moved (pixels).
  Offset step(double dt) {
    final d = dt.clamp(0.0, maxStep).toDouble();
    if (d == 0) return Offset.zero;
    final decay = math.exp(-friction * d);
    final moved = _velocity * ((1 - decay) / friction);
    _velocity *= decay;
    return moved;
  }
}

/// An eased move of the centre from one point to another.
class Flight {
  static const double seconds = 0.6;

  /// A flight over more than this (in tiles) is a jump.
  static const double jumpDistance = 80;

  final Offset from;
  final Offset to;
  final Curve curve;
  double _elapsed = 0;

  Flight(this.from, this.to, {this.curve = Curves.easeInOutCubic});

  bool get done => _elapsed >= seconds;

  /// How far along the eased way it is (0 to 1).
  double get progress => curve.transform(_elapsed / seconds);

  /// The same flight with another end: where it is now ([current]) and its clock stay, so the view goes on without a
  /// stop. Null when it has all but arrived.
  Flight? bentTo(Offset current, Offset end) {
    final t = progress;
    if (t > 0.9) return null;
    return Flight((current - end * t) / (1 - t), end, curve: curve).._elapsed = _elapsed;
  }

  /// Advances by [dt] seconds and returns the new centre.
  Offset step(double dt) {
    _elapsed = math.min(seconds, _elapsed + math.max(0, dt));
    final t = curve.transform(_elapsed / seconds);
    return Offset.lerp(from, to, t)!;
  }

  static bool isFar(Offset from, Offset to) => (to.dx - from.dx).abs() + (to.dy - from.dy).abs() > jumpDistance;
}
