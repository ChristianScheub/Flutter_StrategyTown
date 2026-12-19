/// Work that is done in small pieces over several frames. The work is a Dart
/// generator: every `yield` ends one small step, and [step] runs steps until a
/// time budget is used. A job always does at least one step per call, so it
/// finishes even with a budget of zero.
class SliceJob {
  final Iterator<void> _steps;
  final Stopwatch _clock = Stopwatch();
  bool _done = false;

  SliceJob(Iterable<void> steps) : _steps = steps.iterator;

  bool get isDone => _done;

  /// Runs steps for about [budgetMicros]; returns true when the work is finished.
  bool step(int budgetMicros) {
    if (_done) return true;
    _clock
      ..reset()
      ..start();
    do {
      if (!_steps.moveNext()) {
        _done = true;
        break;
      }
    } while (_clock.elapsedMicroseconds < budgetMicros);
    _clock.stop();
    return _done;
  }
}
