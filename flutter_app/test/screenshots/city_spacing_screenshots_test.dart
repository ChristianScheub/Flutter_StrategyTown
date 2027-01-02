@Tags(['screenshots'])
library;

// The city spacing of a map of the player's own, set with the start places.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/editor/map_draft.dart';
import 'package:flutter_city_frontend/screens/editor/starts_screen.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'shot_tools.dart';

const _recipe = MapRecipe(shape: MapShape.lakes, seed: 11, water: 55);

void main() {
  setUpAll(loadFonts);

  Future<void> show(WidgetTester tester, String name, MapDraft draft, Size size, double scale, {double scroll = 0}) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      useSize(tester, size);
      final insets = size.width > size.height ? const EdgeInsets.fromLTRB(30, 0, 30, 20) : const EdgeInsets.only(top: 30, bottom: 20);
      await tester.pumpWidget(shootable(MaterialApp(
        theme: AppTheme.lightTheme,
        localizationsDelegates: AppTexts.delegates,
        supportedLocales: AppTexts.locales,
        locale: const Locale('de'),
        debugShowCheckedModeBanner: false,
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(padding: insets, viewPadding: insets, textScaler: TextScaler.linear(scale)), child: child!),
        home: StartsScreen(draft: draft),
      )));
      await settle(tester, frames: 4, realMs: 20);
      if (scroll > 0) {
        await tester.drag(find.byType(Scrollable).last, Offset(0, -scroll));
        await settle(tester, frames: 3, realMs: 10);
      }
      await shoot(tester, name, ratio: 2);
      await tester.pumpWidget(const SizedBox());
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  }

  testWidgets('city spacing on the start places', (tester) async {
    final map = MapShapes.generate(_recipe, places: 3, name: 'Seenland');
    MapDraft plain() => MapDraft(map: map, recipe: _recipe);
    final (x, y) = map.starts.first;
    MapDraft close() => MapDraft(map: DrawnMap(name: 'Seenland', rows: map.rows, starts: [(x, y), (x + 11, y)], cityGap: 9), recipe: _recipe);
    for (final (size, scale) in const [(Size(390, 844), 1.0), (Size(844, 390), 1.0), (Size(360, 640), 1.0), (Size(360, 640), 2.0), (Size(800, 330), 2.0)]) {
      final at = '${size.width.toInt()}x${size.height.toInt()}-$scale';
      await show(tester, 'plain-$at', plain(), size, scale);
      await show(tester, 'plain-$at-scrolled', plain(), size, scale, scroll: 200);
      await show(tester, 'capped-$at-scrolled', close(), size, scale, scroll: 500);
    }
  });
}
