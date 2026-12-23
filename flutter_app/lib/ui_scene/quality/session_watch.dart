import 'dart:async';
import 'dart:ui' show AppLifecycleState;

import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_scene/gpu.dart' show graphicsContextLost;

import 'map_quality.dart';

/// Watches one showing of the realistic map for what a weak device does to it.
///
/// * A page or app out of memory just dies. A mark is stored while the map starts; if it is still there at the next start,
///   the level goes down (see [MapQualityControl]). It is taken away once the map has run [stableSeconds] with everything
///   loaded, when the map is left and when the app goes to the background.
/// * A lost graphics context leaves the map empty. A browser usually gives it back within a moment; then one level
///   lighter. If it does not come back within [lostSeconds], or is taken [maxLosses] times, [onGiveUp] is called.
class MapSessionWatch {
  MapSessionWatch(this.quality, {required this.onGiveUp, required this.onLighter}) {
    _newest = this;
    quality.markRunning();
    _lifecycle = AppLifecycleListener(onStateChange: (state) {
      if (state == AppLifecycleState.resumed) {
        if (!_stable) quality.markRunning();
      } else {
        quality.markStable();
      }
    });
    graphicsContextLost.addListener(_contextChanged);
  }

  /// The watch of the map built last: a map built again (another level) starts before the old one is disposed, and
  /// the old one must not take away the new one's mark.
  static MapSessionWatch? _newest;

  static const double stableSeconds = 20;
  static const int lostSeconds = 8;
  static const int maxLosses = 3;

  final MapQualityControl quality;
  final void Function(Object reason) onGiveUp;

  /// The level went down: apply what can change while the map runs.
  final void Function() onLighter;

  late final AppLifecycleListener _lifecycle;
  Timer? _lostTimer;
  int _losses = 0;
  double _calmSince = -1;
  bool _stable = false;

  /// Called every frame: [loading] while layers still load.
  void tick(double now, {required bool loading}) {
    if (_stable) return;
    if (loading || _calmSince < 0) {
      _calmSince = now;
      return;
    }
    if (now - _calmSince < stableSeconds) return;
    _stable = true;
    quality.markStable();
  }

  void _contextChanged() {
    _lostTimer?.cancel();
    if (!graphicsContextLost.value) return;
    _losses++;
    _lighten();
    if (_losses >= maxLosses) {
      onGiveUp(const ContextLost());
      return;
    }
    _lostTimer = Timer(const Duration(seconds: lostSeconds), () => onGiveUp(const ContextLost()));
  }

  Future<void> _lighten() async {
    if (await quality.stepDown()) onLighter();
  }

  void dispose() {
    graphicsContextLost.removeListener(_contextChanged);
    _lostTimer?.cancel();
    _lifecycle.dispose();
    if (identical(_newest, this)) {
      _newest = null;
      quality.markStable();
    }
  }
}

/// The browser took the graphics context and did not give it back.
class ContextLost implements Exception {
  const ContextLost();

  @override
  String toString() => 'The graphics context was lost';
}
