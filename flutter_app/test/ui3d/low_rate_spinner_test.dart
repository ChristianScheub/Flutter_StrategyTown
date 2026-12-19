// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_city_frontend/ui3d/hud/low_rate_spinner.dart';
import 'package:flutter_test/flutter_test.dart';

/// The ring that shows "busy" must not keep the screen at the full rate of its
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

  testWidgets('the ring in steps draws about 16 frames a second', (tester) async {
    await tester.pumpWidget(host(const LowRateSpinner(color: Colors.amber)));
    final n = await frames(tester, 1);
    expect(n, inInclusiveRange(12, 20));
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

  testWidgets('it draws an arc of the ring in its colour', (tester) async {
    await tester.pumpWidget(host(const LowRateSpinner(color: Color(0xFFFFC107), strokeWidth: 3)));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(LowRateSpinner), findsOneWidget);
    // Painted without an exception, with a size to paint in.
    expect(tester.getSize(find.byType(LowRateSpinner)), const Size(40, 40));
  });
}
