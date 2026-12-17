// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/ui3d/hud/action_panel_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/widgets/auto_harvest_toggle.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'test_world.dart';

void main() {
  testWidgets('the 3D action panel shows the auto-harvest switch under its header', (tester) async {
    final lj = unitAt(UnitType.lumberjack, 5, 5, id: 'lj');
    final s = world(testMap(tiles: [forest(5, 5, 100)]), [lj]);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(gameStateProvider.notifier).loadGameState(s);
    void none() {}
    Widget panel(Selection sel, {Widget? extra}) => ActionPanel3D(
          gameState: s,
          selection: ResolvedSelection(sel, s),
          details: const Text('CLASSIC'),
          onFoundCity: none,
          onHarvest: none,
          onBuild: (_) {},
          onTrain: (_) {},
          onUpgrade: none,
          onRepairWall: none,
          onLayMine: none,
          onClose: none,
          extra: extra,
        );
    Widget app(Widget child) => UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: HudStyle.theme(ThemeData()),
            home: Scaffold(body: Align(alignment: Alignment.bottomCenter, child: child)),
          ),
        );

    await tester.pumpWidget(app(panel(Selection(unitId: lj.id), extra: AutoHarvestToggle(gameState: s, unit: lj))));
    expect(find.byKey(const ValueKey('auto-harvest')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('auto-harvest')));
    await tester.pump();
    expect(container.read(autoHarvestProvider).hasOrder('lj'), isTrue);

    // The fold hides the chips and the tiles, and brings them back.
    await tester.tap(find.byKey(const ValueKey('panelFold')));
    await tester.pump();
    expect(find.byKey(const ValueKey('auto-harvest')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('panelFold')));
    await tester.pump();
    expect(find.byKey(const ValueKey('auto-harvest')), findsOneWidget);

    // Without the switch the panel is as before.
    await tester.pumpWidget(app(panel(Selection(unitId: lj.id))));
    expect(find.byKey(const ValueKey('auto-harvest')), findsNothing);
  });
}
