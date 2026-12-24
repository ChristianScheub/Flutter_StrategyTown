import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auto_harvest/test_world.dart';

/// The bottom bar on a phone with large text: a label stays on one line, the words of the round button stay inside it.
void main() {
  // The real font: the squares of the test font are far wider than any letter on a device.
  setUpAll(() async {
    final fonts = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    final roboto = FontLoader('Roboto');
    for (final file in ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Black.ttf']) {
      roboto.addFont(Future.value(ByteData.sublistView(File('$fonts/$file').readAsBytesSync())));
    }
    await roboto.load();
  });

  Future<void> wait(WidgetTester tester, [int times = 6]) async {
    for (var i = 0; i < times; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Future<ProviderContainer> open(WidgetTester tester, double scale) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(
        world(testMap(), [unitAt(UnitType.farmer, 3, 3, id: 'f')]).copyWith(turn: 188));
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const MaterialApp(home: GameScreen())));
    await wait(tester);
    addTearDown(() async => tester.pumpWidget(const SizedBox()));
    return c;
  }

  /// Where the letters of [text] are on the screen, one box per line.
  List<Rect> lines(WidgetTester tester, String text) {
    final finder = find.descendant(of: find.byKey(const ValueKey('hudBar')), matching: find.text(text));
    expect(finder, findsOneWidget, reason: text);
    final paragraph = tester.renderObject<RenderParagraph>(find.descendant(of: finder, matching: find.byType(RichText)));
    // A label is held to one line, so one that is too wide would be cut off without any error.
    expect(paragraph.getMaxIntrinsicWidth(double.infinity), lessThanOrEqualTo(paragraph.size.width + 0.01),
        reason: '"$text" is cut off');
    return [
      for (final box in paragraph.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: text.length)))
        Rect.fromPoints(paragraph.localToGlobal(Offset(box.left, box.top)),
            paragraph.localToGlobal(Offset(box.right, box.bottom))),
    ];
  }

  void expectInTheCircle(WidgetTester tester, String text) {
    final button = tester.getRect(
        find.descendant(of: find.byKey(const ValueKey('hudBar')), matching: find.byType(Ink)).first);
    final found = lines(tester, text);
    expect(found, hasLength(1), reason: '"$text" is on one line');
    final r = found.single;
    for (final corner in [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]) {
      expect((corner - button.center).distance, lessThanOrEqualTo(button.width / 2),
          reason: '"$text" $r leaves the button $button');
    }
  }

  for (final scale in [1.0, 1.3, 1.5]) {
    testWidgets('text size $scale: the labels and the round button fit', (tester) async {
      final c = await open(tester, scale);
      for (final label in ['Empire', 'Research', 'Diplomacy', 'More']) {
        final found = lines(tester, label);
        expect(found, hasLength(1), reason: '"$label" is on one line');
      }
      // Next to each other, not into each other.
      expect(lines(tester, 'Empire').single.right, lessThan(lines(tester, 'Research').single.left));
      expect(lines(tester, 'Diplomacy').single.right, lessThan(lines(tester, 'More').single.left));
      expectInTheCircle(tester, 'END TURN');
      expectInTheCircle(tester, 'Round 188');

      // While a round is played the button says so.
      c.read(turnRunningProvider.notifier).state = true;
      await wait(tester, 2);
      expectInTheCircle(tester, 'PLAYING…');
    });
  }

  testWidgets('at the usual text size the labels are drawn as large as they are written', (tester) async {
    await open(tester, 1.0);
    for (final label in ['Empire', 'Research', 'Diplomacy', 'More']) {
      final finder = find.descendant(of: find.byKey(const ValueKey('hudBar')), matching: find.text(label));
      expect(tester.getRect(finder).width, moreOrLessEquals(tester.getSize(finder).width, epsilon: 0.01), reason: label);
    }
  });
}
