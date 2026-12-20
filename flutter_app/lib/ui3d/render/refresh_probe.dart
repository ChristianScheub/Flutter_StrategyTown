import 'dart:math' as math;

/// Tells a fast screen (about 105 Hz and up) from a normal one by the gaps
/// between the frames of a ticker.
///
/// Every frame repaints the whole map, so a map that follows a 120 Hz screen
/// does twice the work of one on a 60 Hz screen for a movement the eye cannot
/// tell apart much. On such a screen the map paces itself to about 60 frames a
/// second (see `GameMap3DState._paceStep`). A 60 or 90 Hz screen is left as it
/// is: the gaps there are 16.7 and 11.1 ms, and a pace of 60 frames would cost
/// a 90 Hz screen a third of its frames.
class RefreshProbe {
  /// How many of the latest gaps are looked at.
  static const int window = 24;

  /// How many of them must be as short as a fast screen's before the screen
  /// counts as fast (a 60 Hz one has none: its gaps are 16.7 ms).
  static const int needed = 8;

  /// A gap at most this long (ms) is a frame of a screen above about 105 Hz.
  static const double fastGapMs = 9.3;

  /// What one frame of the pace should last (ms): 60 frames a second.
  static const double targetMs = 1000 / 60;

  /// A gap between two frames of the pace above this (ms) is a frame late.
  static const double slowPaceMs = 20.0;

  /// How many late frames in a row make the probe measure the screen again.
  static const int slowFrames = 12;

  final List<double> _gaps = List.filled(window, double.infinity);
  int _next = 0;
  Duration? _last;
  bool _fast = false;
  double _periodMs = 0;
  int _slow = 0;

  /// True once the frames came at a fast screen's gaps, until the frames of
  /// the pace show that the screen has slowed down ([notePaced]).
  bool get fast => _fast;

  /// The length of one frame of the screen (ms), once it is [fast].
  double get periodMs => _periodMs;

  /// Notes a frame of the ticker, [elapsed] being what it hands its callback.
  void tick(Duration elapsed) {
    final last = _last;
    _last = elapsed;
    // A ticker that was started again begins with zero.
    if (last == null || elapsed <= last || _fast) return;
    _gaps[_next] = (elapsed - last).inMicroseconds / 1000;
    _next = (_next + 1) % window;
    var short = 0;
    var sum = 0.0;
    for (final g in _gaps) {
      if (g <= fastGapMs) {
        short++;
        sum += g;
      }
    }
    if (short >= needed) {
      _fast = true;
      _periodMs = sum / short;
    }
  }

  /// Forgets the last frame (the ticker is about to start again).
  void restart() => _last = null;

  /// A frame of the pace came [gapMs] after the one before. On the screen
  /// that was measured this is about one frame of 60 a second (16.7 ms, or
  /// less on a faster screen). Where the screen has slowed down since (a
  /// phone that switches from 120 to 90 Hz: the timer then lands just after a
  /// vsync and the next one is 22 ms away, 45 frames a second), the gaps stay
  /// above [slowPaceMs]; after [slowFrames] of them in a row the probe forgets
  /// what it measured and returns true: the ticker takes over and measures
  /// again (a 90 Hz screen then stays on the ticker). Returns false otherwise.
  bool notePaced(double gapMs) {
    if (!_fast) return false;
    if (gapMs <= slowPaceMs) {
      _slow = 0;
      return false;
    }
    if (++_slow < slowFrames) return false;
    _slow = 0;
    _fast = false;
    _periodMs = 0;
    _last = null;
    _gaps.fillRange(0, window, double.infinity);
    _next = 0;
    return true;
  }

  /// The time (ms) from the start of one frame of the pace to the timer that
  /// asks for the next: the next frame is the first vsync after the timer, so
  /// this is a little less than a whole number of screen frames, the number
  /// that comes nearest to 60 frames a second (a little above it where the
  /// screen's rate is no whole multiple: 72 on 144 Hz, 82 on 165 Hz; 120 Hz
  /// gives 60, 240 Hz gives 60).
  double get paceGapMs {
    final p = _periodMs <= 0 ? 8.33 : _periodMs;
    final k = math.max(2, (targetMs / p + 0.1).floor());
    return (k - 0.4) * p;
  }
}
