// "Find settler", "Go to city" and "Go to rival capital" bring their target back into free view after the player has
// moved the map away from it, held upright and sideways.
import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/hud/action_panel_3d.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auto_harvest/test_world.dart';

const settlerAt = Position(x: 8, y: 28);
const cityAt = Position(x: 14, y: 14);
const rivalAt = Position(x: 30, y: 12);
const elsewhere = Position(x: 30, y: 30);

void main() {
  GameState start({required bool city, bool fog = false}) => world(testMap(size: 40), [
        unitAt(UnitType.settler, settlerAt.x, settlerAt.y, id: 'me'),
        // (with fog of war the rival's city is known because one of the player's units sees it)
        if (fog) unitAt(UnitType.soldierTroop, rivalAt.x - 1, rivalAt.y, id: 'scout'),
      ], buildings: [
        if (city) Building.create(BuildingType.cityCenter, cityAt, ownerID: 'player'),
        Building.create(BuildingType.cityCenter, rivalAt, ownerID: 'ai_player'),
      ]).copyWith(fogOfWar: fog);

  Future<void> frames(WidgetTester tester, [int n = 10]) async {
    for (var i = 0; i < n; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  for (final (label, size) in const [
    ('upright 390x844', Size(390, 844)),
    ('sideways 844x390', Size(844, 390)),
    ('sideways 800x330', Size(800, 330)),
  ]) {
    Future<ProviderContainer> open(WidgetTester tester, {bool city = true, bool fog = false}) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      SharedPreferences.setMockInitialValues({'setting_coach_slot': true, 'setting_coach_rank': true});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(gameStateProvider.notifier).loadGameState(start(city: city, fog: fog));
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(UncontrolledProviderScope(
          container: c, child: MaterialApp(theme: AppTheme.lightTheme, home: const GameScreen())));
      await frames(tester, 20);
      for (var i = 0; i < 3 && find.text('Understood').evaluate().isNotEmpty; i++) {
        await tester.tap(find.text('Understood').first);
        await frames(tester, 5);
      }
      return c;
    }

    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      debugDefaultTargetPlatformOverride = null;
    }

    Future<void> panAway(WidgetTester tester, ProviderContainer c, Position target) async {
      c.read(gameMapControllerProvider)!.jumpToPosition!(elsewhere);
      await frames(tester);
      final at = c.read(gameMapControllerProvider)!.screenOf!(target)!;
      expect((Offset.zero & size).contains(at), isFalse, reason: 'the target is off the screen before the tap');
    }

    Future<void> quick(WidgetTester tester, String key) async {
      await tester.tap(find.byKey(const ValueKey('barMore')).first);
      await frames(tester, 5);
      final entry = find.byKey(ValueKey(key));
      await tester.ensureVisible(entry);
      await frames(tester, 2);
      await tester.tap(entry);
      await frames(tester, 15);
    }

    /// The target stands in the middle part of the screen, under no panel.
    void expectInView(WidgetTester tester, ProviderContainer c, Position target) {
      final at = c.read(gameMapControllerProvider)!.screenOf!(target)!;
      expect(at.dx, inInclusiveRange(size.width * 0.4, size.width * 0.6), reason: 'across: $at');
      // (held sideways the middle lies under the sheet: the target stands above it)
      expect(at.dy, inInclusiveRange(size.height > size.width ? size.height * 0.4 : 64, size.height * 0.6), reason: 'down: $at');
      for (final panel in find.byType(ActionPanel3D).evaluate()) {
        final box = panel.renderObject! as RenderBox;
        if (box.size.isEmpty) continue;
        expect((box.localToGlobal(Offset.zero) & box.size).contains(at), isFalse, reason: 'under the panel: $at');
      }
      expect(tester.takeException(), isNull);
    }

    testWidgets('Find settler brings the settler into view again ($label)', (tester) async {
      final c = await open(tester);
      await quick(tester, 'quick-settler');
      await panAway(tester, c, settlerAt);
      // (the engine's camera position is the settler's already: only the command itself can move the map)
      expect(c.read(gameStateProvider).cameraPosition, settlerAt);
      await quick(tester, 'quick-settler');
      expect(c.read(selectionProvider).unitId, 'me');
      expectInView(tester, c, settlerAt);
      await close(tester);
    });

    // From a view near by, with nothing selected: the keep-clear of the settler's move tiles must not take the view away.
    testWidgets('Find settler from a view near by, nothing selected before ($label)', (tester) async {
      final c = await open(tester);
      for (final (dx, dy) in const [(8, 4), (6, 2), (2, 6), (8, 6), (4, 8), (4, -4), (-4, 4), (-6, -6)]) {
        c.read(gameControllerProvider).clearSelection();
        await frames(tester, 3);
        c.read(gameMapControllerProvider)!.jumpToPosition!(Position(x: settlerAt.x - dx, y: settlerAt.y - dy));
        await frames(tester);
        c.read(gameControllerProvider).jumpToFirstSettler();
        await frames(tester, 15);
        expectInView(tester, c, settlerAt);
      }
      await close(tester);
    });

    testWidgets('a move right after the tap is not undone ($label)', (tester) async {
      final c = await open(tester);
      c.read(gameControllerProvider).jumpToFirstSettler();
      await tester.pump();
      c.read(gameMapControllerProvider)!.jumpToPosition!(elsewhere);
      await frames(tester, 15);
      final at = c.read(gameMapControllerProvider)!.screenOf!(settlerAt)!;
      expect((Offset.zero & size).contains(at), isFalse, reason: 'the view stays where the player took it: $at');
      expect(tester.takeException(), isNull);
      await close(tester);
    });

    testWidgets('leaving the screen right after the tap throws nothing ($label)', (tester) async {
      final c = await open(tester);
      c.read(gameControllerProvider).jumpToFirstSettler();
      await tester.pump();
      await close(tester);
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('Go to rival capital with fog of war keeps it clear of the sheet ($label)', (tester) async {
      final c = await open(tester, fog: true);
      c.read(gameControllerProvider).selectUnit('me');
      await frames(tester);
      await panAway(tester, c, rivalAt);
      await quick(tester, 'quick-rival');
      expectInView(tester, c, rivalAt);
      await close(tester);
    });

    testWidgets('the gold button before the first city does it too ($label)', (tester) async {
      final c = await open(tester, city: false);
      final button = find.widgetWithText(FilledButton, 'Find settler');
      await tester.tap(button.first);
      await frames(tester, 15);
      c.read(gameControllerProvider).clearSelection();
      await panAway(tester, c, settlerAt);
      await tester.tap(button.first);
      await frames(tester, 15);
      expectInView(tester, c, settlerAt);
      await close(tester);
    });

    testWidgets('Go to city brings the city into view again ($label)', (tester) async {
      final c = await open(tester);
      await quick(tester, 'quick-city');
      await panAway(tester, c, cityAt);
      await quick(tester, 'quick-city');
      expectInView(tester, c, cityAt);
      await close(tester);
    });

    testWidgets('Go to rival capital brings it into view again ($label)', (tester) async {
      final c = await open(tester);
      await quick(tester, 'quick-rival');
      await panAway(tester, c, rivalAt);
      await quick(tester, 'quick-rival');
      expectInView(tester, c, rivalAt);
      await close(tester);
    });

    testWidgets('with reduced motion the view is there without a flight ($label)', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final c = await open(tester);
      await panAway(tester, c, settlerAt);
      final map = tester.state<GameMap3DState>(find.byType(GameMap3D));
      final before = map.camera.centerTile;
      c.read(gameControllerProvider).jumpToFirstSettler();
      // Nothing moves until the panels are measured; then the view is there in one step.
      final seen = <(int, int)>{};
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        seen.add(map.camera.centerTile);
      }
      expect(seen.length, lessThanOrEqualTo(2), reason: '$before $seen');
      await frames(tester, 5);
      expectInView(tester, c, settlerAt);
      await close(tester);
    });
  }
}
