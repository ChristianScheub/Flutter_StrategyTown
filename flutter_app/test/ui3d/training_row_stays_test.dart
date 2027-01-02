// Training several units in a row: the first one that stands on the tile brings chips over the panel. The row of tiles
// must stay where it is, so that the next tap hits the same unit.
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

  Future<ProviderContainer> open(WidgetTester tester, Size size, BuildingType type) async {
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
      Building.create(BuildingType.cityCenter, const Position(x: 10, y: 10), ownerID: 'player'),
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
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(theme: AppTheme.lightTheme, home: const GameScreen()),
    ));
    await frames(tester, 20);
    for (var i = 0; i < 3 && find.text('Understood').evaluate().isNotEmpty; i++) {
      await tester.tap(find.text('Understood').first);
      await frames(tester, 5);
    }
    c.read(gameControllerProvider).selectBuilding('trainer');
    await frames(tester);
    return c;
  }

  Future<void> done(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 12));
    debugDefaultTargetPlatformOverride = null;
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
      final row = find.byKey(const ValueKey('actionTiles'));
      if (type == BuildingType.airfield) {
        // (its aircraft stand in the place of the tiles)
        await tester.tap(find.byKey(const ValueKey('panelFold')));
        await frames(tester);
      }
      await tester.drag(row, const Offset(-260, 0));
      await frames(tester);
      // The tile in the middle of what is shown now.
      final shown = tester.getRect(row);
      final tiles = find.descendant(
          of: row,
          matching: find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('action:train:')));
      final keys = [for (final e in tiles.evaluate()) e.widget.key! as ValueKey<String>]
        ..sort((a, b) => (tester.getCenter(find.byKey(a)).dx - shown.center.dx)
            .abs()
            .compareTo((tester.getCenter(find.byKey(b)).dx - shown.center.dx).abs()));
      final tile = find.byKey(keys.first);
      final unit = UnitType.values.byName(keys.first.value.split(':').last);
      final before = tester.getRect(tile);
      final finger = before.topLeft + const Offset(12, 10);
      int trained() => c.read(gameStateProvider).units.where((u) => u.type == unit && u.ownerID == 'player').length;
      final had = c.read(gameStateProvider).units.length;
      // Quick taps, one short frame between them. (an airfield is full after eight: all its tiles then say so)
      final taps = type == BuildingType.airfield ? 7 : 10;
      for (var i = 1; i <= taps; i++) {
        await tester.tapAt(finger);
        await tester.pump(const Duration(milliseconds: 40));
        expect(tester.takeException(), isNull);
        expect(trained(), i, reason: 'tap $i trains ${unit.name}');
        expect(tester.getRect(tile).topLeft, before.topLeft, reason: 'after tap $i');
      }
      await frames(tester);
      expect(tester.getRect(tile), before);
      expect(c.read(gameStateProvider).units.length, had + taps, reason: 'nothing else was trained');
      await done(tester);
    });
  }
}
