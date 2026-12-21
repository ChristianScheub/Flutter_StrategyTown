import 'dart:math' as math;

/// Decides how many frames per second the realistic map renders.
///
/// A still map (nothing touched, the camera at rest, nothing loading) looks the
/// same at 10 frames per second as at 60 and costs a sixth of the graphics
/// work (waves and turning sails are all that moves, and they stay smooth at 10).
/// If nothing in it moves by itself either (no water in view, no turning
/// parts, no walking units, no pulsing marks) it is a still picture and a few
/// frames per second are enough to notice a change from outside. Anything the
/// player does (touch, drag, zoom, a camera flight) or any loading (terrain,
/// plants, models) gives the full rate back at once, and it stays for
/// [holdSeconds] after the last activity so a swipe never stutters.
class FramePacer {
  /// Frames per second when idle; 0 switches the idle limit off.
  final double idleFps;

  /// Frames per second when idle and nothing in the map moves by itself; 0 uses [idleFps].
  final double staticFps;

  /// Seconds the full rate stays after the last activity.
  final double holdSeconds;

  /// Frames per second while rounds run fast on their own (computer players or
  /// autopilot) and the player does nothing: the main thread then needs its time
  /// for the game, and a map that renders at its full cost slows the rounds down.
  /// 0 switches this limit off.
  final double fastFps;

  /// Game changes within [fastWindow] seconds that count as fast rounds.
  final int fastChanges;
  final double fastWindow;

  double _lastActive = -1e9;
  final List<double> _changes = [];

  FramePacer({
    this.idleFps = 10,
    this.staticFps = 3,
    this.holdSeconds = 1.5,
    this.fastFps = 5,
    this.fastChanges = 3,
    this.fastWindow = 4,
  });

  /// The game state shown changed at [now] (a round passed, something moved).
  void noteChange(double now) {
    _changes.add(now);
    if (_changes.length > 32) _changes.removeAt(0);
  }

  /// Whether rounds run fast on their own at [now] (see [fastFps]).
  bool fastRounds(double now) => _fast(now);

  bool _fast(double now) {
    if (fastFps <= 0) return false;
    return _changes.where((t) => now - t <= fastWindow).length >= fastChanges;
  }

  /// The player did something at [now] (seconds on any steady clock).
  void wake(double now) => _lastActive = now;

  /// The fast-round rate for frames that take [frameSeconds] at full speed: slow frames
  /// get fewer per second, so drawing takes about a quarter of the main thread and the
  /// rest is left to the game; never above [fastFps] and never below 1.5.
  double fastRate(double frameSeconds) {
    if (frameSeconds <= 0 || fastFps <= 0) return fastFps;
    final quarter = 0.25 / frameSeconds; // frames per second that take a quarter of the time
    return math.min(fastFps, math.max(1.5, quarter));
  }

  /// The frame rate limit at [now]: null for every display frame, else frames per second.
  /// [frameSeconds] is how long a frame takes at full speed (0 when unknown); [animating] says
  /// whether anything in the map moves by itself (the default keeps the idle rate).
  double? capAt(double now, {required bool moving, required bool busy, bool animating = true, double frameSeconds = 0}) {
    if (moving || busy) {
      _lastActive = now;
      return null;
    }
    if (idleFps <= 0) return null;
    if (now - _lastActive <= holdSeconds) return null;
    final rest = !animating && staticFps > 0 ? math.min(idleFps, staticFps) : idleFps;
    return _fast(now) ? math.min(rest, fastRate(frameSeconds)) : rest;
  }
}

/// [ratio] limited to [max] (0 or less: no limit).
double capPixelRatio(double ratio, double max) => max > 0 && ratio > max ? max : ratio;

/// Renders the map with fewer pixels while the camera moves and with all of them once it has been still for a moment.
///
/// A moving picture hides a softer image, and a frame costs about as much as the pixels it has: a 1.5 ratio instead of 2
/// is 44 % fewer pixels. [scale] is the share of the pixel ratio used in motion (1 turns it off); the change happens
/// [settleSeconds] after the last movement, so a short pause between two drags does not flip back and forth.
class MotionScale {
  MotionScale({this.scale = 1, this.settleSeconds = 0.5});

  final double scale;
  final double settleSeconds;
  double _lastMove = -1e9;

  /// The player moved or zoomed the camera at time [now] (seconds).
  void moved(double now) => _lastMove = now;

  /// A frame that took this long (seconds) counts as a stall of the main thread, not as a pause of the player.
  static const double stallSeconds = 0.25;

  /// A frame that took [seconds] ended at [now]. When a movement was going on as it began, the input of the stall time has
  /// not been handled yet, so the movement is not over: without this a stall longer than the settle time would switch back to
  /// the full ratio (a new set of render targets, another stall) and again to the low one when the input arrives.
  void stalled(double now, double seconds) {
    if (now - seconds - _lastMove < settleSeconds) _lastMove = now;
  }

  /// The factor for the pixel ratio at [now]; [flying] is true while the camera glides or flies on its own.
  double factorAt(double now, {required bool flying}) => scale < 1 && (flying || now - _lastMove < settleSeconds) ? scale : 1;
}
