import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show SemanticsRole;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Three dots, one of them bright; the bright one moves on once a second.
///
/// It only has to say that something is still going on. Every change of it
/// draws the whole screen anew, on the thread the computer players think on, so
/// it changes as rarely as still reads as "busy". (The ring of Material,
/// `CircularProgressIndicator`, changes at every frame of the screen, 60 or 120
/// a second.)
class LowRateSpinner extends StatefulWidget {
  final Color color;

  /// Steps a second.
  static const int rate = 1;

  static const int dots = 3;

  const LowRateSpinner({super.key, required this.color});

  @override
  State<LowRateSpinner> createState() => _LowRateSpinnerState();
}

class _LowRateSpinnerState extends State<LowRateSpinner> with WidgetsBindingObserver {
  /// Which dot is bright, over all spinners: one that comes and goes faster than it steps (the button between two rounds)
  /// still moves on each time it is shown.
  static int _head = 0;

  final ValueNotifier<int> _tick = ValueNotifier(0);
  Timer? _timer;
  bool _shown = true;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    _head++;
    WidgetsBinding.instance.addObserver(this);
    _foreground = WidgetsBinding.instance.lifecycleState != AppLifecycleState.paused &&
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.hidden &&
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.inactive;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Not while a route above this one hides it (the tickers of the screen
    // are off then as well).
    _shown = TickerMode.valuesOf(context).enabled;
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  /// Runs the steps while the spinner is on a screen that is shown.
  void _sync() {
    final run = _shown && _foreground;
    if (run && _timer == null) {
      _timer = Timer.periodic(Duration(microseconds: 1000000 ~/ LowRateSpinner.rate), (_) {
        _head++;
        _tick.value++;
      });
    } else if (!run) {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _tick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        role: SemanticsRole.loadingSpinner,
        child: RepaintBoundary(
          child: CustomPaint(
            // What the Material ring has when nothing sets its size.
            size: const Size.square(36),
            painter: _DotsPainter(_tick, widget.color),
          ),
        ),
      );
}

class _DotsPainter extends CustomPainter {
  final Color color;

  _DotsPainter(ValueNotifier<int> tick, this.color) : super(repaint: tick);

  @override
  void paint(Canvas canvas, Size size) {
    final bright = Paint()..color = color;
    final dim = Paint()..color = color.withValues(alpha: color.a * 0.3);
    final side = math.min(size.width, size.height);
    final head = _LowRateSpinnerState._head % LowRateSpinner.dots;
    for (var i = 0; i < LowRateSpinner.dots; i++) {
      final at = size.center(Offset((i - (LowRateSpinner.dots - 1) / 2) * side / LowRateSpinner.dots, 0));
      canvas.drawCircle(at, side / 8, i == head ? bright : dim);
    }
  }

  @override
  bool shouldRepaint(covariant _DotsPainter old) => old.color != color;
}
