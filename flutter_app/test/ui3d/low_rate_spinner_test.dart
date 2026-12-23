import 'dart:ui' show SemanticsRole;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_city_frontend/ui3d/hud/low_rate_spinner.dart';
import 'package:flutter_test/flutter_test.dart';

/// The spinner that shows "busy" must not keep the screen at the full rate of its
/// frames: every frame repaints the whole map.
void main() {
  Widget host(Widget child) => MaterialApp(home: Scaffold(body: Center(child: SizedBox(width: 40, height: 40, child: child))));

  /// Frames drawn in [seconds] of pumps of [gapMs].
  Future<int> frames(WidgetTester tester, double seconds, {double gapMs = 4}) async {
    var n = 0;
    void count(Duration _) => n++;
    SchedulerBinding.instance.addPersistentFrameCallback(count);
    final steps = (seconds * 1000 / gapMs).round();
    for (var i = 0; i < steps; i++) {
      await tester.pump(Duration(microseconds: (gapMs * 1000).round()));
    }
    return n;
  }

  testWidgets('the Material ring draws a frame at every pump (the reason for this widget)', (tester) async {
    await tester.pumpWidget(host(const CircularProgressIndicator()));
    expect(await frames(tester, 0.5), greaterThan(100));
  });

  testWidgets('the spinner draws about one frame a second', (tester) async {
    await tester.pumpWidget(host(const LowRateSpinner(color: Colors.amber)));
    final n = await frames(tester, 3);
    expect(n, inInclusiveRange(2, 4));
  });

  testWidgets('it does not keep a frame scheduled between its steps', (tester) async {
    await tester.pumpWidget(host(const LowRateSpinner(color: Colors.amber)));
    await tester.pump();
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('it stops with its screen: no step while the tickers of the route are off', (tester) async {
    await tester.pumpWidget(host(TickerMode(enabled: false, child: const LowRateSpinner(color: Colors.amber))));
    final n = await frames(tester, 1, gapMs: 20);
    expect(n, lessThanOrEqualTo(1));
  });

  testWidgets('it is gone when its widget is: no timer is left running', (tester) async {
    await tester.pumpWidget(host(const LowRateSpinner(color: Colors.amber)));
    await tester.pumpWidget(host(const SizedBox()));
    // A timer left over would fail the test at its end ("a Timer is still pending").
    await tester.pump(const Duration(seconds: 1));
  });

  /// Where the bright dot is drawn.
  double brightDot(WidgetTester tester) {
    double? x;
    final paint = find.descendant(of: find.byType(LowRateSpinner), matching: find.byType(CustomPaint));
    expect(
        tester.renderObject(paint.first),
        paints
          ..something((method, args) {
            if (method != #drawCircle || (args[2] as Paint).color.a < 0.99) return false;
            x = (args[0] as Offset).dx;
            return true;
          }));
    return x!;
  }

  testWidgets('it draws three dots, and the bright one moves on once a second', (tester) async {
    await tester.pumpWidget(host(const LowRateSpinner(color: Color(0xFFFFC107))));
    final paint = find.descendant(of: find.byType(LowRateSpinner), matching: find.byType(CustomPaint));
    expect(tester.renderObject(paint.first), paintsExactlyCountTimes(#drawCircle, LowRateSpinner.dots));
    final first = brightDot(tester);
    await tester.pump(const Duration(milliseconds: 1100));
    expect(brightDot(tester), isNot(first));
  });

  testWidgets('one shown again moves on, however briefly the one before was there', (tester) async {
    await tester.pumpWidget(host(const LowRateSpinner(color: Colors.amber)));
    final first = brightDot(tester);
    await tester.pumpWidget(host(const SizedBox()));
    await tester.pumpWidget(host(const LowRateSpinner(color: Colors.amber)));
    expect(brightDot(tester), isNot(first));
  });

  testWidgets('it has the size of its box, 36 without one', (tester) async {
    await tester.pumpWidget(host(const LowRateSpinner(color: Colors.amber)));
    expect(tester.getSize(find.byType(LowRateSpinner)), const Size(40, 40));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Row(children: const [LowRateSpinner(color: Colors.amber)]))));
    expect(tester.getSize(find.byType(LowRateSpinner)), const Size(36, 36));
  });

  testWidgets('it tells a screen reader that something is loading', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(host(const LowRateSpinner(color: Colors.amber)));
    expect(tester.getSemantics(find.byType(LowRateSpinner)).getSemanticsData().role, SemanticsRole.loadingSpinner);
    handle.dispose();
  });

  testWidgets('no steps while the app is in the background, and again when it is back', (tester) async {
    await tester.pumpWidget(host(const LowRateSpinner(color: Colors.amber)));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    final away = await frames(tester, 1, gapMs: 20);
    expect(away, lessThanOrEqualTo(1));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final back = await frames(tester, 3);
    expect(back, inInclusiveRange(2, 4));
  });
}
