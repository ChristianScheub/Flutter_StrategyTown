// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_runner.dart';
import 'package:flutter_city_frontend/services/auto_harvest/worker_autopilot.dart';
import 'package:flutter_city_frontend/widgets/worker_autopilot_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'test_world.dart';

void main() {
  testWidgets('the sheet lists the three workers, all off, and sets the mode on a tap', (tester) async {
    final s = world(testMap(), [unitAt(UnitType.farmer, 2, 2, id: 'f')]);
    final runner = AutoHarvestRunner(read: () => s, dispatch: (c) => executeCommand(s, c), schedule: (f) => f());
    await tester.pumpWidget(ProviderScope(
      overrides: [autoHarvestProvider.overrideWith((ref) => runner)],
      child: const MaterialApp(home: Scaffold(body: WorkerAutopilotSheet())),
    ));
    expect(find.text('Worker autopilot'), findsOneWidget);
    for (final t in WorkerAutopilot.types) {
      expect(find.byKey(ValueKey('workerMode-${t.name}-off')), findsOneWidget);
      expect(find.byKey(ValueKey('workerMode-${t.name}-harvest')), findsOneWidget);
      expect(find.byKey(ValueKey('workerMode-${t.name}-build')), findsOneWidget);
    }
    expect(find.text('Build a lumber camp'), findsOneWidget);
    expect(runner.autopilot.isOn, isFalse, reason: 'off by default');

    await tester.tap(find.byKey(const ValueKey('workerMode-lumberjack-build')));
    await tester.pump();
    expect(runner.autopilot.modeOf(UnitType.lumberjack), WorkerMode.build);
    expect(runner.autopilot.modeOf(UnitType.farmer), WorkerMode.off);

    await tester.tap(find.byKey(const ValueKey('workerMode-lumberjack-off')));
    await tester.pump();
    expect(runner.autopilot.isOn, isFalse);
    expect(tester.takeException(), isNull);
  });
}
