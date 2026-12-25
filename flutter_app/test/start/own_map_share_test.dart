// Sending a map as a text and taking one in, on the screen "My maps".
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_city_frontend/screens/editor/my_maps_screen.dart';
import 'package:flutter_city_frontend/services/map_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _map = MapShapes.generate(const MapRecipe(shape: MapShape.lakes, seed: 3), name: 'Lake land');

Future<void> _show(WidgetTester tester, {Size size = const Size(390, 844), double keyboard = 0}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const MaterialApp(home: MyMapsScreen()));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder what) async {
  await tester.ensureVisible(what);
  await tester.pumpAndSettle();
  await tester.tap(what);
  await tester.pumpAndSettle();
}

Finder _key(String key) => find.byKey(ValueKey(key));

/// Makes the clipboard of the test hold [text]; null lets reading fail, as a browser may.
void _clipboard(WidgetTester tester, {String? text, List<String>? written}) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.getData') {
      if (text == null) throw PlatformException(code: 'denied');
      return {'text': text};
    }
    if (call.method == 'Clipboard.setData') written?.add((call.arguments as Map)['text'] as String);
    return null;
  });
  addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a map is copied as a text and that text becomes a second map at the top', (tester) async {
    final written = <String>[];
    await tester.runAsync(() => MapLibrary.save(_map, now: DateTime(2026)));
    final key = (await tester.runAsync(MapLibrary.list))!.single.key;
    _clipboard(tester, text: MapLibrary.exportText(_map), written: written);
    await _show(tester);

    await _tap(tester, _key('more-$key'));
    await _tap(tester, find.text('Export'));
    expect(find.text('Export “Lake land”'), findsOneWidget);
    expect(find.text('Copied.'), findsNothing);
    await _tap(tester, _key('copy-text'));
    expect(written.single, startsWith('STMAP1:'));
    expect(find.text('Copied.'), findsOneWidget);
    await _tap(tester, _key('close'));

    await _tap(tester, _key('import-map'));
    expect(tester.widget<TextField>(_key('import-text')).autofocus, isFalse);
    expect(tester.widget<FilledButton>(_key('do-import')).onPressed, isNull, reason: 'nothing to import yet');
    await _tap(tester, _key('paste'));
    await _tap(tester, _key('do-import'));
    expect(find.text('Map imported.'), findsOneWidget);
    final maps = (await tester.runAsync(MapLibrary.list))!;
    expect(maps.map((m) => m.map.name), ['Lake land 2', 'Lake land']);
  });

  testWidgets('a text that is no map says why until it is changed, and a refused paste is typed by hand', (tester) async {
    _clipboard(tester);
    await _show(tester);
    await _tap(tester, _key('import-map'));
    await _tap(tester, _key('paste'));
    expect(tester.takeException(), isNull);
    for (final (text, why) in [
      ('hello', 'This is not a map text.'),
      ('STMAP1:abc', 'The text is incomplete. Copy all of it.'),
      ('STMAP9:abc', 'This map is from a newer version of the game.'),
      ('x' * 70000, 'This text is too long for a map.'),
    ]) {
      await tester.enterText(_key('import-text'), text);
      await tester.pump();
      expect(_key('import-error'), findsNothing, reason: 'the last reason is gone with the last text');
      await _tap(tester, _key('do-import'));
      expect(find.text(why), findsOneWidget);
    }
    await _tap(tester, _key('cancel'));
    expect(await tester.runAsync(MapLibrary.list), isEmpty);
  });

  testWidgets('a draft cannot be exported and the menu says why', (tester) async {
    await tester.runAsync(() => MapLibrary.save(DrawnMap(name: 'Draft', rows: _map.rows)));
    final key = (await tester.runAsync(MapLibrary.list))!.single.key;
    await _show(tester);
    await _tap(tester, _key('more-$key'));
    expect(find.text('Fix the problems to export'), findsOneWidget);
    await tester.tap(find.text('Export'));
    await tester.pumpAndSettle();
    expect(_key('copy-text'), findsNothing);
  });

  testWidgets('import is reached on a low screen with the keyboard up, and with large text', (tester) async {
    _clipboard(tester, text: 'hello');
    for (final (size, keyboard, scale) in [(const Size(800, 330), 180.0, 1.0), (const Size(360, 640), 280.0, 1.3), (const Size(390, 844), 300.0, 2.0)]) {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(const SizedBox());
      await _show(tester, size: size, keyboard: keyboard);
      await _tap(tester, _key('import-map'));
      await _tap(tester, _key('paste'));
      await _tap(tester, _key('do-import'));
      for (final key in ['import-text', 'import-error', 'paste', 'do-import', 'cancel']) {
        await tester.ensureVisible(_key(key));
        await tester.pumpAndSettle();
        final box = tester.getRect(_key(key));
        expect(box.top >= 0 && box.bottom <= size.height - keyboard, isTrue, reason: '$key on $size at $scale: $box');
        if (key != 'import-error') expect(box.height, greaterThanOrEqualTo(48), reason: key);
      }
      expect(tester.takeException(), isNull, reason: '$size');
      await _tap(tester, _key('cancel'));
    }
  });
}
