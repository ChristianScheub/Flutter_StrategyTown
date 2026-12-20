/// Decides how many frames per second the realistic map renders.
///
/// A still map (nothing touched, the camera at rest, nothing loading) looks the
/// same at 15 frames per second as at 60 and costs a quarter of the graphics
/// work. Anything the player does (touch, drag, zoom, a camera flight) or any
/// loading (terrain, plants, models) gives the full rate back at once, and it
/// stays for [holdSeconds] after the last activity so a swipe never stutters.
class FramePacer {
  /// Frames per second when idle; 0 switches the idle limit off.
  final double idleFps;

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

  FramePacer({this.idleFps = 15, this.holdSeconds = 1.5, this.fastFps = 5, this.fastChanges = 3, this.fastWindow = 4});

  /// The game state shown changed at [now] (a round passed, something moved).
  void noteChange(double now) {
    _changes.add(now);
    if (_changes.length > 32) _changes.removeAt(0);
  }

  bool _fast(double now) {
    if (fastFps <= 0) return false;
    return _changes.where((t) => now - t <= fastWindow).length >= fastChanges;
  }

  /// The player did something at [now] (seconds on any steady clock).
  void wake(double now) => _lastActive = now;

  /// The frame rate limit at [now]: null for every display frame, else frames per second.
  double? capAt(double now, {required bool moving, required bool busy}) {
    if (moving || busy) {
      _lastActive = now;
      return null;
    }
    if (idleFps <= 0) return null;
    if (now - _lastActive <= holdSeconds) return null;
    return _fast(now) ? fastFps : idleFps;
  }
}

/// [ratio] limited to [max] (0 or less: no limit).
double capPixelRatio(double ratio, double max) => max > 0 && ratio > max ? max : ratio;
