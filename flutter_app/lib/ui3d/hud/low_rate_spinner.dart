import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show SemanticsRole;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// A spinner of dots in a ring: the bright one moves on 8 times a second and the
/// ones behind it fade.
///
/// The ring of Material (`CircularProgressIndicator`) moves at every frame of
/// the screen, 60 or 120 a second, for as long as it shows. On this screen
/// every frame draws the whole screen anew (a browser keeps no picture of a
/// layer), and the computer players think on the same thread. So the spinner
/// asks for as few frames as still read as "busy": dots that move in clear
/// steps look right at 8 a second, where a gliding arc would stutter.
class LowRateSpinner extends StatefulWidget {
  final Color color;
  final double strokeWidth;

  /// Steps a second.
  static const int rate = 8;

  /// Dots on the ring; one step moves the bright one on by a dot, so a turn takes a second.
  static const int dots = 8;

  const LowRateSpinner({super.key, required this.color, this.strokeWidth = 3});

  @override
  State<LowRateSpinner> createState() => _LowRateSpinnerState();
}

class _LowRateSpinnerState extends State<LowRateSpinner> with WidgetsBindingObserver {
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
            painter: _DotsPainter(_step, widget.color, widget.strokeWidth),
          ),
        ),
      );
}

class _DotsPainter extends CustomPainter {
  final ValueNotifier<int> step;
  final Color color;
  final double strokeWidth;

  _DotsPainter(this.step, this.color, this.strokeWidth) : super(repaint: step);

  @override
  void paint(Canvas canvas, Size size) {
    final dot = strokeWidth * 0.75;
    final radius = math.min(size.width, size.height) / 2 - dot;
    final center = size.center(Offset.zero);
    final head = step.value % LowRateSpinner.dots;
    final paint = Paint();
    for (var i = 0; i < LowRateSpinner.dots; i++) {
      // How many steps ago the bright dot was here.
      final age = (head - i) % LowRateSpinner.dots;
      paint.color = color.withValues(alpha: color.a * (1 - age * 0.11));
      final angle = i * 2 * math.pi / LowRateSpinner.dots - math.pi / 2;
      canvas.drawCircle(center + Offset(math.cos(angle), math.sin(angle)) * radius, dot, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DotsPainter old) => old.color != color || old.strokeWidth != strokeWidth;
}
