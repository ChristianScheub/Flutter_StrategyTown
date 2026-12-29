// Looking nearer at the map while the starts are set.
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_city_frontend/screens/editor/map_draft.dart';
import 'package:flutter_city_frontend/screens/editor/map_paint.dart';
import 'package:flutter_city_frontend/screens/editor/starts_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

MapDraft _draft() => MapDraft.shaped(const MapRecipe(shape: MapShape.island, seed: 9, size: 96), name: 'Big');

Future<void> _show(WidgetTester tester, MapDraft draft, {Size size = const Size(390, 844), double scale = 1}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(MaterialApp(home: StartsScreen(key: UniqueKey(), draft: draft)));
  await tester.pumpAndSettle();
}

Finder _key(String key) => find.byKey(ValueKey(key));

/// The size of a tile and the map's corner on the screen.
({double cell, Offset origin}) _view(WidgetTester tester) {
  final paint = tester.widget<CustomPaint>(find.descendant(of: _key('map-picture'), matching: find.byType(CustomPaint)));
  final painter = paint.painter! as MapPainter;
  final box = tester.getRect(_key('map-picture'));
  final view = painter.view!;
  return (cell: view.cell, origin: box.topLeft + view.origin);
}

/// The middle of a tile of the frame's coordinates, on the screen.
Offset _tile(WidgetTester tester, DrawnMap map, (int, int) t) {
  final v = _view(tester);
  return v.origin + Offset((t.$1 - map.frame.originX + .5) * v.cell, (t.$2 - map.frame.originY + .5) * v.cell);
}

Future<void> _press(WidgetTester tester, String key, [int times = 1]) async {
  for (var i = 0; i < times; i++) {
    await tester.tap(_key(key));
    await tester.pump();
  }
}

bool _enabled(WidgetTester tester, String key) => tester.widget<IconButton>(_key(key)).onPressed != null;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('the buttons zoom to a large tile, onto the chosen start, and back; no button lies on the map', (tester) async {
    for (final size in const [Size(390, 844), Size(844, 390), Size(360, 640)]) {
      final draft = _draft();
      await _show(tester, draft, size: size);
      final fit = _view(tester).cell;
      expect((_enabled(tester, 'zoom-in'), _enabled(tester, 'zoom-out'), _enabled(tester, 'zoom-all')), (true, false, false), reason: '$size');
      final map = tester.getRect(_key('map-picture'));
      for (final key in ['zoom-in', 'zoom-out', 'zoom-all']) {
        final button = tester.getRect(_key(key));
        expect(button.overlaps(map), isFalse, reason: '$key on $size');
        expect(button.width >= 48 && button.height >= 48, isTrue, reason: '$key on $size: $button');
      }

      draft.select(1);
      await tester.pump();
      await _press(tester, 'zoom-in', 8);
      expect(_view(tester).cell, closeTo(32, .01), reason: '$size');
      expect(_enabled(tester, 'zoom-in'), isFalse);
      // The chosen start is in view (in the middle unless the map ends before that).
      expect(tester.getRect(_key('map-picture')).contains(_tile(tester, draft.map, draft.map.starts[1])), isTrue, reason: '$size');

      await _press(tester, 'zoom-all');
      expect(_view(tester).cell, fit);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('zoomed, a start moves by a single tile; dragging moves the map and sets nothing', (tester) async {
    final draft = _draft();
    await _show(tester, draft);
    draft.select(0);
    await tester.pump();
    await _press(tester, 'zoom-in', 8);
    final before = draft.map.starts.first;

    final origin = _view(tester).origin;
    await tester.drag(_key('map-picture'), const Offset(40, 30));
    await tester.pump();
    expect(_view(tester).origin, isNot(origin));
    expect(draft.map.starts.first, before);
    expect(draft.selected, 0);
    expect(draft.canUndo, isFalse, reason: 'nothing was changed');

    final next = (before.$1 + 1, before.$2);
    await tester.tapAt(_tile(tester, draft.map, next));
    await tester.pump();
    expect(draft.map.starts.first, next);

    // The zoom stays while places are added and taken back.
    final view = _view(tester);
    await _press(tester, 'more-places');
    await _press(tester, 'undo');
    expect(_view(tester).cell, view.cell);
  });

  testWidgets('two fingers zoom and never set; the wheel zooms', (tester) async {
    final draft = _draft();
    await _show(tester, draft);
    draft.select(0);
    await tester.pump();
    final starts = draft.map.starts, middle = tester.getCenter(_key('map-picture')), fit = _view(tester).cell;

    final one = await tester.startGesture(middle - const Offset(30, 0), pointer: 1);
    final two = await tester.startGesture(middle + const Offset(30, 0), pointer: 2);
    for (var i = 1; i <= 5; i++) {
      await one.moveTo(middle - Offset(30 + i * 15, 0));
      await two.moveTo(middle + Offset(30 + i * 15, 0));
      await tester.pump();
    }
    await one.up();
    await two.up();
    await tester.pump();
    expect(_view(tester).cell, greaterThan(fit * 1.5));
    expect(draft.map.starts, starts);
    expect(draft.selected, 0);

    // Two fingers put down and lifted without moving are no tap either.
    final a = await tester.startGesture(middle - const Offset(60, 0), pointer: 3);
    final b = await tester.startGesture(middle + const Offset(60, 0), pointer: 4);
    await a.up();
    await b.up();
    await tester.pump();
    expect(draft.map.starts, starts);

    // A finger lifted and put back while the other rests moves nothing.
    final rests = await tester.startGesture(middle - const Offset(60, 0), pointer: 5);
    var other = await tester.startGesture(middle + const Offset(60, 0), pointer: 6);
    await rests.moveBy(const Offset(-20, 0));
    await tester.pump();
    await other.up();
    await tester.pump();
    final still = _view(tester);
    other = await tester.startGesture(middle + const Offset(90, 40), pointer: 7);
    await tester.pump();
    await other.moveBy(Offset.zero);
    await tester.pump();
    expect(_view(tester).origin, still.origin);
    await rests.up();
    await other.up();
    await tester.pump();
    expect(draft.map.starts, starts);

    await _press(tester, 'zoom-all');
    final now = _view(tester).cell;
    final mouse = TestPointer(9, PointerDeviceKind.mouse)..hover(middle);
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, -100)));
    await tester.pump();
    expect(_view(tester).cell, greaterThan(now));
    // A touchpad's small steps add up to no more than their distance.
    await _press(tester, 'zoom-all');
    for (var i = 0; i < 5; i++) {
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, -2)));
    }
    await tester.pump();
    expect(_view(tester).cell, lessThan(now * 1.05));
  });

  testWidgets('with large text a finger scrolls the page at no zoom and moves the map when zoomed', (tester) async {
    final draft = _draft();
    // On a small phone the page is longer than the screen.
    await _show(tester, draft, size: const Size(360, 640), scale: 2);
    final top = tester.getTopLeft(_key('map-picture')).dy;
    await tester.drag(_key('map-picture'), const Offset(0, -80));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(_key('map-picture')).dy, lessThan(top), reason: 'the page scrolled');

    await tester.drag(_key('map-picture'), const Offset(0, 80));
    await tester.pumpAndSettle();
    await _press(tester, 'zoom-in', 3);
    final at = tester.getTopLeft(_key('map-picture')).dy, origin = _view(tester).origin;
    await tester.drag(_key('map-picture'), const Offset(0, -60));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(_key('map-picture')).dy, at);
    expect(_view(tester).origin, isNot(origin));
  });

  testWidgets('a start chosen by a screen reader is brought into view', (tester) async {
    final handle = tester.ensureSemantics();
    final draft = _draft();
    await _show(tester, draft);
    await _press(tester, 'zoom-in', 8);
    for (var i = 0; i < draft.map.starts.length; i++) {
      final node = tester.getSemantics(_key('start-$i'));
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue, reason: 'start $i is found off the part shown');
      tester.binding.pipelineOwner.semanticsOwner!.performAction(node.id, SemanticsAction.tap);
      await tester.pump();
      expect(tester.getRect(_key('map-picture')).contains(_tile(tester, draft.map, draft.map.starts[i])), isTrue, reason: 'start $i');
    }
    handle.dispose();
  });
}
