// Pictures for the "Economy 1" pull request: runs only with
// --dart-define=SCREENSHOTS=true (see docs/pr-screenshots/README.md).
@Tags(['screenshots'])
library;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/auto_upgrade/auto_upgrade_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_settings.dart';
import 'package:flutter_city_frontend/services/auto_upgrade/auto_upgrade_settings.dart';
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
  late Building farm, mine, lumber;
  late List<Building> mineAll;

  Building raised(Building b, int level) {
    var x = b;
    while (x.level < level) {
      x = x.upgrade();
    }
    return x;
  }

  setUpAll(() async {
    await loadFonts();
    GameRng.seed(5);
    final played = withHuman(playedGame(seed: 5, rounds: 45), me);
    mineAll = played.buildings.where((b) => b.ownerID == me && b.type == BuildingType.mine).toList();
    final farms = played.buildings.where((b) => b.ownerID == me && b.type == BuildingType.farm).toList();
    final camps = played.buildings.where((b) => b.ownerID == me && b.type == BuildingType.lumberCamp).toList();
    // Buildings of different levels, as a game of a few hundred rounds has
    // them, and a store that can pay for upgrades.
    final levels = <String, int>{
      farms[0].id: 6,
      mineAll[0].id: 12,
      camps[0].id: 30,
      if (farms.length > 1) farms[1].id: 3,
      if (mineAll.length > 1) mineAll[1].id: 9,
      if (mineAll.length > 2) mineAll[2].id: 5,
      if (camps.length > 1) camps[1].id: 8,
    };
    var s = played.copyWith(buildings: [
      for (final b in played.buildings) levels.containsKey(b.id) ? raised(b, levels[b.id]!) : b,
    ]);
    s = s.updatePlayerResources(
        me, ResourcesCollection(resources: {for (final t in ResourceType.values) t: Resource(type: t, amount: 3000000)}));
    base = s;
    farm = s.buildings.firstWhere((b) => b.id == farms[0].id);
    mine = s.buildings.firstWhere((b) => b.id == mineAll[0].id);
    lumber = s.buildings.firstWhere((b) => b.id == camps[0].id);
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
      {Size size = desktop, Position? at}) async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(state.copyWith(cameraPosition: at ?? state.cameraPosition));
    useSize(tester, size);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: shootable(MaterialApp(theme: theme(), home: const GameScreen(), debugShowCheckedModeBanner: false)),
    ));
    await settle(tester, frames: 6);
    // The areas (and with them auto-upgrade) work in Selective.
    final hubState = c.read(autopilotHubProvider);
    hubState.update(hubState.settings.withMode(ControlMode.selective));
    final controller = c.read(gameMapControllerProvider)!;
    controller.setZoom?.call(0.6);
    if (at != null) controller.jumpToPosition?.call(at);
    await settle(tester);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
    });
    return c;
  }

  // The panel of a farm, a mine and a lumber camp of different levels: the
  // real gain and when the upgrade pays back, desktop and phone.
  for (final (n, name, pick) in [
    ('01', 'farm-lv6', () => farm),
    ('02', 'mine-lv12', () => mine),
    ('03', 'lumber-camp-lv30', () => lumber),
  ]) {
    for (final (label, size) in [
      ('3d-desktop', desktop),
      ('3d-phone', phone),
    ]) {
      shotTest('$name $label', (tester) async {
        final b = pick();
        final c = await open(tester, base, size: size, at: b.position);
        c.read(gameControllerProvider).selectBuilding(b.id);
        await settle(tester, frames: 8);
        expect(find.textContaining('pays back in'), findsWidgets);
        await shoot(tester, '$n-payback-$name-$label');
      });
    }
  }

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('barMore')));
    await settle(tester, frames: 3);
    await tester.tap(find.byKey(const ValueKey('more-autopilot')));
    await settle(tester, frames: 6);
    await tester.scrollUntilVisible(find.byKey(const ValueKey('hubArea-upgrades')), 120,
        scrollable: find.descendant(of: find.byKey(const ValueKey('autopilotHub')), matching: find.byType(Scrollable)).first);
    await settle(tester, frames: 2);
    await tester.tap(find.byKey(const ValueKey('hubArea-upgrades')));
    await settle(tester, frames: 6);
  }

  // The menu entry and the sheet with its switches, limit and cap.
  for (final (label, size) in [
    ('3d-desktop', desktop),
    ('3d-phone', phone),
  ]) {
    shotTest('menu $label', (tester) async {
      await open(tester, base, size: size, at: mine.position);
      await tester.tap(find.byKey(const ValueKey('barMore')));
      await settle(tester, frames: 4);
      expect(find.byKey(const ValueKey('more-autopilot')), findsOneWidget);
      await shoot(tester, '04-auto-upgrade-menu-$label');
    });

    shotTest('sheet $label', (tester) async {
      final c = await open(tester, base, size: size, at: mine.position);
      c.read(autoUpgradeProvider).restore(const AutoUpgradeSettings(
          types: {BuildingType.mine, BuildingType.lumberCamp}, maxPayback: 20, perRound: 5));
      await openSheet(tester);
      expect(find.byKey(const ValueKey('autoUpgradeSheet')), findsOneWidget);
      await shoot(tester, '05-auto-upgrade-settings-$label');
    });
  }

  // The round report after a round with auto-upgrade on.
  for (final (label, size) in [('desktop', desktop), ('phone', phone)]) {
    shotTest('round report $label', (tester) async {
      final c = await open(tester, base, size: size, at: mine.position);
      c.read(autoUpgradeProvider).restore(const AutoUpgradeSettings(
          types: {BuildingType.mine, BuildingType.lumberCamp, BuildingType.farm}, maxPayback: 30, perRound: 5));
      await tester.tap(find.text('END TURN'));
      await settle(tester, frames: 25);
      // A first-time tip can cover the chip on a small screen: read it away first.
      if (find.text('Understood').evaluate().isNotEmpty) {
        await tester.tap(find.text('Understood').first);
        await settle(tester, frames: 4);
      }
      await tester.tap(find.byKey(const ValueKey('roundReportChip')));
      await settle(tester, frames: 6);
      // The "done" section is folded away until it is opened.
      await tester.tap(find.textContaining('DONE'));
      await settle(tester, frames: 4);
      expect(find.textContaining('Auto-upgrade:'), findsWidgets);
      await shoot(tester, '06-round-report-auto-upgrade-$label');
    });
  }
}
