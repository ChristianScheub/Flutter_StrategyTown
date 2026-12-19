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

  final List<double> _gaps = List.filled(window, double.infinity);
  int _next = 0;
  Duration? _last;
  bool _fast = false;
  double _periodMs = 0;

  /// True once the frames came at a fast screen's gaps (and from then on: a
  /// screen that slows down by itself, as some phones' do when little moves,
  /// is paced the same, which holds the pace of 60 frames at any rate from
  /// 60 Hz up as long as the timer is not late by more than the room it has).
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

  /// The time (ms) from the start of one frame of the pace to the timer that
  /// asks for the next: the next frame is the first vsync after the timer, so
  /// this is a little less than a whole number of screen frames, the number
  /// that comes nearest to 60 frames a second without going above it.
  double get paceGapMs {
    final p = _periodMs <= 0 ? 8.33 : _periodMs;
    final k = math.max(2, (targetMs / p + 0.1).floor());
    return (k - 0.4) * p;
  }
}
