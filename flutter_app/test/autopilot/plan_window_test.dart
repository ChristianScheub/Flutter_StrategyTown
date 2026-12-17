// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_runner.dart';
import 'package:flutter_city_frontend/services/autopilot/architect_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/architect_runner.dart';
import 'package:flutter_city_frontend/ui3d/hud/plan_panel.dart';
import 'package:flutter_city_frontend/widgets/architect_autopilot_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

void main() {
  late GameState s;
  late AutoHarvestRunner harvest;
  late ArchitectRunner runner;
  late String city;

  setUp(() {
    s = world(testMap(size: 30), [], buildings: [
      Building.create(BuildingType.cityCenter, const Position(x: 10, y: 10), ownerID: 'player'),
    ]);
    city = s.buildings.first.id;
    harvest = AutoHarvestRunner(read: () => s, dispatch: (c) => executeCommand(s, c), schedule: (f) => f());
    runner = ArchitectRunner(
      read: () => s,
      dispatch: (c) => executeCommand(s, c),
      hasOrder: harvest.hasOrder,
      isHandsOff: harvest.isHandsOff,
      assign: harvest.assignBuild,
      schedule: (f) => f(),
    );
  });

  Future<void> open(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [architectAutopilotProvider.overrideWith((ref) => runner)],
      child: MaterialApp(home: child),
    ));
    await tester.pump();
  }

  testWidgets('the plan window adds, orders and removes lines', (tester) async {
    await open(tester, PlanWindow(cityId: city));
    expect(find.byKey(const ValueKey('planWindow')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('planAdd')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('planAuto-library')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('planAdd')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('planAuto-wall')));
    await tester.pump();
    final jobs = runner.jobsOf(city);
    expect(jobs.map((j) => j.type), [BuildingType.library, BuildingType.wall]);
    expect(find.byKey(ValueKey('planJob-${jobs[0].id}')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('planDown-${jobs[0].id}')));
    await tester.pump();
    expect(runner.jobsOf(city).first.type, BuildingType.wall);
    await tester.tap(find.byKey(ValueKey('planRemove-${jobs[1].id}')));
    await tester.pump();
    expect(runner.jobsOf(city).length, 1);
    for (final id in [for (final j in runner.jobsOf(city)) j.id]) {
      // 44 px targets
      expect(tester.getSize(find.byKey(ValueKey('planUp-$id'))).height, greaterThanOrEqualTo(44));
    }
  });

  testWidgets('the architects window switches on and sets the reserve', (tester) async {
    await open(tester, const ArchitectAutopilotSheet());
    await tester.tap(find.byKey(const ValueKey('architectsOn')));
    await tester.pump();
    expect(runner.settings.enabled, isTrue);
    await tester.tap(find.byKey(const ValueKey('architectReserve-10')));
    await tester.pump();
    expect(runner.settings.reserve, 10);
    expect(find.byKey(const ValueKey('architectDefence')), findsOneWidget);
  });
}
