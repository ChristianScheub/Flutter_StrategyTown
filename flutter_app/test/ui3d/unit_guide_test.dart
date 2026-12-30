// The question mark of a selected unit on the real game screen: it opens the unit's page in "How to play", and closing that
// leads back to the map with the unit still selected.
import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_section.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_window.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auto_harvest/test_world.dart';

void main() {
  Future<void> frames(WidgetTester tester, [int n = 10]) async {
    for (var i = 0; i < n; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  for (final (label, size, scale) in const [('phone', Size(390, 844), 1.0), ('narrow, large text', Size(360, 740), 1.3)]) {
    testWidgets('it opens the page of the unit, which stays selected ($label)', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final unit = UnitFactory.createUnit(UnitType.settler, const Position(x: 10, y: 10), ownerID: 'player');
      c.read(gameStateProvider.notifier).loadGameState(world(testMap(size: 24), [unit]).copyWith(cameraPosition: unit.position));
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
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
      c.read(gameControllerProvider).selectUnit(unit.id);
      await frames(tester);
      await tester.tap(find.byKey(const ValueKey('info')));
      await frames(tester);
      await tester.tap(find.byKey(const ValueKey('unitGuide')));
      await frames(tester);
      expect(find.byKey(ValueKey('codex-page-${CodexRef.unit(UnitType.settler)}')), findsOneWidget);

      await tester.tap(find.descendant(of: find.byType(CodexWindow), matching: find.byIcon(Icons.close)));
      await frames(tester);
      expect(find.byType(CodexWindow), findsNothing);
      expect(c.read(selectionProvider).unitId, unit.id);
      debugDefaultTargetPlatformOverride = null;
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }
}
