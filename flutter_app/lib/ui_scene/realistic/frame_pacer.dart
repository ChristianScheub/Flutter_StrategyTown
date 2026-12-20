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

  double _lastActive = -1e9;

  FramePacer({this.idleFps = 15, this.holdSeconds = 1.5});

  /// The player did something at [now] (seconds on any steady clock).
  void wake(double now) => _lastActive = now;

  /// The frame rate limit at [now]: null for every display frame, else frames per second.
  double? capAt(double now, {required bool moving, required bool busy}) {
    if (idleFps <= 0 || moving || busy) {
      if (moving || busy) _lastActive = now;
      return null;
    }
    return now - _lastActive > holdSeconds ? idleFps : null;
  }
}

/// [ratio] limited to [max] (0 or less: no limit).
double capPixelRatio(double ratio, double max) => max > 0 && ratio > max ? max : ratio;
