// The folded chip of the round report: its X puts it away until the report is opened again, and it stands under the
// tools of the top right corner, over nothing.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_service.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_hud_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/reach_legend.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_report.dart';
import 'package:flutter_city_frontend/ui3d/widgets/mini_map_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'era_world.dart';

const _chip = ValueKey('roundReportChip');

Future<void> _settle(WidgetTester tester, {int frames = 6}) async {
  for (var i = 0; i < frames; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 250));
  }
}

/// A mission in its second round, so that there is a report.
Future<ProviderContainer> _game(WidgetTester tester, Size size, {GameState? start, Locale? locale}) async {
  Campaign.install();
  // (the tips about the era and about winning would lie over the top of the screen)
  SharedPreferences.setMockInitialValues({'setting_era_coach_seen': true, 'setting_coach_victory': true});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer();
  addTearDown(container.dispose);
  container.read(gameStateProvider.notifier).loadGameState(
      start ?? ScenarioStart.build(Campaign.byId('genghis_01')!.resolve(const GameSetup()), worldSeed: 1).state);
  await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
          locale: locale,
          localizationsDelegates: AppTexts.delegates, supportedLocales: AppTexts.locales, home: const GameScreen())));
  await _settle(tester);
  await _nextRound(tester);
  return container;
}

Future<void> _nextRound(WidgetTester tester) async {
  tester.widget<GameHud3D>(find.byType(GameHud3D)).onEndTurn();
  await _settle(tester, frames: 30);
  // (an urgent report opens by itself)
  if (find.byType(RoundReportView).evaluate().isNotEmpty) await _close(tester);
}

VoidCallback _more(WidgetTester tester) => tester.widget<GameHud3D>(find.byType(GameHud3D)).moreMenu!.onReport!;

Future<void> _close(WidgetTester tester) async {
  await tester.tap(find.descendant(of: find.byType(RoundReportView), matching: find.byIcon(Icons.close)));
  await _settle(tester, frames: 2);
}

Future<void> _leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(minutes: 2));
}

/// The report of the round in a fresh, not closed state: its chip.
Future<void> _showChip(WidgetTester tester) async {
  if (find.byKey(_chip).evaluate().isNotEmpty) return;
  _more(tester)();
  await _settle(tester, frames: 2);
  // Folded again by "More", which is not its X.
  _more(tester)();
  await _settle(tester, frames: 2);
}

void main() {
  testWidgets('the X puts the chip away until "More" opens the report again; the next round has one', (tester) async {
    await _game(tester, const Size(390, 844));
    await _showChip(tester);
    expect(find.byKey(_chip), findsOneWidget);
    await tester.tap(find.byKey(_chip));
    await _settle(tester, frames: 2);
    await _close(tester);
    expect(find.byKey(_chip), findsNothing);
    expect(find.byType(RoundReportView), findsNothing);
    _more(tester)();
    await _settle(tester, frames: 2);
    expect(find.byType(RoundReportView), findsOneWidget);
    await _close(tester);
    expect(find.byKey(_chip), findsNothing);
    // Esc counts as the X.
    _more(tester)();
    await _settle(tester, frames: 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await _settle(tester, frames: 2);
    expect(find.byType(RoundReportView), findsNothing);
    expect(find.byKey(_chip), findsNothing);
    await _nextRound(tester);
    await _showChip(tester);
    expect(find.byKey(_chip), findsOneWidget);
    await _leave(tester);
  });

  for (final size in const [Size(390, 844), Size(360, 640), Size(844, 390), Size(800, 330)]) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('the chip stands under the tools and over nothing ($size, text $scale)', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await _game(tester, size);
        await _showChip(tester);
        final flag = find.byKey(const ValueKey('mission-goals-open'));
        Future<void> check() async {
          final chip = tester.getRect(find.byKey(_chip));
          final tools = tester.getRect(find.byKey(const ValueKey('defenseView')));
          final goals = tester.getRect(find.byKey(const ValueKey('missionSpot')));
          expect(chip.height, greaterThanOrEqualTo(48));
          expect(chip.top, greaterThan(tools.bottom));
          expect(chip.top - tools.bottom, lessThan(24));
          expect(chip.right, closeTo(size.width - 10, 1));
          expect(chip.overlaps(goals), isFalse, reason: 'chip $chip, goals $goals');
          expect(chip.overlaps(tester.getRect(find.byType(MiniMap3D))), isFalse, reason: 'chip $chip');
        }

        await check();
        if (flag.hitTestable().evaluate().isNotEmpty) {
          await tester.tap(flag);
          await _settle(tester, frames: 3);
          await check();
        }
        expect(tester.takeException(), isNull);
        await _leave(tester);
      });
    }
  }

  testWidgets('the capital countdown stays under the chip on a low phone, also with a unit selected', (tester) async {
    final container = await _game(tester, const Size(360, 640), start: eraWorld());
    await _showChip(tester);
    final state = container.read(gameStateProvider);
    // The player holds the capital of a rival: the countdown of it stands on the map.
    container.read(gameStateProvider.notifier).updateState(state.copyWith(
        capitalClaims: const [CapitalClaim(loser: 'a', cityId: 'gone', holder: 'h', lastRound: 40)]));
    await _settle(tester, frames: 3);
    container.read(gameControllerProvider).selectUnit(state.units.firstWhere((u) => u.ownerID == 'h').id);
    await _settle(tester, frames: 3);
    final countdown = tester.getRect(find.byKey(const ValueKey('missionSpot')));
    expect(tester.getRect(find.byKey(_chip)).overlaps(countdown), isFalse, reason: 'countdown $countdown');
    await _leave(tester);
  });

  for (final (size, scale) in const [(Size(800, 330), 2.0), (Size(740, 360), 2.0), (Size(667, 375), 1.3), (Size(667, 375), 2.0), (Size(844, 390), 1.3), (Size(844, 390), 2.0)]) {
    testWidgets('held sideways and low the chip ends above the legend, with numbers where it is narrow ($size, $scale)',
        (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      Campaign.install();
      final base = ScenarioStart.build(Campaign.byId('genghis_01')!.resolve(const GameSetup()), worldSeed: 1).state;
      final me = base.currentPlayerId;
      final mine = base.units.where((u) => u.ownerID == me).toList();
      final container = await _game(tester, size,
          start: base.copyWith(buildings: [
            ...base.buildings,
            DefensiveTower(id: 'tower', position: mine.first.position, ownerID: me, baseAttackValue: 20),
          ]),
          locale: const Locale('de'));
      // A round with a loss, a hit and something that waits.
      final state = container.read(gameStateProvider);
      final own = state.units.where((u) => u.ownerID == me).toList();
      tester.widget<GameHud3D>(find.byType(GameHud3D)).onEndTurn();
      container.read(gameStateProvider.notifier).updateState(state.copyWith(turn: state.turn + 1, units: [
        for (final u in state.units)
          if (u.id == own[1].id) u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: 1)) else if (u.id != own[2].id) u,
      ]));
      await _settle(tester, frames: 30);
      container.read(autoHarvestProvider).onNotices!(
          [AutoNotice(own[0].id, AutoNoticeKind.waiting, 'Wartet', at: own[0].position)]);
      await _settle(tester, frames: 3);
      if (find.byType(RoundReportView).evaluate().isNotEmpty) {
        _more(tester)();
        await _settle(tester, frames: 2);
      }
      // (the open report is taller than so low a window in large text: not what is looked at here)
      tester.takeException();
      await tester.tap(find.byKey(const ValueKey('mission-goals-open')));
      await _settle(tester, frames: 3);
      await tester.tap(find.byKey(const ValueKey('defenseView')));
      await _settle(tester, frames: 3);
      final chip = tester.getRect(find.byKey(_chip));
      final legend = tester.getRect(find.byType(ReachLegend));
      final chips = find.descendant(of: find.byKey(_chip), matching: find.byType(Tooltip));
      // (at 844 dp and a little larger text there is still room for the words)
      final short = size.width < 844 || scale > 1.3;
      expect(chips, findsNWidgets(short ? 3 : 0), reason: 'loss, hit and need, each with its words behind the number');
      expect(chip.bottom, lessThanOrEqualTo(legend.top), reason: 'chip $chip, legend $legend');
      expect(chip.height, greaterThanOrEqualTo(48));
      final rows = {if (short) for (final e in chips.evaluate()) tester.getTopLeft(find.byElementPredicate((x) => x == e)).dy};
      expect(rows.length, lessThanOrEqualTo(2), reason: 'two lines at most');
      expect(legend.height, greaterThanOrEqualTo(44));
      expect(chip.overlaps(tester.getRect(find.byKey(const ValueKey('missionSpot')))), isFalse);
      expect(tester.takeException(), isNull);
      await _leave(tester);
    });
  }

  for (final defence in const [false, true]) {
    testWidgets('a countdown that would end behind the bar lies over the chip (defence view $defence)', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final world = eraWorld();
      final capital = world.buildings.firstWhere((b) => b.ownerID == 'h' && b.type == BuildingType.cityCenter);
      final container = await _game(tester, const Size(360, 640), start: world, locale: const Locale('de'));
      final state = container.read(gameStateProvider);
      final own = state.units.where((u) => u.ownerID == 'h').toList();
      // A round with a loss, a hit and something that waits, and the own capital in a rival's hands.
      tester.widget<GameHud3D>(find.byType(GameHud3D)).onEndTurn();
      container.read(gameStateProvider.notifier).updateState(state.copyWith(turn: state.turn + 1, units: [
        for (final u in state.units)
          if (u.id == own[1].id)
            u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: 1))
          else if (u.id != own[2].id)
            u,
      ]));
      await _settle(tester, frames: 30);
      container.read(autoHarvestProvider).onNotices!([AutoNotice(own[0].id, AutoNoticeKind.waiting, 'Wartet', at: own[0].position)]);
      await _settle(tester, frames: 3);
      if (find.byType(RoundReportView).evaluate().isNotEmpty) {
        _more(tester)();
        await _settle(tester, frames: 2);
      }
      container.read(gameStateProvider.notifier).updateState(container.read(gameStateProvider).copyWith(
          capitalClaims: [CapitalClaim(loser: 'h', cityId: capital.id, holder: 'a', lastRound: 40)]));
      await _settle(tester, frames: 4);
      if (defence) {
        await tester.tap(find.byKey(const ValueKey('defenseView')));
        await _settle(tester, frames: 30);
      }
      // (the open report is taller than the screen in large text: not what is looked at here)
      tester.takeException();
      expect(find.byKey(const ValueKey('capital-options')).hitTestable(), findsOneWidget);
      await _leave(tester);
    });
  }

  testWidgets('urgent news open the report also after its X', (tester) async {
    final container = await _game(tester, const Size(390, 844));
    await _showChip(tester);
    await tester.tap(find.byKey(_chip));
    await _settle(tester, frames: 2);
    await _close(tester);
    expect(find.byType(RoundReportView), findsNothing);
    final unit = container.read(gameStateProvider).units.first;
    container.read(autoHarvestProvider).onNotices!([AutoNotice(unit.id, AutoNoticeKind.removed, 'Gone', at: unit.position)]);
    await _settle(tester, frames: 2);
    expect(find.byType(RoundReportView), findsOneWidget);
    await _leave(tester);
  });
}
