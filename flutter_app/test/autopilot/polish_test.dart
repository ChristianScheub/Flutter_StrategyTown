// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_runner.dart';
import 'package:flutter_city_frontend/services/auto_harvest/worker_autopilot.dart';
import 'package:flutter_city_frontend/services/autopilot/architect_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/architect_runner.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_settings.dart';
import 'package:flutter_city_frontend/ui3d/hud/autopilot_hub.dart';
import 'package:flutter_city_frontend/ui3d/hud/plan_panel.dart';
import 'package:flutter_city_frontend/widgets/worker_autopilot_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

void main() {
  testWidgets('the hub says what each area does; the first line points to Workers', (tester) async {
    final s = world(testMap(), [unitAt(UnitType.farmer, 2, 2, id: 'f')]);
    final runner = AutoHarvestRunner(read: () => s, dispatch: (c) => executeCommand(s, c), schedule: (f) => f());
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [autoHarvestProvider.overrideWith((ref) => runner)],
      child: const MaterialApp(home: Scaffold(body: AutopilotHub())),
    ));
    await tester.pump();
    final hubState = ProviderScope.containerOf(tester.element(find.byType(AutopilotHub))).read(autopilotHubProvider);
    hubState.update(hubState.settings.withMode(ControlMode.selective));
    await tester.pump();
    expect(find.text('Nothing on yet. Start here.'), findsOneWidget);
    runner.setAutopilot(runner.autopilot.withMode(UnitType.farmer, WorkerMode.harvest));
    await tester.pump();
    expect(find.text('Farmers: harvest'), findsOneWidget);
    expect(find.text('Plan buildings per city'), findsOneWidget);
  });

  testWidgets('the help of a window is folded until opened', (tester) async {
    final s = world(testMap(), []);
    final runner = AutoHarvestRunner(read: () => s, dispatch: (c) => executeCommand(s, c), schedule: (f) => f());
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [autoHarvestProvider.overrideWith((ref) => runner)],
      child: const MaterialApp(home: WorkerAutopilotSheet()),
    ));
    await tester.pump();
    expect(find.textContaining('Harvest: the workers spread'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('hudHelp')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Harvest: the workers spread'), findsOneWidget);
  });

  testWidgets('"Turn on" in the plan window switches the architects and training on', (tester) async {
    final s = world(testMap(size: 30), [], buildings: [
      Building.create(BuildingType.cityCenter, const Position(x: 10, y: 10), ownerID: 'player'),
    ]);
    final harvest = AutoHarvestRunner(read: () => s, dispatch: (c) => executeCommand(s, c), schedule: (f) => f());
    final arch = ArchitectRunner(
      read: () => s,
      dispatch: (c) => executeCommand(s, c),
      hasOrder: harvest.hasOrder,
      isHandsOff: harvest.isHandsOff,
      assign: harvest.assignBuild,
      schedule: (f) => f(),
    );
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [architectAutopilotProvider.overrideWith((ref) => arch)],
      child: MaterialApp(home: PlanWindow(cityId: s.buildings.first.id)),
    ));
    await tester.pump();
    expect(arch.settings.enabled, isFalse);
    await tester.tap(find.byKey(const ValueKey('planTurnOnArchitects')));
    await tester.pump();
    expect(arch.settings.enabled, isTrue);
    expect(find.byKey(const ValueKey('planTurnOnArchitects')), findsNothing);
  });
}
