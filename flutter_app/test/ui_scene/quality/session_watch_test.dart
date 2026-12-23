import 'package:flutter_city_frontend/ui_scene/quality/device_hints.dart';
import 'package:flutter_city_frontend/ui_scene/quality/map_quality.dart';
import 'package:flutter_city_frontend/ui_scene/quality/quality_profile.dart';
import 'package:flutter_city_frontend/ui_scene/quality/session_watch.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<String?> mark() async => (await SharedPreferences.getInstance()).getString(MapQualityControl.runningKey);

void main() {
  late MapQualityControl quality;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    quality = MapQualityControl(probe: () => const DeviceHints());
  });

  MapSessionWatch watch() => MapSessionWatch(quality, onGiveUp: (_) {}, onLighter: () {});

  testWidgets('the mark stays while the map loads and goes once it has run calmly for a while', (tester) async {
    await quality.ensureLoaded();
    final w = watch();
    await tester.pump();
    expect(await mark(), 'high');
    for (var t = 0.0; t < 50; t++) {
      w.tick(t, loading: true);
    }
    for (var t = 50.0; t < 49 + MapSessionWatch.stableSeconds; t++) {
      w.tick(t, loading: false);
    }
    await tester.pump();
    expect(await mark(), 'high');
    w.tick(50 + MapSessionWatch.stableSeconds, loading: false);
    await tester.pump();
    expect(await mark(), isNull);
    w.dispose();
  });

  testWidgets('a map that is never done loading has survived after two minutes; leaving it clears the mark', (tester) async {
    await quality.ensureLoaded();
    final w = watch();
    w.tick(0, loading: true);
    w.tick(MapSessionWatch.latestSeconds + 1, loading: true);
    await tester.pump();
    expect(await mark(), isNull);
    w.dispose();

    final left = watch();
    await tester.pump();
    expect(await mark(), 'high');
    left.dispose();
    await tester.pump();
    expect(await mark(), isNull);
  });

  testWidgets('a map built again keeps its mark when the old one is disposed', (tester) async {
    await quality.ensureLoaded();
    final old = watch();
    final rebuilt = watch();
    old.dispose();
    await tester.pump();
    expect(await mark(), 'high');
    rebuilt.dispose();
  });

  testWidgets('the warm-up and the map share the mark', (tester) async {
    await quality.ensureLoaded();
    final warmUp = LifeMark(quality);
    final map = watch();
    warmUp.dispose();
    await tester.pump();
    expect(await mark(), 'high', reason: 'the map still starts');
    map.dispose();
    await tester.pump();
    expect(await mark(), isNull);
  });

  testWidgets('a lost context that stays lost gives up, but not while the app is hidden', (tester) async {
    await quality.ensureLoaded();
    final reasons = <Object>[];
    final w = MapSessionWatch(quality, onGiveUp: reasons.add, onLighter: () {});
    w.contextChanged(true);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pump(const Duration(minutes: 1));
    expect(reasons, isEmpty);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: MapSessionWatch.lostSeconds + 1));
    expect(reasons.single, isA<ContextLost>());
    w.dispose();
  });

  testWidgets('one loss changes nothing, a second one soon lowers the level, old ones are forgotten', (tester) async {
    await quality.ensureLoaded();
    final reasons = <Object>[];
    final w = MapSessionWatch(quality, onGiveUp: reasons.add, onLighter: () {});
    void loseAndRestore() {
      w.contextChanged(true);
      w.contextChanged(false);
    }

    loseAndRestore();
    await tester.pump(MapSessionWatch.forgetAfter);
    loseAndRestore();
    await tester.pump();
    expect(quality.tier, QualityTier.high);
    loseAndRestore();
    await tester.pump();
    expect(quality.tier, QualityTier.medium);
    expect(reasons, isEmpty);
    w.dispose();
  });
}
