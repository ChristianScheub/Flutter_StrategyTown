import 'dart:async';
import 'dart:math' as math;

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

class _LowRateSpinnerState extends State<LowRateSpinner> {
  final Stopwatch _watch = Stopwatch()..start();
  final ValueNotifier<int> _step = ValueNotifier(0);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(Duration(microseconds: 1000000 ~/ LowRateSpinner.rate), (_) {
      // Not while a route above this one hides it (the tickers of the screen
      // are off then as well).
      if (mounted && TickerMode.valuesOf(context).enabled) _step.value++;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _step.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(
          size: const Size.square(double.infinity),
          painter: _RingPainter(_step, _watch, widget.color, widget.strokeWidth),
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
