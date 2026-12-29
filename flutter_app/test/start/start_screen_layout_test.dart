import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/start/start_screen.dart';
import 'package:flutter_city_frontend/services/developer_mode.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auto_harvest/test_world.dart';

/// The start menu on phones, held either way: every entry can be reached.
void main() {
  // A screen and what its notch and home bar take away.
  const landscape = [
    (Size(640, 360), EdgeInsets.fromLTRB(32, 0, 0, 0)),
    (Size(800, 330), EdgeInsets.fromLTRB(32, 0, 32, 0)),
    (Size(640, 360), EdgeInsets.fromLTRB(44, 0, 44, 21)),
    (Size(844, 390), EdgeInsets.fromLTRB(47, 0, 47, 21)),
    (Size(932, 430), EdgeInsets.fromLTRB(59, 0, 59, 21)),
  ];
  const portrait = [
    (Size(360, 640), EdgeInsets.fromLTRB(0, 24, 0, 0)),
    (Size(390, 844), EdgeInsets.fromLTRB(0, 47, 0, 34)),
  ];

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SaveGameService.exploredToSave = null;
    SaveGameService.levelSummary = () => 'Very hard';
  });

  Future<void> show(WidgetTester tester, Size size, EdgeInsets safe, {required bool saved, required double textScale}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    final padding = FakeViewPadding(left: safe.left, top: safe.top, right: safe.right, bottom: safe.bottom);
    tester.view.padding = padding;
    tester.view.viewPadding = padding;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    if (saved) {
      final game = world(testMap(tiles: [forest(5, 5, 100)]), [unitAt(UnitType.lumberjack, 5, 5, id: 'lj')]);
      await tester.runAsync(() => SaveGameService.autoSave(game));
    }
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: StartScreen())));
    await tester.pumpAndSettle();
  }

  /// Wholly on the screen, inside the safe area.
  void expectVisible(WidgetTester tester, String key, Size size, EdgeInsets safe) {
    final r = tester.getRect(find.byKey(ValueKey(key)));
    final area = safe.deflateRect(Offset.zero & size).inflate(.01);
    expect(area.contains(r.topLeft) && area.contains(r.bottomRight), isTrue, reason: '$key at $r is outside $area');
  }

  for (final (size, safe) in [...landscape, ...portrait]) {
    for (final saved in [false, true]) {
      for (final textScale in [1.0, 1.3, 1.6]) {
        testWidgets('${size.width.toInt()}x${size.height.toInt()} $safe, ${saved ? 'with' : 'without'} a save, text $textScale: every entry can be reached', (tester) async {
          await show(tester, size, safe, saved: saved, textScale: textScale);
          expect(tester.takeException(), isNull);
          // The way on needs no scrolling.
          expectVisible(tester, saved ? 'continue' : 'campaign', size, safe);

          // "About & legal" is there at once, large enough, and over nothing.
          expectVisible(tester, 'about', size, safe);
          final about = tester.getRect(find.byKey(const ValueKey('about')));
          expect(about.shortestSide, greaterThanOrEqualTo(48));
          for (final other in [
            find.text('RIVALBURG'),
            find.text('Found cities. Shape a world.'),
            for (final key in ['continue', 'new-here', 'campaign', 'new-game', 'scenario-game', 'load-game', 'how-to-play'])
              find.byKey(ValueKey(key)),
          ]) {
            if (other.evaluate().isNotEmpty) expect(about.overlaps(tester.getRect(other)), isFalse, reason: '$other');
          }

          // The menu keeps off the tagline.
          if (size.height > size.width) {
            final tagline = tester.getRect(find.text('Found cities. Shape a world.'));
            final first = tester.getRect(find.byKey(ValueKey(saved ? 'continue' : 'new-here')));
            expect(first.top - tagline.bottom, greaterThanOrEqualTo(8));
          }

          // Where something lies below, the screen says so.
          final hint = find.byKey(const ValueKey('scrollHint'));
          final below = tester.getRect(find.byKey(const ValueKey('how-to-play'))).bottom > size.height - safe.bottom;
          if (below) expect(hint, findsOneWidget);

          final entries = [
            saved ? 'continue' : 'campaign',
            'new-game',
            if (saved) 'campaign',
            'scenario-game',
            if (saved) 'load-game',
            'how-to-play',
          ];
          for (final key in entries) {
            await tester.ensureVisible(find.byKey(ValueKey(key)));
            await tester.pumpAndSettle();
            expectVisible(tester, key, size, safe);
            expect(find.byKey(ValueKey(key)).hitTestable(), findsOneWidget, reason: key);
          }
        });
      }
    }
  }

  for (final (size, safe) in [...landscape, ...portrait, (const Size(1280, 800), EdgeInsets.zero)]) {
    for (final textScale in [1.0, 2.0]) {
      testWidgets('${size.width.toInt()}x${size.height.toInt()}, text $textScale: "Dev Mode" shows and moves nothing', (tester) async {
        addTearDown(() => DeveloperMode.instance = DeveloperMode());
        await show(tester, size, safe, saved: true, textScale: textScale);
        expect(find.byKey(const ValueKey('dev-mode')), findsNothing);
        const keys = ['music', 'about', 'continue', 'new-game', 'how-to-play'];
        final title = find.text('RIVALBURG');
        List<Rect> places() => [for (final key in keys) tester.getRect(find.byKey(ValueKey(key))), tester.getRect(title)];
        final before = places();

        DeveloperMode.instance.value = true;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(places(), before);
        expect(find.text('Dev Mode'), findsOneWidget);
        expectVisible(tester, 'dev-mode', size, safe);
        final label = tester.getRect(find.byKey(const ValueKey('dev-mode')));
        for (final (i, other) in before.indexed) {
          expect(label.overlaps(other), isFalse, reason: i < keys.length ? keys[i] : 'the title');
        }
      });
    }
  }

  // The name is one word: where it does not fit it gets smaller, it is never broken or cut.
  for (final size in const [Size(320, 640), Size(360, 640), Size(800, 330)]) {
    for (final textScale in [1.3, 2.0]) {
      testWidgets('${size.width.toInt()}x${size.height.toInt()}, text $textScale: the name is whole and on one line', (tester) async {
        await show(tester, size, EdgeInsets.zero, saved: false, textScale: textScale);
        expect(tester.takeException(), isNull);
        final name = tester.renderObject<RenderParagraph>(find.text('RIVALBURG'));
        expect(name.size.width, greaterThanOrEqualTo(name.getMaxIntrinsicWidth(double.infinity)));
        expect(name.size.height, lessThan(name.getMinIntrinsicHeight(double.infinity) * 1.5));
        final shown = tester.getRect(find.text('RIVALBURG'));
        expect(shown.left, greaterThanOrEqualTo(0));
        expect(shown.right, lessThanOrEqualTo(size.width));
      });
    }
  }

  testWidgets('a large window stays one column', (tester) async {
    await show(tester, const Size(1280, 800), EdgeInsets.zero, saved: true, textScale: 1);
    final title = tester.getRect(find.text('RIVALBURG'));
    final menu = tester.getRect(find.byKey(const ValueKey('continue')));
    expect(menu.left, title.left);
    expect(menu.top, greaterThan(title.bottom));
  });

  testWidgets('a phone on its side: the title left of the menu', (tester) async {
    await show(tester, const Size(844, 390), EdgeInsets.zero, saved: false, textScale: 1);
    final title = tester.getRect(find.text('RIVALBURG'));
    final menu = tester.getRect(find.byKey(const ValueKey('campaign')));
    expect(title.right, lessThan(menu.left));
    expect(find.byKey(const ValueKey('scrollHint')), findsNothing);
  });
}
