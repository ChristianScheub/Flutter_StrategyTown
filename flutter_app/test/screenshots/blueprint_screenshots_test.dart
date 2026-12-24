// Pictures of the blueprint mode on a phone: runs only with --dart-define=SCREENSHOTS=true
// (see docs/pr-screenshots/README.md).
@Tags(['screenshots'])
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/autopilot/architect_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_provider.dart';
import 'package:flutter_city_frontend/services/blueprint/blueprint_runner.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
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
  late Unit a1, a2;

  setUpAll(() async {
    await loadFonts();
    // The numbers on the map are painted without a font family: the test engine's own font would draw blocks.
    for (final family in ['FlutterTest', 'Ahem']) {
      final loader = FontLoader(family);
      loader.addFont(Future.value(
          ByteData.sublistView(File('/opt/fl/flutter/bin/cache/artifacts/material_fonts/Roboto-Bold.ttf').readAsBytesSync())));
      await loader.load();
    }
    GameRng.seed(5);
    final played = withHuman(playedGame(seed: 5, rounds: 45), me);
    capital = played.buildings.firstWhere((b) => b.ownerID == me && b.type == BuildingType.cityCenter).position;
    Position free(int dx, int dy) => Position(x: capital.x + dx, y: capital.y + dy);
    a1 = UnitFactory.createUnit(UnitType.architect, free(2, 2), ownerID: me);
    a2 = UnitFactory.createUnit(UnitType.architect, free(-3, 0), ownerID: me);
    base = played.copyWith(units: [
      for (final u in played.units)
        if (u.position != a1.position && u.position != a2.position) u,
      a1,
      a2,
    ]).updatePlayerResources(
        me, ResourcesCollection(resources: {for (final t in ResourceType.values) t: Resource(type: t, amount: 640)}));
  });

  ThemeData theme() {
    final t = AppTheme.lightTheme;
    const emoji = ['NotoColorEmoji', 'DejaVuSans'];
    return t.copyWith(
      textTheme: t.textTheme.apply(fontFamilyFallback: emoji),
      primaryTextTheme: t.primaryTextTheme.apply(fontFamilyFallback: emoji),
    );
  }

  void shots(String suffix, Size size, double textScale, {bool safe = false, int crowd = 0}) {
    testWidgets('blueprint $suffix', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        // ignore: avoid_print
        if (d.exceptionAsString().contains('overflowed')) print('OVERFLOW $suffix: ${d.toString().split('\n').where((l) => l.contains('overflowed') || l.contains('.dart:')).take(3).join(' | ')}');
      };
      try {
        SharedPreferences.setMockInitialValues({'victory_coach_seen': true});
        final c = ProviderContainer();
        addTearDown(c.dispose);
        c.read(gameStateProvider.notifier).loadGameState(base.copyWith(cameraPosition: capital, units: [
          ...base.units,
          for (var i = 0; i < crowd; i++) UnitFactory.createUnit(UnitType.architect, Position(x: capital.x - 6 + i, y: capital.y + 5), ownerID: me),
        ]));
        if (safe) {
          // The notch and the gesture bar.
          tester.view.padding = size.width > size.height
              ? const FakeViewPadding(left: 47, right: 47, bottom: 21)
              : const FakeViewPadding(top: 47, bottom: 34);
          tester.view.viewPadding = tester.view.padding;
          addTearDown(tester.view.resetPadding);
          addTearDown(tester.view.resetViewPadding);
        }
        useSize(tester, size);
        tester.platformDispatcher.textScaleFactorTestValue = textScale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(UncontrolledProviderScope(
            container: c,
            child: shootable(MaterialApp(theme: theme(), home: const GameScreen(), debugShowCheckedModeBanner: false))));
        await settle(tester, frames: 8);
        final controller = c.read(gameMapControllerProvider)!;
        Future<void> dialog(String name, String opener, {bool expand = false}) async {
          if (expand && find.byKey(const ValueKey('blueprintExpand')).evaluate().isNotEmpty) {
            await tester.tap(find.byKey(const ValueKey('blueprintExpand')));
            await settle(tester, frames: 4);
          }
          if (find.byKey(ValueKey(opener)).evaluate().isEmpty) return;
          await tester.tap(find.byKey(ValueKey(opener)).first);
          await settle(tester, frames: 8);
          await shoot(tester, 'blueprint-$name$suffix', ratio: 2);
          for (final word in ['Keep editing', 'Cancel']) {
            if (find.text(word).evaluate().isEmpty) continue;
            await tester.tap(find.text(word).last);
            await settle(tester, frames: 6);
            break;
          }
        }
        controller.setZoom?.call(0.8);
        final look = Position(x: capital.x + 2, y: capital.y + 2);

        Future<void> closeHints() async {
          for (final label in ['Understood', 'How to win? Open Empire']) {
            final found = find.text(label);
            if (found.evaluate().isEmpty) continue;
            if (label == 'Understood') {
              await tester.tap(found.first);
            } else {
              final row = find.ancestor(of: found.first, matching: find.byType(Row)).first;
              await tester.tap(find.descendant(of: row, matching: find.byIcon(Icons.close)).first, warnIfMissed: false);
            }
            await settle(tester, frames: 6);
          }
        }

        Future<void> picture(String name, {bool move = true}) async {
          if (move) controller.jumpToPosition?.call(look);
          final messenger = tester.stateList<ScaffoldMessengerState>(find.byType(ScaffoldMessenger));
          for (final m in messenger) {
            m.clearSnackBars();
          }
          await settle(tester, frames: 12);
          await shoot(tester, 'blueprint-$name$suffix', ratio: 2);
        }

        Future<void> press(String key) async {
          final behind = key.startsWith('brush-') || key.startsWith('step') || key.startsWith('mode-') || key == 'blueprintKeepRow';
          if (behind && find.byKey(const ValueKey('blueprintExpand')).evaluate().isNotEmpty) {
            await tester.tap(find.byKey(const ValueKey('blueprintExpand')));
            await settle(tester, frames: 4);
          }
          // Sideways there is one row: leave the chosen step, or show the steps, to reach a step.
          if (key.startsWith('step-') && find.byKey(ValueKey(key)).evaluate().isEmpty) {
            for (final way in ['step-back', 'blueprintToggle']) {
              if (find.byKey(ValueKey(key)).evaluate().isNotEmpty || find.byKey(ValueKey(way)).evaluate().isEmpty) continue;
              await tester.tap(find.byKey(ValueKey(way)));
              await settle(tester, frames: 4);
            }
            if (find.byKey(ValueKey(key)).evaluate().isEmpty) return;
          }
          final f = find.byKey(ValueKey(key));
          if (key.startsWith('brush-') && f.evaluate().isEmpty) {
            // (on a phone held sideways the brushes are in the panel's scrolling part)
            await tester.ensureVisible(find.byKey(const ValueKey('blueprintBrushes')));
            await tester.pump();
            tester.state<ScrollableState>(find.descendant(of: find.byKey(const ValueKey('blueprintBrushes')), matching: find.byType(Scrollable))).position.jumpTo(0);
      await tester.pump();
            await tester.scrollUntilVisible(f, 120,
                scrollable: find.descendant(of: find.byKey(const ValueKey('blueprintBrushes')), matching: find.byType(Scrollable)));
          }
          if (f.hitTestable().evaluate().isEmpty) await tester.ensureVisible(f.first);
          await settle(tester, frames: 3);
          await tester.tap(f.first);
          await settle(tester, frames: 6);
        }

        void tapMap(Position p) => tester.widget<GameMap3D>(find.byType(GameMap3D)).planInput!.onTap(p);
        Position at(int dx, int dy) => Position(x: capital.x + dx, y: capital.y + dy);

        await closeHints();
        c.read(gameControllerProvider).selectUnit(a1.id);
        await settle(tester, frames: 8);
        await picture('1-architect');
        if (find.text('Actions').evaluate().isNotEmpty) {
          await tester.tap(find.byKey(const ValueKey('panelFold')));
          await settle(tester, frames: 8);
          await picture('1b-actions');
          await tester.tap(find.byKey(const ValueKey('panelFold')));
          await settle(tester, frames: 8);
        }
        await press('openBlueprint');
        await picture('2-mode');
        await press('brush-library');
        tapMap(at(1, 0));
        await settle(tester, frames: 4);
        await picture('3-building');
        await press('brush-wall');
        await press('blueprintKeepRow');
        await press('brush-library');
        await press('brush-wall');
        await press('mode-ring');
        await picture('4-ring', move: false);
        await press('blueprintKeepRow');
        await press('brush-defensiveTower');
        for (final p in [at(-2, -2), at(2, -2), at(-2, 2), at(3, 0)]) {
          tapMap(p);
          await settle(tester, frames: 3);
          if (c.read(blueprintProvider).stepsOf(a1.id).any((s) => s.type == BuildingType.defensiveTower)) break;
        }
        await press('brush-market');
        for (final p in [at(0, 1), at(1, 1), at(-1, 1), at(0, -1), at(-1, 0)]) {
          tapMap(p);
          await settle(tester, frames: 3);
          if (c.read(blueprintProvider).stepsOf(a1.id).any((s) => s.type == BuildingType.market)) break;
        }
        await press('brush-market');
        final steps = c.read(blueprintProvider).stepsOf(a1.id);
        await press('step-${steps.first.id}');
        await picture('5-step');
        final city = base.buildings.firstWhere((b) => b.ownerID == me && b.type == BuildingType.cityCenter);
        c.read(architectAutopilotProvider).add(city.id, BuildingType.sawmill);
        await press('step-${steps.first.id}');
        await picture('6-cityplan');
        final sites = [for (final jobs in c.read(architectAutopilotProvider).plans.values) for (final j in jobs) if (j.site != null) j.site!];
        if (sites.isNotEmpty) {
          if (find.byKey(const ValueKey('step-back')).evaluate().isNotEmpty) await press('step-back');
          tapMap(sites.first);
          await settle(tester, frames: 6);
          await picture('6a-city-job', move: false);
          await press('blueprintTakeOver');
          await picture('6b-taken-over', move: false);
        } else {
          // ignore: avoid_print
          print('NO CITY SITE $suffix');
        }
        await dialog('12-discard-changes', 'blueprintAbort', expand: true);
        await press('blueprintDone');
        await picture('7-running');
        for (final (name, key) in [('7b-tiles', 'panelFold'), ('7c-info', 'info')]) {
          final button = find.byKey(ValueKey(key));
          if (button.evaluate().isEmpty) continue;
          await tester.tap(button.first);
          await settle(tester, frames: 8);
          await picture(name, move: false);
          await tester.tap(button.first);
          await settle(tester, frames: 8);
        }
        await dialog('13-clear', 'blueprintClear');

        // Short of stone: the card says why.
        final low = c.read(gameStateProvider).updatePlayerResources(
            me, ResourcesCollection(resources: {for (final t in ResourceType.values) t: Resource(type: t, amount: 10)}));
        c.read(gameStateProvider.notifier).updateState(low);
        await settle(tester, frames: 6);
        c.read(gameControllerProvider).selectUnit(a1.id);
        await picture('8-waiting');
        final hub = c.read(autopilotHubProvider);
        hub.update(hub.settings.withPaused(true));
        await picture('9-stopped');
        hub.update(hub.settings.withPaused(false));

        // The overview lists the blueprint.
        c.read(gameControllerProvider).clearSelection();
        await settle(tester, frames: 6);
        final more = find.text('More');
        if (more.evaluate().isNotEmpty) {
          await tester.tap(more.last);
          await settle(tester, frames: 8);
          if (find.byKey(const ValueKey('more-army')).evaluate().isEmpty) {
            // (below the fold on a flat phone)
            await tester.drag(find.byType(Scrollable).last, const Offset(0, -300));
            await settle(tester, frames: 6);
          }
          await press('more-army');
          if (find.text('Busy').evaluate().isNotEmpty) {
            await tester.ensureVisible(find.text('Busy'));
            await settle(tester, frames: 3);
            await tester.tap(find.text('Busy'));
            await settle(tester, frames: 6);
          }
          final row = find.textContaining('Blueprint of Architect');
          if (row.evaluate().isNotEmpty) await tester.ensureVisible(row.first);
          await settle(tester, frames: 6);
          await shoot(tester, 'blueprint-15-army$suffix', ratio: 2);
          Navigator.of(tester.element(find.byType(GameScreen)), rootNavigator: true).popUntil((r) => r.isFirst);
          await settle(tester, frames: 8);
        }

        // A dam, drawn across the water nearest to the capital.
        final water = <Position>[];
        final state = c.read(gameStateProvider);
        for (var r = 1; r < 14 && water.length < 3; r++) {
          for (var dx = -r; dx <= r && water.length < 3; dx++) {
            for (var dy = -r; dy <= r && water.length < 3; dy++) {
              final p = Position(x: capital.x + dx, y: capital.y + dy);
              if ((dx.abs() == r || dy.abs() == r) && state.map.isValidPosition(p) && state.map.getTile(p).type == TileType.water) {
                water.add(p);
              }
            }
          }
        }
        c.read(gameControllerProvider).selectUnit(a2.id);
        await settle(tester, frames: 8);
        await press('openBlueprint');
        await press('brush-dam');
        if (water.isNotEmpty) {
          for (final p in water) {
            tapMap(p);
            await settle(tester, frames: 3);
          }
          controller.jumpToPosition?.call(water.first);
          await picture('16-dam', move: false);
          if (find.byKey(const ValueKey('blueprintExpand')).evaluate().isNotEmpty) {
            await tester.tap(find.byKey(const ValueKey('blueprintExpand')));
            await settle(tester, frames: 6);
            await picture('17-dam-tools', move: false);
          }
        }
        await press('blueprintAbort');
        if (find.byKey(const ValueKey('blueprintConfirm')).evaluate().isNotEmpty) await press('blueprintConfirm');

        // A large ring with gaps and three-digit costs, beside the new X.
        await press('openBlueprint');
        await press('brush-wall');
        await press('mode-ring');
        await press('radius-4');
        await picture('18-ring-wide', move: false);
        await press('blueprintAbort');
        if (find.byKey(const ValueKey('blueprintConfirm')).evaluate().isNotEmpty) await press('blueprintConfirm');

        // The architect is gone.
        c.read(gameControllerProvider).clearSelection();
        final s = c.read(gameStateProvider);
        c.read(gameStateProvider.notifier).updateState(s.copyWith(units: [for (final u in s.units) if (u.id != a1.id) u]));
        await settle(tester, frames: 8);
        await picture('10-needs-you');
        if (find.byKey(const ValueKey('orphanCard')).evaluate().isNotEmpty) {
          await press('orphanCard');
          await picture('11-orphan');
          await dialog('14-discard', 'orphanDiscard');
        }
      } finally {
        await tester.pumpWidget(const SizedBox());
        FlutterError.onError = onError;
        debugDefaultTargetPlatformOverride = null;
      }
    }, skip: !enabled);
  }

  shots('', const Size(390, 844), 1, safe: true);
  shots('-narrow', const Size(360, 640), 1.3, safe: true);
  shots('-sideways', const Size(844, 390), 1, safe: true);
  shots('-sideways-large', const Size(800, 330), 1.3, safe: true);
  shots('-short', const Size(740, 360), 1.3, safe: true);
  shots('-low', const Size(800, 360), 1.3, safe: true);
  shots('-crowd', const Size(800, 330), 1.3, safe: true, crowd: 7);
  shots('-crowd-safe', const Size(844, 390), 1, safe: true, crowd: 7);
}
