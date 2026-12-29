// The full screen of a finished part, at the sizes of a phone and with large text.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/ui3d/hud/part_news.dart';
import 'package:flutter_city_frontend/ui3d/hud/part_stamp.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

const _news = PartNews(
    mission: 'genghis_01', done: 1, total: 2, finished: ['camp'], goals: ['cart'], newEnemies: true, place: Position(x: 4, y: 16));

void main() {
  for (final size in const [Size(390, 844), Size(844, 390), Size(360, 640), Size(800, 330)]) {
    for (final scale in const [1.3, 2.0]) {
      testWidgets('both buttons stay in reach at ${size.width}x${size.height}, text $scale', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        var shown = false, done = false;
        await tester.pumpWidget(MaterialApp(
            localizationsDelegates: AppTexts.delegates,
            supportedLocales: AppTexts.locales,
            home: PartStamp(news: _news, onDone: () => done = true, onShow: () => shown = true)));
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
        expect(find.text('Part 1 of 2 done'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('partShow')));
        await tester.tap(find.byKey(const ValueKey('partContinue')));
        expect((shown, done), (true, true));
      });
    }
  }
}
