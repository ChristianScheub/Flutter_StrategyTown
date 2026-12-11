import 'dart:async';

import 'package:flutter/foundation.dart';

/// Time for the small movements of the map (water, selection, aircraft).
///
/// Ticks at a low rate and only while [running]: every tick repaints the
/// whole map on the GPU, so an idle map should not tick at all and a lively
/// one does not need 60 frames a second.
class AmbientClock extends ChangeNotifier {
  final Duration interval;
  final Stopwatch _watch = Stopwatch();
  Timer? _timer;

  AmbientClock({this.interval = const Duration(milliseconds: 50)});

  /// Seconds since the clock was made (only advancing while running).
  double get seconds => frozen ? 1.0 : _watch.elapsedMicroseconds / 1e6;

  /// `--dart-define=UI3D_FREEZE=true`: time stands still, so two builds draw
  /// the same picture (for comparing screenshots).
  static const bool frozen = bool.fromEnvironment('UI3D_FREEZE');

  bool get running => _timer != null;

  set running(bool on) {
    if (on == running) return;
    if (on) {
      _watch.start();
      _timer = Timer.periodic(interval, (_) => notifyListeners());
    } else {
      _watch.stop();
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    running = false;
    super.dispose();
  }
}
