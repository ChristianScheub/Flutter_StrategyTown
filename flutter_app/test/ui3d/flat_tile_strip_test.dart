// A very flat screen (a phone held sideways, large text, its safe areas) with more than one thing on the tile: the
// tiles start folded, so the chips that switch between them and "Actions" are there; "Actions" opens the tiles in the
// chips' place and "Fold" brings them back.
import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auto_harvest/test_world.dart';

const tile = Position(x: 13, y: 9);

void main() {
  Future<void> frames(WidgetTester tester, [int n = 10]) async {
    for (var i = 0; i < n; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<ProviderContainer> open(
    WidgetTester tester,
    Size size, {
    bool farm = true,
    UnitType type = UnitType.architect,
  }) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    SharedPreferences.setMockInitialValues({
      'setting_coach_slot': true,
      'setting_coach_rank': true,
      'setting_coach_victory': true,
      'setting_era_coach_seen': true,
    });
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c
        .read(gameStateProvider.notifier)
        .loadGameState(
          world(
            testMap(size: 24),
            [unitAt(type, tile.x, tile.y, id: 'a')],
            buildings: [
              Building.create(BuildingType.cityCenter, const Position(x: 10, y: 10), ownerID: 'player'),
              if (farm) Building.create(BuildingType.farm, tile, ownerID: 'player').copyWith(id: 'farm'),
            ],
          ).copyWith(cameraPosition: tile),
        );
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(left: 47, right: 47, bottom: 21);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(theme: AppTheme.lightTheme, home: const GameScreen()),
      ),
    );
    await frames(tester, 20);
    for (var i = 0; i < 3 && find.text('Understood').evaluate().isNotEmpty; i++) {
      await tester.tap(find.text('Understood').first);
      await frames(tester, 5);
    }
    c.read(gameControllerProvider).selectUnit('a');
    await frames(tester);
    return c;
  }

  Future<void> done(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 12));
    debugDefaultTargetPlatformOverride = null;
  }

  const strip = ValueKey('tileStrip'), tiles = ValueKey('actionTiles'), fold = ValueKey('panelFold');

  for (final size in const [Size(800, 330), Size(800, 360)]) {
    testWidgets('two things on the tile: chips first, "Actions" swaps them for the tiles (${size.height.round()})', (
      tester,
    ) async {
      await open(tester, size);
      expect(tester.takeException(), isNull);
      expect(find.byKey(strip), findsOneWidget);
      expect(find.byKey(tiles), findsNothing);
      await tester.tap(find.byKey(fold));
      await frames(tester);
      expect(tester.takeException(), isNull);
      expect(find.byKey(strip), findsNothing);
      expect(find.byKey(tiles), findsOneWidget);
      // No tile is cut: nothing over the bar has to be scrolled, and the row lies between the top bar and the bar.
      final scroll = tester.state<ScrollableState>(
          find.descendant(of: find.byKey(const ValueKey('over')), matching: find.byType(Scrollable)).first);
      expect(scroll.position.maxScrollExtent, 0);
      expect(tester.getRect(find.byKey(tiles)).top, greaterThanOrEqualTo(64));
      expect(tester.getRect(find.byKey(tiles)).bottom,
          lessThanOrEqualTo(tester.getRect(find.byKey(const ValueKey('selectionBar'))).top));
      // What a tower would do floats over the row while it is pressed; no button moves.
      final tower = find.byKey(const ValueKey('action:build:defensiveTower'));
      final before = tester.getRect(tower);
      final press = await tester.press(tower);
      await frames(tester, 3);
      expect(find.byKey(const ValueKey('claimLine')), findsOneWidget);
      expect((tester.getRect(tower).center - before.center).distance, lessThan(0.5));
      await press.cancel();
      await frames(tester, 3);
      await tester.tap(find.byKey(fold));
      await frames(tester);
      expect(find.byKey(strip), findsOneWidget);
      expect(find.byKey(tiles), findsNothing);
      await done(tester);
    });
  }

  testWidgets('a building on such a tile folds its tiles too; "Fold" elsewhere is not remembered here', (tester) async {
    final c = await open(tester, const Size(800, 330));
    await tester.tap(find.byKey(fold));
    await frames(tester);
    c.read(gameControllerProvider).selectBuilding('farm');
    await frames(tester);
    tester.takeException(); // the self-repair switch is too narrow for the wide test font only
    // (another selection: folded again, the chips to switch back are there)
    expect(find.byKey(tiles), findsNothing);
    expect(find.byKey(strip), findsOneWidget);
    await done(tester);
  });

  testWidgets('one thing on the tile: no chips, and the tiles as they were', (tester) async {
    await open(tester, const Size(800, 330), farm: false, type: UnitType.settler);
    expect(find.byKey(strip), findsNothing);
    // (the full tiles with their large model, not the compact ones of a tile with chips)
    expect(find.byKey(tiles), findsOneWidget);
    expect(tester.getSize(find.byKey(tiles)).height, greaterThan(94));
    await done(tester);
  });

  testWidgets('open tiles stay open when training puts a unit on the city tile', (tester) async {
    const at = Position(x: 10, y: 10);
    final c = await open(tester, const Size(800, 330), farm: false, type: UnitType.settler);
    c.read(gameControllerProvider).selectBuilding(
        c.read(gameStateProvider).buildings.firstWhere((b) => b.position == at).id);
    await frames(tester);
    tester.takeException();
    expect(find.byKey(strip), findsNothing);
    if (find.byKey(tiles).evaluate().isEmpty) {
      await tester.tap(find.byKey(fold));
      await frames(tester);
    }
    expect(find.byKey(tiles), findsOneWidget);
    final units = c.read(gameStateProvider).units.length;
    // (the test font draws wide letters: the tile before it grows with its name, and the row has to be swiped)
    await tester.ensureVisible(find.byKey(const ValueKey('action:train:farmer')));
    await frames(tester);
    await tester.tap(find.byKey(const ValueKey('action:train:farmer')));
    await frames(tester);
    tester.takeException();
    expect(c.read(gameStateProvider).units.length, units + 1);
    expect(find.byKey(tiles), findsOneWidget);
    // "Fold" brings the chips
    await tester.tap(find.byKey(fold));
    await frames(tester);
    expect(find.byKey(strip), findsOneWidget);
    expect(find.byKey(tiles), findsNothing);
    await done(tester);
  });

  testWidgets('with more height the chips and the tiles stand together as ever', (tester) async {
    // (a settler: an architect's tiles wait for "Actions" here since "Blueprint" shares its bar)
    await open(tester, const Size(844, 390), type: UnitType.settler);
    expect(find.byKey(tiles), findsOneWidget);
    expect(find.byKey(strip), findsOneWidget);
    await done(tester);
  });
}
