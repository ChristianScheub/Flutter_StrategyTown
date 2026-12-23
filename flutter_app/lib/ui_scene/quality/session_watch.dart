import 'dart:async';
import 'dart:ui' show AppLifecycleState;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/widgets.dart' show AppLifecycleListener, WidgetsBinding;
import 'package:flutter_scene/gpu.dart' show graphicsContextLost;

import 'map_quality.dart';

/// The mark for something heavy that runs now (see [MapQualityControl]): there while it runs, taken away when it ends
/// and while the app is in the background (closing it then is no crash).
class LifeMark {
  LifeMark(this.quality, {this.onVisibility}) {
    _lifecycle = AppLifecycleListener(onStateChange: (state) {
      final resumed = state == AppLifecycleState.resumed;
      if (!_ended) resumed ? quality.markRunning(this) : quality.markStable(this);
      onVisibility?.call(state);
    });
    started = quality.markRunning(this);
  }

  final MapQualityControl quality;
  final void Function(AppLifecycleState state)? onVisibility;

  /// Completes once the mark is stored.
  late final Future<void> started;
  late final AppLifecycleListener _lifecycle;
  bool _ended = false;

  /// What ran is through: the mark goes. The app's state is still reported until [dispose].
  void end() {
    if (_ended) return;
    _ended = true;
    quality.markStable(this);
  }

  void dispose() {
    end();
    _lifecycle.dispose();
  }
}

/// Watches one showing of the realistic map for what a weak device does to it.
///
/// * A page or app out of memory just dies. A mark is stored while the map starts; if it is still there at the next start,
///   the level goes down (see [MapQualityControl]). It is taken away once the map has run [stableSeconds] with nothing
///   loading (at the latest after [latestSeconds]), when the map is left and when the app goes to the background.
/// * A lost graphics context leaves the map empty. A browser usually gives it back within a moment. Once can happen to
///   any device (a laptop that slept); from the second time on the level goes down. If it does not come back within
///   [lostSeconds] of being looked at, or is taken [maxLosses] times, [onGiveUp] is called. Losses while the app is
///   hidden do not count (browsers take the contexts of background tabs), and after [forgetAfter] without one the count
///   starts again.
class MapSessionWatch {
  MapSessionWatch(this.quality, {required this.onGiveUp, required this.onLighter}) {
    _mark = LifeMark(quality, onVisibility: _visibility);
    final state = WidgetsBinding.instance.lifecycleState;
    if (state != null) _hidden = _isHidden(state);
    graphicsContextLost.addListener(_listen);
  }

  static const double stableSeconds = 20;

  /// A device that is never done loading has survived this long.
  static const double latestSeconds = 120;
  static const int lostSeconds = 8;
  static const int maxLosses = 3;
  static const Duration forgetAfter = Duration(minutes: 5);

  final MapQualityControl quality;
  final void Function(Object reason) onGiveUp;

  /// The level went down: apply what can change while the map runs.
  final void Function() onLighter;

  late final LifeMark _mark;
  Timer? _lostTimer, _forgetTimer;
  bool _lost = false, _hidden = false;
  int _losses = 0;
  double _calmSince = -1;
  double _firstTick = -1;
  bool _stable = false;

  /// Called every frame: [loading] while anything still loads (memory is still growing).
  void tick(double now, {required bool loading}) {
    if (_stable) return;
    if (_firstTick < 0) _firstTick = now;
    if (loading || _calmSince < 0) _calmSince = now;
    if (now - _calmSince < stableSeconds && now - _firstTick < latestSeconds) return;
    _stable = true;
    _mark.end();
  }

  static bool _isHidden(AppLifecycleState state) =>
      state != AppLifecycleState.resumed && state != AppLifecycleState.inactive;

  void _visibility(AppLifecycleState state) {
    _hidden = _isHidden(state);
    _wait();
  }

  void _listen() => contextChanged(graphicsContextLost.value);

  /// The engine says the context is gone, or back.
  @visibleForTesting
  void contextChanged(bool lost) {
    if (lost == _lost) return;
    _lost = lost;
    _forgetTimer?.cancel();
    if (!lost) {
      _lostTimer?.cancel();
      _forgetTimer = Timer(forgetAfter, () => _losses = 0);
      return;
    }
    if (!_hidden) {
      _losses++;
      if (_losses > 1) _lighten();
      if (_losses >= maxLosses) {
        onGiveUp(const ContextLost());
        return;
      }
    }
    _wait();
  }

  /// The time a lost context has to come back runs only while somebody can see the map.
  void _wait() {
    _lostTimer?.cancel();
    if (!_lost || _hidden) return;
    _lostTimer = Timer(const Duration(seconds: lostSeconds), () => onGiveUp(const ContextLost()));
  }

  Future<void> _lighten() async {
    if (await quality.stepDown()) onLighter();
  }

  void dispose() {
    graphicsContextLost.removeListener(_listen);
    _lostTimer?.cancel();
    _forgetTimer?.cancel();
    _mark.dispose();
  }
}

/// The browser took the graphics context and did not give it back.
class ContextLost implements Exception {
  const ContextLost();

  @override
  String toString() => 'The graphics context was lost';
}
