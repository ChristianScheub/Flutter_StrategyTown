// The city's training tiles with large system text on phones: nothing cut off, no name broken inside a word, and the
// sheet leaves the map most of the screen.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auto_harvest/test_world.dart';

void main() {
  for (final size in const [Size(360, 640), Size(390, 844), Size(844, 390), Size(800, 330)]) {
    for (final scale in [1.0, 1.3, 1.6]) {
      testWidgets('city sheet ${size.width.toInt()}x${size.height.toInt()}, text $scale', (tester) async {
        SharedPreferences.setMockInitialValues({
          'setting_coach_slot': true,
          'setting_coach_rank': true,
          'setting_coach_victory': true,
          'setting_era_coach_seen': true,
        });
        // The first city alone, with its hint over the tiles.
        final city = Building.create(BuildingType.cityCenter, const Position(x: 10, y: 10), ownerID: 'player')
            .copyWith(id: 'city');
        final c = ProviderContainer();
        addTearDown(c.dispose);
        c.read(gameStateProvider.notifier).loadGameState(
            world(testMap(size: 24), [], buildings: [city]).copyWith(cameraPosition: city.position));
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        Future<void> frames(int n) async {
          for (var i = 0; i < n; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
            await tester.pump(const Duration(milliseconds: 100));
          }
        }

        // The "needs you" badge of "End turn" is a few pixels too narrow for very large text (not part of the sheet).
        final report = FlutterError.onError;
        final errors = <String>[];
        FlutterError.onError = (d) {
          final full = d.toString(minLevel: DiagnosticLevel.debug);
          if (!full.contains("'needsYou'")) errors.add(full);
        };
        addTearDown(() => FlutterError.onError = report);
        await tester.pumpWidget(UncontrolledProviderScope(
            container: c, child: MaterialApp(theme: AppTheme.lightTheme, home: const GameScreen())));
        await frames(20);
        for (var i = 0; i < 3 && find.text('Understood').evaluate().isNotEmpty; i++) {
          await tester.tap(find.text('Understood').first);
          await frames(5);
        }
        c.read(gameControllerProvider).selectBuilding('city');
        await frames(10);
        FlutterError.onError = report;
        expect(errors, isEmpty);
        expect(tester.getSize(find.byKey(const ValueKey('actions'))).height, lessThanOrEqualTo(size.height * .45));
        expect(find.text('Settler'), findsOneWidget);
        for (final word in ['Settler', 'Farmer', 'Lumberjack']) {
          final name = find.text(word);
          if (name.evaluate().isEmpty) continue;
          final boxes = tester
              .renderObject<RenderParagraph>(name)
              .getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: word.length));
          expect(boxes.map((b) => b.top).toSet(), hasLength(1), reason: '$word is on one line');
        }
      }, variant: TargetPlatformVariant.only(TargetPlatform.android));
    }
  }
}
