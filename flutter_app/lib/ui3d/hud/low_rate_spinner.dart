import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show SemanticsRole;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// A spinner that goes round in steps of about 16 a second.
///
/// The ring of Material (`CircularProgressIndicator`) moves at every frame of
/// the screen, 60 or 120 a second, for as long as it shows. On this screen
/// every frame replays the whole map on the GPU, so a small ring in the
/// corner kept the phone busy at the full rate of the screen (the map itself
/// repaints only 30 times a second when it is zoomed out, and not at all when
/// nothing on it moves). A ring of 16 steps a second reads as turning just as
/// well at this size and lets the screen rest in between.
class LowRateSpinner extends StatefulWidget {
  final Color color;
  final double strokeWidth;

  /// Steps a second.
  static const int rate = 16;

  const LowRateSpinner({super.key, required this.color, this.strokeWidth = 3});

  @override
  State<LowRateSpinner> createState() => _LowRateSpinnerState();
}

class _LowRateSpinnerState extends State<LowRateSpinner> with WidgetsBindingObserver {
  final Stopwatch _watch = Stopwatch()..start();
  final ValueNotifier<int> _step = ValueNotifier(0);
  Timer? _timer;
  bool _shown = true;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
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

  /// Runs the steps while the ring is on a screen that is shown.
  void _sync() {
    final run = _shown && _foreground;
    if (run && _timer == null) {
      _timer = Timer.periodic(Duration(microseconds: 1000000 ~/ LowRateSpinner.rate), (_) => _step.value++);
    } else if (!run) {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _step.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        role: SemanticsRole.loadingSpinner,
        child: RepaintBoundary(
          child: CustomPaint(
            // What the Material ring has when nothing sets its size.
            size: const Size.square(36),
            painter: _RingPainter(_step, _watch, widget.color, widget.strokeWidth),
          ),
        ),
      );
}

class _RingPainter extends CustomPainter {
  final Stopwatch watch;
  final Color color;
  final double strokeWidth;

  _RingPainter(ValueNotifier<int> step, this.watch, this.color, this.strokeWidth) : super(repaint: step);

  /// Seconds for a turn of the ring, and for the arc to grow and shrink once.
  static const double _turn = 1.1, _breath = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final t = watch.elapsedMicroseconds / 1e6;
    final side = math.min(size.width, size.height);
    final rect = Rect.fromCenter(center: size.center(Offset.zero), width: side - strokeWidth, height: side - strokeWidth);
    // An arc between a sixth and four fifths of the ring, going round.
    final grow = 0.5 - 0.5 * math.cos(t * 2 * math.pi / _breath);
    final sweep = (0.16 + 0.64 * grow) * 2 * math.pi;
    final start = t * 2 * math.pi / _turn - math.pi / 2;
    canvas.drawArc(
      rect,
      start,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.square
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.color != color || old.strokeWidth != strokeWidth;
}
