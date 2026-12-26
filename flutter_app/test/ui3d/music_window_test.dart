// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/services/music/music_director.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/widgets/music_window.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(AppTexts.load);

  for (final size in const [Size(390, 844), Size(844, 390), Size(800, 330)]) {
    testWidgets('the music window fits $size with large text, and its switch and slider work', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      tester.platformDispatcher.localesTestValue = [const Locale('de')];
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
              theme: AppTheme.lightTheme,
              localizationsDelegates: AppTexts.delegates,
              supportedLocales: AppTexts.locales,
              home: const Scaffold(body: MusicWindow()))));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Musik spielen'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('music-volume')));
      expect(tester.getSize(find.byKey(const ValueKey('music-volume'))).height, greaterThanOrEqualTo(48));
      await tester.ensureVisible(find.byKey(const ValueKey('music-on')));
      await tester.tap(find.byKey(const ValueKey('music-on')));
      await tester.pumpAndSettle();
      expect(container.read(musicProvider).enabled, isFalse);
      expect(tester.widget<Slider>(find.byKey(const ValueKey('music-volume'))).onChanged, isNull);
    });
  }
}
