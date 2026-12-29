// Every chapter has its picture, and the chapter card shows it only where there is room for it.
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/start/campaign_screen.dart';
import 'package:flutter_city_frontend/screens/start/chapter_portrait.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The ten lives of the concept; a chapter has its picture before it is built.
const lives = ['foundations', 'alexander', 'hannibal', 'caesar', 'genghis', 'frederick', 'napoleon', 'ww1', 'ww2', 'modern'];

void main() {
  setUpAll(Campaign.install);

  test('every chapter has a small picture', () {
    for (final id in {...lives, for (final chapter in Campaign.chapters) chapter.id}) {
      final file = File(chapterPortraitAsset(id));
      expect(file.existsSync(), isTrue, reason: '${file.path}: render it with tool/portraits/render.py');
      expect(file.lengthSync(), lessThan(200 * 1024), reason: file.path);
    }
  });

  Future<void> card(WidgetTester tester, Size size, double scale) async {
    SharedPreferences.setMockInitialValues({'setting_campaign_chapter': 'caesar'});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        localizationsDelegates: AppTexts.delegates,
        supportedLocales: AppTexts.locales,
        home: const CampaignScreen()));
    await tester.pumpAndSettle();
  }

  final portrait = find.byKey(const ValueKey('portrait-caesar'));
  final button = find.byKey(const ValueKey('open-caesar'));
  final description = find.textContaining('pirates');

  testWidgets('upright: between the state and the text, which stands at the foot', (tester) async {
    await card(tester, const Size(390, 844), 1);
    expect(tester.getSize(portrait).height, greaterThanOrEqualTo(ChapterPortrait.minHeight));
    final bar = tester.getRect(find.byType(LinearProgressIndicator));
    expect(tester.getRect(portrait).bottom, lessThan(bar.top));
    expect(tester.getRect(button).top - bar.bottom, lessThan(24));
    expect(description, findsWidgets);
  });

  testWidgets('sideways: above the button, beside the text', (tester) async {
    await card(tester, const Size(844, 390), 1);
    expect(tester.getRect(portrait).bottom, lessThanOrEqualTo(tester.getRect(button).top));
    expect(tester.getRect(portrait).left, greaterThan(tester.getRect(find.byType(LinearProgressIndicator)).right));
  });

  testWidgets('sideways the figure is never wider than the button, so the text keeps its width', (tester) async {
    for (final (size, scale) in [(const Size(740, 360), 1.3), (const Size(932, 430), 1.0), (const Size(844, 390), 1.0)]) {
      await card(tester, size, scale);
      if (portrait.evaluate().isNotEmpty) {
        expect(tester.getSize(portrait).width, lessThanOrEqualTo(tester.getSize(button).width + 16), reason: '$size $scale');
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a large phone held sideways shows it at normal text size', (tester) async {
    await card(tester, const Size(932, 430), 1);
    expect(portrait, findsOneWidget);
  });

  testWidgets('a swipe over the figure turns the page', (tester) async {
    await card(tester, const Size(390, 844), 1);
    await tester.fling(portrait, const Offset(300, 0), 1000);
    await tester.pumpAndSettle();
    expect(button, findsNothing);
  });

  testWidgets('a small screen with large text: no picture, nothing cut', (tester) async {
    await card(tester, const Size(360, 640), 2);
    expect(portrait, findsNothing);
    expect(tester.takeException(), isNull);
    expect(button, findsOneWidget);
  });
}
