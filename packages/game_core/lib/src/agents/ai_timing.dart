/// Time spent in each part of a computer player's turn.
abstract final class AiTiming {
  /// Whether the parts are timed (a tool switches it on to see where the time goes).
  static bool measure = false;

  /// Time spent per part, in microseconds, summed over all agents.
  static final Map<String, int> timings = {};

  static T timed<T>(String name, T Function() body) {
    if (!measure) return body();
    final watch = Stopwatch()..start();
    final result = body();
    timings[name] = (timings[name] ?? 0) + watch.elapsedMicroseconds;
    return result;
  }
}
