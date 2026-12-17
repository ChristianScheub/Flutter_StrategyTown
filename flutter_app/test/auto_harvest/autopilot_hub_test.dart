// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_runner.dart';
import 'package:flutter_city_frontend/services/auto_harvest/worker_autopilot.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_provider.dart';
import 'package:flutter_city_frontend/ui3d/hud/autopilot_hub.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'test_world.dart';

void main() {
  group('HubSettings', () {
    test('standard order and pause', () {
      expect(HubSettings.standard.order.first, AutopilotArea.workers);
      expect(HubSettings.standard.isDefault, isTrue);
      expect(HubSettings.standard.withPaused(true).isDefault, isFalse);
    });

    test('moving an area up or down, stopping at the ends', () {
      var s = HubSettings.standard.moved(AutopilotArea.upgrades, -1);
      expect(s.order[3], AutopilotArea.upgrades);
      expect(s.order.last, AutopilotArea.rotation);
      expect(HubSettings.standard.moved(AutopilotArea.workers, -1), HubSettings.standard);
      expect(HubSettings.standard.moved(AutopilotArea.rotation, 1), HubSettings.standard);
      s = s.moved(AutopilotArea.upgrades, -3);
      expect(s.order.first, AutopilotArea.upgrades);
    });

    test('json round trip, unknown or missing areas', () {
      final s = HubSettings.standard.moved(AutopilotArea.training, -2).withPaused(true);
      expect(HubSettings.fromJson(s.toJson()), s);
      expect(HubSettings.fromJson('junk'), HubSettings.standard);
      final partial = HubSettings.fromJson({'order': ['upgrades', 'nope']});
      expect(partial.order.length, AutopilotArea.values.length);
      expect(partial.order.first, AutopilotArea.upgrades);
    });
  });

  group('one worker', () {
    test('the chip sets only this worker; by hand keeps it out of the type autopilot', () {
      final s = world(testMap(), [unitAt(UnitType.farmer, 2, 2, id: 'a'), unitAt(UnitType.farmer, 3, 3, id: 'b')]);
      final runner = AutoHarvestRunner(read: () => s, dispatch: (c) => executeCommand(s, c), schedule: (f) => f());
      final a = GameState.unitById(s.units, 'a')!;
      expect(runner.unitMode(a), WorkerMode.off);
      expect(runner.setUnitMode('a', WorkerMode.harvest), isTrue);
      expect(runner.unitMode(a), WorkerMode.harvest);
      expect(runner.hasOrder('b'), isFalse);
      runner.setUnitMode('a', WorkerMode.off);
      expect(runner.unitMode(a), WorkerMode.off);
      expect(runner.isHandsOff('a'), isTrue);
      runner.setAutopilot(runner.autopilot.withMode(UnitType.farmer, WorkerMode.harvest));
      expect(runner.hasOrder('a'), isFalse); // left alone
      runner.giveBack(UnitType.farmer);
      expect(runner.isHandsOff('a'), isFalse);
      expect(runner.hasOrder('a'), isTrue);
    });

    test('paused: the type autopilot gives no new orders', () {
      final s = world(testMap(), [unitAt(UnitType.farmer, 2, 2, id: 'a')]);
      final runner = AutoHarvestRunner(read: () => s, dispatch: (c) => executeCommand(s, c), schedule: (f) => f())
        ..paused = true;
      runner.setAutopilot(runner.autopilot.withMode(UnitType.farmer, WorkerMode.harvest));
      expect(runner.hasOrder('a'), isFalse);
    });
  });

  testWidgets('the hub lists the areas, stops all and moves an area', (tester) async {
    final s = world(testMap(), [unitAt(UnitType.farmer, 2, 2, id: 'a')]);
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final runner = AutoHarvestRunner(read: () => s, dispatch: (c) => executeCommand(s, c), schedule: (f) => f());
    await tester.pumpWidget(ProviderScope(
      overrides: [autoHarvestProvider.overrideWith((ref) => runner)],
      child: const MaterialApp(home: Scaffold(body: AutopilotHub())),
    ));
    await tester.pump();
    final hubState = ProviderScope.containerOf(tester.element(find.byType(AutopilotHub))).read(autopilotHubProvider);
    hubState.update(hubState.settings.withMode(ControlMode.selective));
    await tester.pump();
    for (final a in AutopilotArea.values) {
      expect(find.byKey(ValueKey('hubArea-${a.name}')), findsOneWidget);
    }
    expect(find.text('Stop all'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('hubStopAll')));
    await tester.pump();
    expect(find.text('Resume all'), findsOneWidget);
    expect(runner.paused, isTrue);
    await tester.tap(find.byKey(const ValueKey('hubDown-workers')));
    await tester.pump();
    expect(find.byKey(const ValueKey('hubOrder-workers')), findsOneWidget);
  });
}
