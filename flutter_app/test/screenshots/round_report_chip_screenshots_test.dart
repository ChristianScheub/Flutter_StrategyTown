// Pictures of the folded round report under the tools of the top right corner: runs only with
// --dart-define=SCREENSHOTS=true (see docs/pr-screenshots/README.md).
@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_service.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_hud_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_report.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui3d/era_world.dart';
import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');

void main() {
  setUpAll(loadFonts);

  for (final (size, scale) in const [
    (Size(390, 844), 1.0),
    (Size(360, 640), 1.0),
    (Size(360, 640), 2.0),
    (Size(844, 390), 1.0),
    (Size(800, 330), 1.0),
    (Size(800, 330), 2.0),
  ]) {
    final name = 'bericht-kachel-${size.width.toInt()}x${size.height.toInt()}${scale > 1 ? '-schrift2' : ''}';
    testWidgets(name, skip: !enabled, (tester) async {
      Campaign.install();
      SharedPreferences.setMockInitialValues({'setting_era_coach_seen': true, 'setting_coach_victory': true});
      useSize(tester, size);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final start = ScenarioStart.build(Campaign.byId('varga_06')!.resolve(const GameSetup()), worldSeed: 1).state;
      final me = start.currentPlayerId;
      final at = start.units.firstWhere((u) => u.ownerID == me).position;
      // A tower of the player's, so that the defence view has its legend.
      container.read(gameStateProvider.notifier).loadGameState(start.copyWith(
          buildings: [...start.buildings, DefensiveTower(id: 'shot-tower', position: at, ownerID: me, baseAttackValue: 20)]));
      await tester.pumpWidget(shootable(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.darkTheme,
              locale: const Locale('de'),
              localizationsDelegates: AppTexts.delegates,
              supportedLocales: AppTexts.locales,
              home: const GameScreen()))));
      await settle(tester);
      tester.widget<GameHud3D>(find.byType(GameHud3D)).onEndTurn();
      await settle(tester, frames: 50);
      final chip = find.byKey(const ValueKey('roundReportChip'));
      VoidCallback more() => tester.widget<GameHud3D>(find.byType(GameHud3D)).moreMenu!.onReport!;
      // Folded by "More" (not its X), so that the chip stands.
      Future<void> fold() async {
        // (the open report is taller than a 800x330 window at text 2.0: not what these pictures are about)
        if (scale > 1) tester.takeException();
        if (find.byType(RoundReportView).evaluate().isEmpty) return;
        more()();
        await settle(tester, frames: 6);
      }

      await fold();
      final flag = find.byKey(const ValueKey('mission-goals-open'));
      Future<void> pair(String kind) async {
        await shoot(tester, '$name-$kind-ziel-zu');
        if (flag.hitTestable().evaluate().isEmpty) return;
        await tester.tap(flag);
        await settle(tester, frames: 8);
        await shoot(tester, '$name-$kind-ziel-auf');
        await tester.tap(find.byKey(const ValueKey('mission-goals-close')));
        await settle(tester, frames: 8);
      }

      expect(chip, findsOneWidget);
      await pair('ruhig');
      final unit = container.read(gameStateProvider).units.firstWhere((u) => u.ownerID == me);
      container.read(autoHarvestProvider).onNotices!([
        AutoNotice(unit.id, AutoNoticeKind.removed, 'Auftrag beendet', at: unit.position),
        AutoNotice(unit.id, AutoNoticeKind.waiting, 'Wartet auf dich', at: unit.position),
      ]);
      await settle(tester, frames: 6);
      await fold();
      await pair('unruhig');
      await tester.tap(find.byKey(const ValueKey('defenseView')));
      await settle(tester, frames: 8);
      await shoot(tester, '$name-abwehr');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 2));
    });
  }

  // Held sideways and low: the narrow chip with numbers, above the legend of the defence view.
  for (final (size, scale) in const [(Size(800, 330), 2.0), (Size(740, 360), 2.0), (Size(667, 375), 1.3), (Size(844, 390), 2.0)]) {
    final name = 'bericht-kachel-kurz-${size.width.toInt()}x${size.height.toInt()}';
    testWidgets(name, skip: !enabled, (tester) async {
      Campaign.install();
      SharedPreferences.setMockInitialValues({'setting_era_coach_seen': true, 'setting_coach_victory': true});
      useSize(tester, size);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final base = ScenarioStart.build(Campaign.byId('genghis_01')!.resolve(const GameSetup()), worldSeed: 1).state;
      final me = base.currentPlayerId;
      final at = base.units.firstWhere((u) => u.ownerID == me).position;
      container.read(gameStateProvider.notifier).loadGameState(base.copyWith(
          buildings: [...base.buildings, DefensiveTower(id: 'shot-tower', position: at, ownerID: me, baseAttackValue: 20)]));
      await tester.pumpWidget(shootable(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.darkTheme,
              locale: const Locale('de'),
              localizationsDelegates: AppTexts.delegates,
              supportedLocales: AppTexts.locales,
              home: const GameScreen()))));
      await settle(tester);
      final state = container.read(gameStateProvider);
      final own = state.units.where((u) => u.ownerID == me).toList();
      tester.widget<GameHud3D>(find.byType(GameHud3D)).onEndTurn();
      // A round with a loss, a hit and something that waits.
      container.read(gameStateProvider.notifier).updateState(state.copyWith(turn: state.turn + 1, units: [
        for (final u in state.units)
          if (u.id == own[1].id)
            u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: 1))
          else if (u.id != own[2].id)
            u,
      ]));
      await settle(tester, frames: 50);
      container.read(autoHarvestProvider).onNotices!(
          [AutoNotice(own[0].id, AutoNoticeKind.waiting, 'Wartet', at: own[0].position)]);
      await settle(tester, frames: 6);
      if (find.byType(RoundReportView).evaluate().isNotEmpty) {
        tester.widget<GameHud3D>(find.byType(GameHud3D)).moreMenu!.onReport!();
        await settle(tester, frames: 6);
      }
      // (the open report is taller than so low a window in large text: not what these pictures are about)
      tester.takeException();
      await tester.tap(find.byKey(const ValueKey('mission-goals-open')));
      await settle(tester, frames: 8);
      await tester.tap(find.byKey(const ValueKey('defenseView')));
      // (long enough for the snack bar of the defence view to leave)
      await settle(tester, frames: 70);
      await shoot(tester, name);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 2));
    });
  }

  // The own capital lost on a small phone in very large text: the countdown, which would end behind the bar below the
  // chip, lies over it.
  testWidgets('bericht-kachel-countdown', skip: !enabled, (tester) async {
    SharedPreferences.setMockInitialValues({'setting_era_coach_seen': true, 'setting_coach_victory': true});
    useSize(tester, const Size(360, 640));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final world = eraWorld();
    final capital = world.buildings.firstWhere((b) => b.ownerID == 'h' && b.type == BuildingType.cityCenter);
    container.read(gameStateProvider.notifier).loadGameState(world);
    await tester.pumpWidget(shootable(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.darkTheme,
            locale: const Locale('de'),
            localizationsDelegates: AppTexts.delegates,
            supportedLocales: AppTexts.locales,
            home: const GameScreen()))));
    await settle(tester);
    final state = container.read(gameStateProvider);
    final own = state.units.where((u) => u.ownerID == 'h').toList();
    tester.widget<GameHud3D>(find.byType(GameHud3D)).onEndTurn();
    container.read(gameStateProvider.notifier).updateState(state.copyWith(turn: state.turn + 1, units: [
      for (final u in state.units)
        if (u.id == own[1].id)
          u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: 1))
        else if (u.id != own[2].id)
          u,
    ]));
    await settle(tester, frames: 50);
    container.read(autoHarvestProvider).onNotices!(
        [AutoNotice(own[0].id, AutoNoticeKind.waiting, 'Wartet', at: own[0].position)]);
    await settle(tester, frames: 6);
    if (find.byType(RoundReportView).evaluate().isNotEmpty) {
      tester.widget<GameHud3D>(find.byType(GameHud3D)).moreMenu!.onReport!();
      await settle(tester, frames: 6);
    }
    tester.takeException();
    container.read(gameStateProvider.notifier).updateState(container.read(gameStateProvider).copyWith(
        capitalClaims: [CapitalClaim(loser: 'h', cityId: capital.id, holder: 'a', lastRound: 40)]));
    await settle(tester, frames: 30);
    await shoot(tester, 'bericht-kachel-countdown');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  });
}
