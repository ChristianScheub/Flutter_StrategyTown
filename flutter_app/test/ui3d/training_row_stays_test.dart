// Training several units in a row: the first one that stands on the tile brings chips over the panel. The tile under the
// finger must stay where it is, so that the next tap hits the same unit.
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

void main() {
  const at = Position(x: 13, y: 9);

  Future<void> frames(WidgetTester tester, [int n = 10]) async {
    for (var i = 0; i < n; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<ProviderContainer> open(WidgetTester tester, Size size, BuildingType type, {String select = 'trainer', double text = 1}) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    SharedPreferences.setMockInitialValues({
      'setting_coach_slot': true,
      'setting_coach_rank': true,
      'setting_coach_victory': true,
      'setting_era_coach_seen': true,
    });
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final state = world(testMap(size: 24), const [], buildings: [
      Building.create(BuildingType.cityCenter, const Position(x: 10, y: 10), ownerID: 'player').copyWith(id: 'city'),
      Building.create(type, at, ownerID: 'player').copyWith(id: 'trainer'),
    ]);
    final rich = {for (final r in ResourceType.values) r: 50000};
    c.read(gameStateProvider.notifier).loadGameState(state
        .updatePlayerResources('player', state.getPlayerResources('player').addMultiple(rich))
        .copyWith(cameraPosition: at, research: {
          'player': PlayerResearch(completed: {
            for (final t in TechTree.standard.technologies)
              if (!t.id.startsWith('agi')) t.id, // (that one would end the game)
          }),
        }));
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(theme: AppTheme.lightTheme, home: const GameScreen()),
    ));
    await frames(tester, 20);
    for (var i = 0; i < 3 && find.text('Understood').evaluate().isNotEmpty; i++) {
      await tester.tap(find.text('Understood').first);
      await frames(tester, 5);
    }
    c.read(gameControllerProvider).selectBuilding(select);
    await frames(tester);
    return c;
  }

  Future<void> done(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 12));
    debugDefaultTargetPlatformOverride = null;
  }

  final row = find.byKey(const ValueKey('actionTiles'));

  /// The units in the row, the one nearest to the middle of what is shown first.
  List<UnitType> unitsInRow(WidgetTester tester) {
    final middle = tester.getCenter(row).dx;
    final tiles = find.descendant(
        of: row,
        matching: find.byWidgetPredicate(
            (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('action:train:')));
    double off(Key k) => (tester.getCenter(find.byKey(k)).dx - middle).abs();
    final keys = [for (final e in tiles.evaluate()) e.widget.key! as ValueKey<String>]..sort((a, b) => off(a).compareTo(off(b)));
    return [for (final k in keys) UnitType.values.byName(k.value.split(':').last)];
  }

  Finder tileOf(UnitType unit) => find.byKey(ValueKey('action:train:${unit.name}'));

  /// Ten quick taps near the upper edge of the tile of [unit], one short frame between them: each trains it.
  Future<void> tapTenTimes(WidgetTester tester, ProviderContainer c, UnitType unit) async {
    final before = tester.getRect(tileOf(unit));
    final finger = before.topLeft + const Offset(12, 10);
    int trained() => c.read(gameStateProvider).units.where((u) => u.type == unit && u.ownerID == 'player').length;
    final had = c.read(gameStateProvider).units.length, had1 = trained();
    for (var i = 1; i <= 10; i++) {
      await tester.tapAt(finger);
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.takeException(), isNull);
      expect(trained() - had1, i, reason: 'tap $i trains ${unit.name}');
      expect(tester.getRect(tileOf(unit)).topLeft, before.topLeft, reason: 'after tap $i');
    }
    await frames(tester);
    expect(tester.getRect(tileOf(unit)), before);
    expect(c.read(gameStateProvider).units.length, had + 10, reason: 'nothing else was trained');
  }

  for (final (size, type) in const [
    (Size(390, 844), BuildingType.barracks),
    (Size(390, 844), BuildingType.airfield),
    (Size(844, 390), BuildingType.barracks),
    (Size(800, 330), BuildingType.barracks),
  ]) {
    testWidgets('the tile under the finger stays there (${type.name}, ${size.width.round()} x ${size.height.round()})',
        (tester) async {
      final c = await open(tester, size, type);
      var unit = UnitType.paratrooper;
      if (type == BuildingType.airfield) {
        // (its aircraft stand in the place of the tiles; only the troops it trains bring chips)
        await tester.tap(find.byKey(const ValueKey('panelFold')));
        await frames(tester);
        await tester.scrollUntilVisible(tileOf(unit), 60, scrollable: find.descendant(of: row, matching: find.byType(Scrollable)).first);
        await frames(tester);
      } else {
        await tester.drag(row, const Offset(-260, 0));
        await frames(tester);
        unit = unitsInRow(tester).first;
      }
      await tapTenTimes(tester, c, unit);
      if (size.height == 330) {
        // Folded and opened again, the tiles leave the chips their room: they are low now.
        final tall = tester.getSize(row).height;
        for (var i = 0; i < 2; i++) {
          await tester.tap(find.byKey(const ValueKey('panelFold')));
          await frames(tester);
        }
        expect(tester.getSize(row).height, lessThan(tall - 20));
      }
      await done(tester);
    });
  }

  for (final (size, text, what) in const [
    (Size(390, 844), 1.0, 'city'),
    (Size(412, 915), 1.3, 'trainer'), // (here everything fits until the chips come)
    (Size(360, 640), 1.0, 'trainer'),
  ]) {
    testWidgets('also with "Info" open (${size.width.round()} x ${size.height.round()}, text $text, $what)', (tester) async {
      final c = await open(tester, size, BuildingType.barracks, select: what, text: text);
      await tester.tap(find.byKey(const ValueKey('info')));
      await frames(tester);
      await tester.ensureVisible(row);
      await frames(tester);
      final scroll = find.descendant(of: find.byKey(const ValueKey('over-info')), matching: find.byType(Scrollable)).first;
      ScrollPosition info() => tester.state<ScrollableState>(scroll).position;
      await tapTenTimes(tester, c, unitsInRow(tester).first);
      // What went out of view at the top can be read again.
      expect(info().pixels, greaterThan(0));
      await tester.dragFrom(tester.getRect(scroll).topLeft + const Offset(40, 20), const Offset(0, 300));
      await frames(tester);
      expect(info().pixels, 0);
      await done(tester);
    });
  }

  testWidgets('another kind of selection starts at its first tile', (tester) async {
    await open(tester, const Size(390, 844), BuildingType.barracks, select: 'city');
    final scroll = find.descendant(of: row, matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(tileOf(UnitType.architect), 60, scrollable: scroll);
    await tester.drag(row, const Offset(-60, 0));
    await frames(tester);
    expect(tester.state<ScrollableState>(scroll).position.pixels, greaterThan(50));
    await tester.tap(tileOf(UnitType.architect));
    await frames(tester);
    await tester.tap(find.byKey(const ValueKey('strip-architect')));
    await frames(tester);
    expect(tester.state<ScrollableState>(scroll).position.pixels, 0);
    await done(tester);
  });
}
