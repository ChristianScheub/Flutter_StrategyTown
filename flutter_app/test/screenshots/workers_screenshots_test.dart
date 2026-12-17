// Pictures of the worker autopilot (menu entry, sheet, workers at work, round report): runs only with
// --dart-define=SCREENSHOTS=true (see docs/pr-screenshots/README.md).
@Tags(['screenshots'])
library;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_settings.dart';
import 'package:flutter_city_frontend/services/auto_harvest/worker_autopilot.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'scenario.dart';
import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');

void main() {
  const me = 'ai_player_1';
  late GameState base;
  late Position capital;

  setUpAll(() async {
    await loadFonts();
    GameRng.seed(5);
    final played = withHuman(playedGame(seed: 5, rounds: 45), me);
    final city = played.buildings.firstWhere((b) => b.ownerID == me && b.type == BuildingType.cityCenter);
    capital = city.position;
    // Workers that were just trained next to the capital.
    Unit at(UnitType t, int dx, int dy) =>
        UnitFactory.createUnit(t, Position(x: capital.x + dx, y: capital.y + dy), ownerID: me);
    final workers = [
      for (var i = 0; i < 6; i++) at(UnitType.lumberjack, i % 3 - 1, 1 + i ~/ 3),
      for (var i = 0; i < 8; i++) at(UnitType.farmer, i % 4 - 2, -1 - i ~/ 4),
      for (var i = 0; i < 2; i++) at(UnitType.miner, 2, i),
    ];
    var s = played.copyWith(units: [...played.units, ...workers]);
    s = s.updatePlayerResources(
        me, ResourcesCollection(resources: {for (final t in ResourceType.values) t: Resource(type: t, amount: 3000000)}));
    base = s;
  });

  void shotTest(String name, Future<void> Function(WidgetTester tester) body) {
    testWidgets(name, (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      final onError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (!details.exceptionAsString().contains('overflowed')) onError?.call(details);
      };
      try {
        await body(tester);
      } finally {
        FlutterError.onError = onError;
        debugDefaultTargetPlatformOverride = null;
      }
    }, skip: !enabled);
  }

  ThemeData theme() {
    final t = AppTheme.lightTheme;
    const emoji = ['NotoColorEmoji', 'DejaVuSans'];
    return t.copyWith(
      textTheme: t.textTheme.apply(fontFamilyFallback: emoji),
      primaryTextTheme: t.primaryTextTheme.apply(fontFamilyFallback: emoji),
    );
  }

  Future<ProviderContainer> open(WidgetTester tester, GameState state,
      {required bool map3d, Size size = desktop, Position? at}) async {
    SharedPreferences.setMockInitialValues({'setting_3d_map': map3d});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(state.copyWith(cameraPosition: at ?? state.cameraPosition));
    useSize(tester, size);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: shootable(MaterialApp(theme: theme(), home: const GameScreen(), debugShowCheckedModeBanner: false)),
    ));
    await settle(tester, frames: 6);
    final controller = c.read(gameMapControllerProvider)!;
    controller.setZoom?.call(map3d ? 0.6 : 0.8);
    if (at != null) controller.jumpToPosition?.call(at);
    await settle(tester);
    // The introduction of the era stays until it is tapped away.
    for (var i = 0; i < 4; i++) {
      final ok = find.text('Understood');
      if (ok.evaluate().isNotEmpty) {
        await tester.tap(ok.first);
        await settle(tester, frames: 6);
        break;
      }
      await settle(tester, frames: 6);
    }
    // The areas work in Selective.
    final hubState = c.read(autopilotHubProvider);
    hubState.update(hubState.settings.withMode(ControlMode.selective));
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
    });
    return c;
  }


  const all = [
    ('3d-desktop', true, desktop),
    ('3d-phone', true, phone),
  ];

  // The game menu with the new entry, and the sheet (a lumberjack builds, farmers harvest).
  for (final (label, map3d, size) in all) {
    shotTest('menu $label', (tester) async {
      await open(tester, base, map3d: map3d, size: size, at: capital);
      await tester.tap(find.byIcon(Icons.menu).first);
      await settle(tester, frames: 4);
      expect(find.byKey(const ValueKey('menu-autopilot')), findsOneWidget);
      await shoot(tester, '01-worker-autopilot-menu-$label');
    });

    shotTest('sheet $label', (tester) async {
      final c = await open(tester, base, map3d: map3d, size: size, at: capital);
      c.read(autoHarvestProvider).restoreWorkers({
        'modes': {'lumberjack': 'build', 'farmer': 'harvest'},
      });
      await tester.tap(find.byIcon(Icons.menu).first);
      await settle(tester, frames: 6);
      await tester.tap(find.byKey(const ValueKey('menu-autopilot')));
      await settle(tester, frames: 6);
      await shoot(tester, '02a-autopilot-hub-$label');
      await tester.tap(find.byKey(const ValueKey('hubArea-workers')));
      await settle(tester, frames: 6);
      expect(find.byKey(const ValueKey('workerAutopilotSheet')), findsOneWidget);
      await shoot(tester, '02-worker-autopilot-sheet-$label');
    });

    shotTest('the sheet closed: workers on their way $label', (tester) async {
      final c = await open(tester, base, map3d: map3d, size: size, at: capital);
      c.read(autoHarvestProvider).setAutopilot(const WorkerAutopilot()
          .withMode(UnitType.lumberjack, WorkerMode.build)
          .withMode(UnitType.farmer, WorkerMode.harvest)
          .withMode(UnitType.miner, WorkerMode.harvest));
      await settle(tester, frames: 12);
      await shoot(tester, '03-workers-on-the-map-$label');
    });
  }

  // The round report after a round with the autopilot on.
  for (final (label, size) in [('desktop', desktop), ('phone', phone)]) {
    shotTest('round report $label', (tester) async {
      final c = await open(tester, base, map3d: true, size: size, at: capital);
      c.read(autoHarvestProvider).setAutopilot(const WorkerAutopilot()
          .withMode(UnitType.lumberjack, WorkerMode.build)
          .withMode(UnitType.farmer, WorkerMode.harvest));
      await tester.tap(find.text('END TURN'));
      await settle(tester, frames: 25);
      await tester.tap(find.byKey(const ValueKey('roundReportChip')));
      await settle(tester, frames: 6);
      await tester.tap(find.textContaining('DONE'));
      await settle(tester, frames: 4);
      await shoot(tester, '04-worker-autopilot-round-report-$label');
    });
  }
}
