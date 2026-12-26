// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_end_view.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_over_3d.dart';
import 'package:flutter_test/flutter_test.dart';

import 'waterloo_world.dart';

void main() {
  testWidgets('a battle that cannot be won ends with the army saved, and nothing celebrates', (tester) async {
    await tester.runAsync(AppTexts.load);
    final data = GameEndData.of(waterlooSaved());
    expect(data.word, 'Army saved');
    expect(data.why, 'You brought the Emperor away in round 31.');
    expect(data.festive, isFalse);
    expect(data.stars, 3);
  });

  testWidgets('nothing celebrates either when the saved army closes the chapter', (tester) async {
    await tester.runAsync(AppTexts.load);
    final saved = GameEndData.of(waterlooSaved());
    // Waterloo is not in the campaign list yet: the closing words are put on it as the chapter's last mission gets them.
    final data = GameEndData(
        victory: saved.victory,
        festive: saved.festive,
        word: saved.word,
        wordSub: saved.wordSub,
        why: saved.why,
        stars: saved.stars,
        epilogue: 'The end of the chapter.',
        numbers: saved.numbers,
        history: saved.history,
        ids: saved.ids,
        colors: saved.colors,
        names: saved.names,
        me: saved.me);
    await tester.pumpWidget(MaterialApp(
        localizationsDelegates: AppTexts.delegates,
        supportedLocales: AppTexts.locales,
        home: Scaffold(
            body: GameEndScreen(
                data: data,
                instant: true,
                primaryLabel: 'OK',
                onFlight: (_) {},
                onPrimary: (_) {},
                onStats: (_) {},
                onMenu: (_) {}))));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('gameEndEpilogue')), findsOneWidget);
    expect(find.byType(EndSky), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
