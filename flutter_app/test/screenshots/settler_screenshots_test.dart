// Pictures of the settler autopilot on a phone: runs only with --dart-define=SCREENSHOTS=true (see docs/pr-screenshots/README.md).
@Tags(['screenshots'])
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/settler_provider.dart';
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
    // Two settlers next to the capital; the player's own units do not move the pictures.
    Unit settler(String id, int dx, int dy) =>
        UnitFactory.createUnit(UnitType.settler, Position(x: capital.x + dx, y: capital.y + dy), ownerID: me).copyWith(id: id);
    base = played.copyWith(units: [
      for (final u in played.units)
        if (!(u.ownerID == me && u.type == UnitType.settler)) u,
      settler('s1', 1, 1),
      settler('s2', -1, 1),
    ]);
  });

  void shotTest(String name, Future<void> Function(WidgetTester tester) body) {
    testWidgets(name, (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final onError = FlutterError.onError;
      FlutterError.onError = (details) {
        // Kept visible in the log: an overflow is a finding.
        debugPrint('FLUTTER ERROR in $name: ${details.exceptionAsString()}');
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

  Future<ProviderContainer> open(WidgetTester tester, {Size size = phone}) async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(base.copyWith(cameraPosition: capital));
    useSize(tester, size);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: shootable(MaterialApp(theme: theme(), home: const GameScreen(), debugShowCheckedModeBanner: false)),
    ));
    await settle(tester, frames: 6);
    final controller = c.read(gameMapControllerProvider)!;
    controller.setZoom?.call(0.6);
    controller.jumpToPosition?.call(capital);
    await settle(tester);
    for (var i = 0; i < 4; i++) {
      final ok = find.text('Understood');
      if (ok.evaluate().isNotEmpty) {
        await tester.tap(ok.first);
        await settle(tester, frames: 6);
        break;
      }
      await settle(tester, frames: 6);
    }
    final hub = c.read(autopilotHubProvider);
    hub.update(hub.settings.withMode(ControlMode.selective));
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
    });
    return c;
  }

  Future<void> openHub(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('barMore')));
    await settle(tester, frames: 6);
    await tester.tap(find.byKey(const ValueKey('more-autopilot')));
    await settle(tester, frames: 6);
  }

  Future<void> openSheet(WidgetTester tester) async {
    await tester.scrollUntilVisible(find.byKey(const ValueKey('hubArea-settlers')), 120,
        scrollable: find.descendant(of: find.byKey(const ValueKey('autopilotHub')), matching: find.byType(Scrollable)).first);
    await settle(tester, frames: 3);
  }

  for (final (label, size, scale) in const [('phone', phone, 1.0), ('narrow-large-text', Size(360, 740), 1.3)]) {
    shotTest('windows $label', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final c = await open(tester, size: size);
      await openHub(tester);
      await openSheet(tester);
      await shoot(tester, '1-hub-off-$label', ratio: 2);
      await tester.tap(find.byKey(const ValueKey('hubArea-settlers')));
      await settle(tester, frames: 8);
      await shoot(tester, '2-window-off-$label', ratio: 2);
      await tester.tap(find.byKey(const ValueKey('settlerOn')));
      // The notices of the first steps go away before the picture.
      await settle(tester, frames: 60, realMs: 5);
      ScaffoldMessenger.of(tester.element(find.byKey(const ValueKey('settlerAutopilotSheet')))).removeCurrentSnackBar();
      await settle(tester, frames: 8);
      await shoot(tester, '3-window-on-$label', ratio: 2);
      await tester.tap(find.byKey(const ValueKey('settlerSheetTakeOver-s2')));
      await settle(tester, frames: 8);
      await shoot(tester, '4-window-one-by-hand-$label', ratio: 2);
      c.read(settlerAutopilotProvider).giveBack('s2');
    });

    shotTest('map $label', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final c = await open(tester, size: size);
      c.read(settlerAutopilotProvider).setEnabled(true);
      await settle(tester, frames: 80, realMs: 5);
      c.read(gameControllerProvider).selectUnit('s1');
      await settle(tester, frames: 20);
      await shoot(tester, '5-selected-settler-$label', ratio: 2);
      c.read(settlerAutopilotProvider).takeOver('s1');
      await settle(tester, frames: 10);
      await shoot(tester, '6-selected-by-hand-$label', ratio: 2);
    });

    shotTest('round report $label', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final c = await open(tester, size: size);
      c.read(settlerAutopilotProvider).setEnabled(true);
      await settle(tester, frames: 80, realMs: 5);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester, frames: 60);
      if (find.byKey(const ValueKey('roundReportChip')).evaluate().isNotEmpty) {
        await shoot(tester, '7-after-round-$label', ratio: 2);
        await tester.tap(find.byKey(const ValueKey('roundReportChip')));
        await settle(tester, frames: 10);
      }
      final done = find.textContaining('DONE');
      if (done.evaluate().isNotEmpty) {
        await tester.tap(done.first);
        await settle(tester, frames: 8);
      }
      await shoot(tester, '8-round-report-$label', ratio: 2);
      await openHub(tester);
      await openSheet(tester);
      await tester.tap(find.byKey(const ValueKey('hubArea-settlers')));
      await settle(tester, frames: 8);
      await tester.tap(find.byKey(const ValueKey('settlerShow-s2')));
      await settle(tester, frames: 40);
      await shoot(tester, '9-goal-on-map-$label', ratio: 2);
    });
  }
}
