// Pictures of the screens of the player's own map (the set-up, "My maps", shaping and the start places), on phones upright
// and sideways. Plain `flutter test` skips it (it needs --dart-define=SCREENSHOTS=true).
@Tags(['screenshots'])
library;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/editor/map_draft.dart';
import 'package:flutter_city_frontend/screens/editor/my_maps_screen.dart';
import 'package:flutter_city_frontend/screens/editor/shape_screen.dart';
import 'package:flutter_city_frontend/screens/editor/starts_screen.dart';
import 'package:flutter_city_frontend/screens/start/game_setup_screen.dart';
import 'package:flutter_city_frontend/services/map_library.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');

const _portrait = Size(390, 844), _landscape = Size(844, 390), _low = Size(800, 330), _small = Size(360, 640);

const _recipe = MapRecipe(shape: MapShape.lakes, seed: 11, water: 55);

void main() {
  setUpAll(loadFonts);

  Future<void> show(WidgetTester tester, Widget home, Size size, String name,
      {double textScale = 1, double keyboard = 0, Locale? locale, Future<void> Function()? before}) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      useSize(tester, size);
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      addTearDown(tester.view.resetViewInsets);
      final insets = size == _portrait
          ? const EdgeInsets.only(top: 47, bottom: 34)
          : size == _small
              ? const EdgeInsets.only(top: 24)
              : const EdgeInsets.only(left: 47, right: 47, bottom: 21);
      await tester.pumpWidget(shootable(ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          localizationsDelegates: AppTexts.delegates,
          supportedLocales: AppTexts.locales,
          locale: locale,
          debugShowCheckedModeBanner: false,
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(padding: insets, viewPadding: insets, textScaler: TextScaler.linear(textScale)),
              child: Stack(children: [child!, Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _Device(insets))))])),
          home: home,
        ),
      )));
      await settle(tester, frames: 4, realMs: 20);
      if (before != null) await before();
      await shoot(tester, name, ratio: 1.5);
      await tester.pumpWidget(const SizedBox());
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  }

  testWidgets('the screens of the own map', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final map = MapShapes.generate(_recipe, places: 3, name: 'My map');
    await tester.runAsync(() async {
      await MapLibrary.save(map, recipe: _recipe, now: DateTime(2026, 1, 3));
      await MapLibrary.save(MapShapes.generate(const MapRecipe(shape: MapShape.twoValleys, seed: 4, size: 64), name: 'Two valleys'),
          recipe: _recipe, now: DateTime(2026, 1, 2));
      // A draft: two starts side by side.
      await MapLibrary.save(DrawnMap(name: 'Pass fort', rows: map.rows, starts: const [(0, 0), (2, 0)]), now: DateTime(2026, 1, 1));
    });
    final saved = (await tester.runAsync(MapLibrary.list))!.first;
    final draft = MapDraft(map: DrawnMap(name: 'My map', rows: map.rows, starts: [map.starts.first, (map.starts.first.$1 + 4, map.starts.first.$2)]), recipe: _recipe);

    for (final (size, o) in [(_portrait, 'p'), (_landscape, 'l')]) {
      await show(tester, const GameSetupScreen(initial: GameSetup(levels: ['easy', 'easy', 'easy'])), size, 'setup-random-$o');
      await show(tester, GameSetupScreen(initial: const GameSetup(), initialMine: const GameSetup(), openOnMine: true, initialMap: saved, initialEndless: true), size, 'setup-mine-$o');
      await show(tester, const MyMapsScreen(), size, 'mymaps-$o');
      await show(tester, const MyMapsScreen(), size, 'more-$o', before: () async {
        await tester.tap(find.text('More').first);
        await settle(tester, frames: 4, realMs: 10);
      });
      await show(tester, const MyMapsScreen(), size, 'delete-$o', before: () async {
        await tester.tap(find.text('More').first);
        await settle(tester, frames: 4, realMs: 10);
        await tester.tap(find.text('Delete').last);
        await settle(tester, frames: 4, realMs: 10);
      });
    }
    // Two places 10 apart: the wider city spacings are not offered.
    final close = SavedMap(
        key: 'map.close',
        map: DrawnMap(name: 'Close', rows: [for (var y = 0; y < 48; y++) '.' * 48], starts: const [(-5, 0), (5, 0)]),
        changed: DateTime(2026));
    await show(tester, GameSetupScreen(initial: const GameSetup(), initialMine: const GameSetup(), openOnMine: true, initialMap: close), _portrait, 'spacing-p', before: () async {
      await Scrollable.ensureVisible(tester.element(find.byKey(const ValueKey('spacing-hidden'))), alignment: .7);
      await settle(tester, frames: 4, realMs: 10);
    });
    for (final (size, o, scale) in [(_portrait, 'p', 1.0), (_landscape, 'l', 1.0), (_low, 's', 1.0), (_small, 't', 1.3)]) {
      await show(tester, ShapeScreen(draft: MapDraft.shaped(_recipe, name: 'My map')), size, 'shape-$o', textScale: scale);
      await show(tester, StartsScreen(draft: MapDraft.shaped(_recipe, name: 'My map')), size, 'starts-$o', textScale: scale);
      await show(tester, StartsScreen(draft: draft), size, 'error-$o', textScale: scale);
    }

    // Very large text, and many places with their warnings folded.
    for (final scale in [1.6, 2.0]) {
      final n = (scale * 10).round();
      await show(tester, ShapeScreen(draft: MapDraft.shaped(_recipe, name: 'My map')), _portrait, 'big$n-shape-p', textScale: scale);
      await show(tester, StartsScreen(draft: MapDraft.shaped(_recipe, name: 'My map')), _portrait, 'big$n-starts-p', textScale: scale);
      await show(tester, ShapeScreen(draft: MapDraft.shaped(_recipe, name: 'My map')), _landscape, 'big$n-shape-l', textScale: scale);
      await show(tester, ShapeScreen(draft: MapDraft.shaped(_recipe, name: 'My map')), _low, 'big$n-shape-s', textScale: scale);
    }
    for (final scale in [1.6, 2.0]) {
      final n = (scale * 10).round();
      await show(tester, StartsScreen(draft: draft), _low, 'big$n-error-s', textScale: scale);
      await show(tester, StartsScreen(draft: draft), _landscape, 'big$n-error-l', textScale: scale);
    }
    // Bare grass with three starts near each other: nothing blocks, several things are warned about.
    final bare = MapDraft(map: DrawnMap(name: 'Bare', rows: [for (var y = 0; y < 48; y++) '.' * 48], starts: const [(-12, 0), (0, 0), (12, 0)]));
    debugPrint('issues: ${bare.issues.map((i) => '${i.kind.name}${i.start}').toList()}');
    await show(tester, StartsScreen(draft: bare), _small, 'warnings-open-t', before: () async {
      await tester.tap(find.byKey(const ValueKey('show-warnings')));
      await settle(tester, frames: 4, realMs: 10);
    });
    await show(tester, StartsScreen(draft: bare), _portrait, 'warnings-p');

    // Sending a map and taking one in.
    Future<void> tap(Finder what) async {
      await tester.ensureVisible(what);
      await settle(tester, frames: 3, realMs: 10);
      await tester.tap(what);
      await settle(tester, frames: 5, realMs: 20);
    }

    Future<void> export() async {
      await tap(find.text('More').first);
      await tap(find.text('Export'));
    }

    Future<void> importWrong() async {
      await tap(find.byKey(const ValueKey('import-map')));
      await tester.enterText(find.byKey(const ValueKey('import-text')), 'STMAP1:eyJ2IjoxLCJuYW1l');
      await settle(tester, frames: 3, realMs: 10);
      await tap(find.byKey(const ValueKey('do-import')));
    }

    for (final (size, o) in [(_portrait, 'p'), (_landscape, 'l')]) {
      await show(tester, const MyMapsScreen(), size, 'share-mymaps-$o');
      await show(tester, const MyMapsScreen(), size, 'share-more-draft-$o', before: () => tap(find.text('More').last));
      await show(tester, const MyMapsScreen(), size, 'export-$o', before: export);
      await show(tester, const MyMapsScreen(), size, 'import-$o', before: () => tap(find.byKey(const ValueKey('import-map'))));
      await show(tester, const MyMapsScreen(), size, 'import-error-$o', before: importWrong);
    }
    await show(tester, const MyMapsScreen(), _low, 'import-error-s', keyboard: 180, before: importWrong);
    await show(tester, const MyMapsScreen(), _small, 'import-error-t', textScale: 1.3, before: importWrong);
    await show(tester, const MyMapsScreen(), _small, 'share-mymaps-t', textScale: 1.3);

    // Looking nearer at a large map, in German: at no zoom and zoomed onto a chosen start.
    for (final (size, o) in [(_portrait, 'p'), (_landscape, 'l'), (_small, 't')]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        for (final near in [false, true]) {
          final big = MapDraft.shaped(const MapRecipe(shape: MapShape.island, seed: 9, size: 96), name: 'Insel')..select(1);
          await show(tester, StartsScreen(key: UniqueKey(), draft: big), size, 'zoom-$o-${(scale * 10).round()}-${near ? 'near' : 'whole'}',
              textScale: scale, locale: const Locale('de'), before: () async {
            if (!near) return;
            for (var i = 0; i < 4; i++) {
              final button = find.byKey(const ValueKey('zoom-in'));
              await tester.ensureVisible(button);
              await settle(tester, frames: 2, realMs: 10);
              await tester.tap(button);
              await settle(tester, frames: 3, realMs: 10);
            }
          });
        }
      }
    }
  }, skip: !enabled);
}

/// Status bar, notch and home bar, so that the safe areas show in the pictures.
class _Device extends CustomPainter {
  _Device(this.insets);
  final EdgeInsets insets;

  @override
  void paint(Canvas c, Size s) {
    final dark = Paint()..color = Colors.black;
    final line = Paint()..color = const Color(0xCCFFFFFF);
    if (insets.top > 30) c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(s.width / 2, 17), width: 120, height: 30), const Radius.circular(15)), dark);
    if (insets.left > 0) c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(17, s.height / 2), width: 30, height: 120), const Radius.circular(15)), dark);
    if (insets.bottom > 0) c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(s.width / 2, s.height - 8), width: 134, height: 5), const Radius.circular(3)), line);
  }

  @override
  bool shouldRepaint(_Device old) => false;
}
