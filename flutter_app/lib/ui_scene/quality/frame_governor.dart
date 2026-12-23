/// Judges from the frame times whether the device keeps up with its quality level. The level goes down only after
/// [slowWindows] slow windows in a row: one bad stretch (a long computer turn, things loading) says little, and what is
/// learned here is kept. The caller also leaves out the frames right after the game changed (see [changeSeconds]).
class FrameGovernor {
  /// A median frame time above this (seconds) is too slow: under 20 frames per second while the player moves the map.
  static const double slowSeconds = 0.05;

  /// Frames that are judged together.
  static const int window = 90;

  /// Slow windows in a row before the level goes down.
  static const int slowWindows = 2;

  /// Frames this long (seconds) after a change of the game are not judged: the game's own work runs on the same thread.
  static const double changeSeconds = 2;

  /// Frames after the start, or after a change of level, that are not judged (shaders link, pictures arrive).
  static const int settleFrames = 30;

  /// A frame longer than this is a pause (a hidden tab, a debugger), not the speed of the device.
  static const double pauseSeconds = 5;

  final List<double> _frames = [];
  int _skip = settleFrames;
  int _slow = 0;

  /// Takes one frame drawn at full speed; [busy] frames (things still load) count only when they are far too slow to be
  /// the loading. Returns true when the level should be lowered.
  bool add(double seconds, {required bool busy}) {
    if (seconds <= 0 || seconds > pauseSeconds) return false;
    if (busy && seconds < slowSeconds * 3) return false;
    if (_skip > 0) {
      _skip--;
      return false;
    }
    _frames.add(seconds);
    // Very slow devices need not collect 90 frames of half a second each.
    final enough = _frames.length >= window || (_frames.length >= 20 && _frames.fold(0.0, (a, b) => a + b) >= 10);
    if (!enough) return false;
    final median = (_frames.toList()..sort())[_frames.length ~/ 2];
    _frames.clear();
    if (median <= slowSeconds) {
      _slow = 0;
      return false;
    }
    if (++_slow < slowWindows) return false;
    _slow = 0;
    _skip = settleFrames;
    return true;
  }

  void reset() {
    _frames.clear();
    _slow = 0;
    _skip = settleFrames;
  }
}
