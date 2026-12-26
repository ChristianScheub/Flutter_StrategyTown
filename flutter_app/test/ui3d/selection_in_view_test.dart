// The selected unit or city stands free of every panel: the map moves, once, only as far as needed. Campaign mission 1 (the
// farmer picked by its chip), upright and sideways, also on small and flat screens.
import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/hud/tile_strip_3d.dart';
import 'package:flutter_city_frontend/ui3d/widgets/free_view.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(Campaign.install);

  group('the way into free view', () {
    const view = Rect.fromLTWH(0, 0, 400, 800);
    const figure = Rect.fromLTWH(180, 600, 40, 48);
    test('a free figure stays', () {
      expect(moveIntoFreeView(figure, const [Rect.fromLTWH(0, 700, 400, 100)], view, head: 60, sheet: 700), Offset.zero);
    });
    test('a covered one goes up, just out', () {
      final move = moveIntoFreeView(figure, const [Rect.fromLTWH(0, 620, 400, 180)], view, head: 60, sheet: 620);
      expect(move.dx, 0);
      expect(figure.shift(move).bottom, 616);
    });
    test('without room it goes just above the sheet', () {
      final move = moveIntoFreeView(
          figure, const [Rect.fromLTWH(0, 0, 400, 80), Rect.fromLTWH(0, 100, 400, 700)], view, head: 80, sheet: 100);
      expect(figure.shift(move).bottom, lessThanOrEqualTo(100));
    });
  });

  late VoidCallback restore;

  Future<void> frames(WidgetTester tester, [int n = 15]) async {
    for (var i = 0; i < n; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  for (final (label, size, pad) in const [
    ('upright 390x844', Size(390, 844), FakeViewPadding(top: 47, bottom: 34)),
    ('small 360x640', Size(360, 640), FakeViewPadding(top: 24)),
    ('sideways 844x390', Size(844, 390), FakeViewPadding(left: 47, right: 47, bottom: 21)),
    ('flat 800x330', Size(800, 330), FakeViewPadding()),
  ]) {
    Future<ProviderContainer> open(WidgetTester tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      // (the test font is wider than the app's: a hint bubble overflows with it, as it does without this change)
      final report = FlutterError.onError;
      restore = () => FlutterError.onError = report;
      FlutterError.onError = (d) {
        if (!d.exceptionAsString().contains('RenderFlex overflowed')) report?.call(d);
      };
      SharedPreferences.setMockInitialValues({'setting_coach_slot': true, 'setting_coach_rank': true});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c
          .read(gameStateProvider.notifier)
          .loadGameState(ScenarioStart.build(Campaign.byId('foundations_01')!.resolve(const GameSetup()), worldSeed: 1).state);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.padding = pad;
      tester.view.viewPadding = pad;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(UncontrolledProviderScope(
          container: c, child: MaterialApp(theme: AppTheme.lightTheme, home: const GameScreen())));
      await frames(tester, 20);
      for (var i = 0; i < 3 && find.text('Understood').evaluate().isNotEmpty; i++) {
        await tester.tap(find.text('Understood').first);
        await frames(tester, 5);
      }
      c.read(gameControllerProvider).selectUnit(c.read(gameStateProvider).units.first.id);
      c.read(gameControllerProvider).foundCity();
      await frames(tester, 20);
      // The city was the first part of the mission: the window that says so is closed before the map is tried.
      await tester.tap(find.byKey(const ValueKey('partContinue')));
      await frames(tester);
      c.read(gameControllerProvider).clearSelection();
      await frames(tester);
      return c;
    }

    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      restore();
      debugDefaultTargetPlatformOverride = null;
    }

    /// The tile of [p] is on the screen, and nothing that is painted over the map lies over it.
    void expectFree(WidgetTester tester, ProviderContainer c, Position p, {bool figure = true}) {
      final map = c.read(gameMapControllerProvider)!;
      final at = map.screenOf!(p)!;
      expect((Offset.zero & size).contains(at), isTrue, reason: 'on the screen: $at');
      // (measured anew: the panels stand in their places by now)
      for (final r in tester.widget<GameMap3D>(find.byType(GameMap3D)).blocked!.measure()) {
        expect(r.contains(at), isFalse, reason: 'free at $at, but under $r');
        // (on a flat screen there is room for the tile only)
        if (figure && size.height > 360) {
          expect(Rect.fromLTRB(at.dx - 16, at.dy - 32, at.dx + 16, at.dy + 6).overlaps(r), isFalse,
              reason: 'the figure at $at is under $r');
        }
      }
      expect(tester.takeException(), isNull);
    }

    testWidgets('mission 1: the city and the farmer picked by its chip stand free ($label)', (tester) async {
      final c = await open(tester);
      final city = c.read(gameStateProvider).buildings.first;
      await tester.tapAt(c.read(gameMapControllerProvider)!.screenOf!(city.position)!);
      await frames(tester);
      expect(c.read(selectionProvider).buildingId, city.id);
      expectFree(tester, c, city.position);
      // (it gets out from under the panels, not away to the side of the screen)
      expect(c.read(gameMapControllerProvider)!.screenOf!(city.position)!.dx,
          inInclusiveRange(size.width * 0.25, size.width * 0.75));
      c.read(gameControllerProvider).trainUnitGeneric(UnitType.farmer);
      await frames(tester);
      final farmer = c.read(gameStateProvider).units.firstWhere((u) => u.type == UnitType.farmer);
      // The chip above the sheet (a flat screen has none; there the unit is picked as the chip would).
      final chip = find.descendant(of: find.byType(TileStrip3D), matching: find.text('Farmer'));
      if (chip.evaluate().isNotEmpty) {
        await tester.ensureVisible(chip.first);
        await frames(tester, 2);
        await tester.tap(chip.first);
      } else {
        c.read(gameControllerProvider).selectUnit(farmer.id);
      }
      await frames(tester);
      expect(c.read(selectionProvider).unitId, farmer.id);
      expectFree(tester, c, farmer.position);
      await close(tester);
    });

    testWidgets('a selection from far away is brought into view ($label)', (tester) async {
      final c = await open(tester);
      final city = c.read(gameStateProvider).buildings.first;
      c.read(gameMapControllerProvider)!.jumpToPosition!(const Position(x: 2, y: 2));
      await frames(tester);
      c.read(gameControllerProvider).selectBuilding(city.id);
      await frames(tester);
      expectFree(tester, c, city.position);
      await close(tester);
    });

    Future<Unit> farmerAt(WidgetTester tester, ProviderContainer c) async {
      c.read(gameControllerProvider).selectBuilding(c.read(gameStateProvider).buildings.first.id);
      await frames(tester);
      c.read(gameControllerProvider).trainUnitGeneric(UnitType.farmer);
      await frames(tester);
      c.read(gameControllerProvider).clearSelection();
      await frames(tester);
      return c.read(gameStateProvider).units.firstWhere((u) => u.type == UnitType.farmer);
    }

    testWidgets('choosing where to send a unit: the view stays where the player took it ($label)', (tester) async {
      final c = await open(tester);
      final farmer = await farmerAt(tester, c);
      c.read(gameControllerProvider).selectUnit(farmer.id);
      await frames(tester);
      final send = find.byKey(const ValueKey('travel'));
      await tester.ensureVisible(send);
      await tester.tap(send);
      await frames(tester);
      final map = c.read(gameMapControllerProvider)!;
      map.panBy!(Offset(-size.width * 0.4, 0));
      await frames(tester);
      final before = map.screenOf!(farmer.position)!;
      await tester.tapAt(Offset(size.width * 0.5, size.height > size.width ? size.height * 0.4 : 100));
      await frames(tester);
      expect((map.screenOf!(farmer.position)! - before).distance, lessThan(2), reason: 'the destination was chosen there');
      await close(tester);
    });

    testWidgets('the map is not moved under a finger that rests on it ($label)', (tester) async {
      final c = await open(tester);
      final city = c.read(gameStateProvider).buildings.first;
      final map = c.read(gameMapControllerProvider)!;
      map.jumpToPosition!(const Position(x: 2, y: 2));
      await frames(tester);
      final away = map.screenOf!(city.position)!;
      c.read(gameControllerProvider).selectBuilding(city.id);
      await tester.pump(const Duration(milliseconds: 16));
      final finger = await tester.startGesture(size.height > size.width ? Offset(size.width * 0.75, size.height * 0.3) : const Offset(260, 90));
      await frames(tester, 5);
      expect((map.screenOf!(city.position)! - away).distance, lessThan(2), reason: 'still while the finger rests');
      await finger.cancel();
      await frames(tester);
      expectFree(tester, c, city.position);
      await close(tester);
    });

    testWidgets('a selection while the map still glides is brought into view ($label)', (tester) async {
      final c = await open(tester);
      final farmer = await farmerAt(tester, c);
      await tester.flingFrom(Offset(size.width * 0.5, size.height > size.width ? size.height * 0.4 : 100),
          Offset(size.width * 0.3, 0), 3000);
      await tester.pump(const Duration(milliseconds: 16));
      c.read(gameControllerProvider).selectUnit(farmer.id);
      await frames(tester, 30);
      expectFree(tester, c, farmer.position);
      await close(tester);
    });

    for (final (how, move) in <(String, Future<void> Function(WidgetTester, ProviderContainer))>[
      ('a drag', (tester, c) => tester.timedDragFrom(
          size.height > size.width ? Offset(size.width * 0.75, size.height * 0.4) : const Offset(260, 90),
          Offset(-size.width * 0.6, 0),
          const Duration(seconds: 3))), // (slow: no glide after it)
      ('the keys', (tester, c) async => c.read(gameMapControllerProvider)!.panBy!(Offset(-size.width * 0.6, 0))),
    ]) {
      testWidgets('$how right after a selection is not taken back ($label)', (tester) async {
        final c = await open(tester);
        final city = c.read(gameStateProvider).buildings.first;
        final map = c.read(gameMapControllerProvider)!;
        final from = map.screenOf!(city.position)!;
        c.read(gameControllerProvider).selectBuilding(city.id);
        await tester.pump(const Duration(milliseconds: 60));
        await move(tester, c);
        await tester.pump();
        final after = map.screenOf!(city.position)!;
        expect((after - from).distance, greaterThan(size.width * 0.3), reason: 'the player moved the map');
        await frames(tester);
        expect((map.screenOf!(city.position)! - after).distance, lessThan(2), reason: 'and it stays there');
        await close(tester);
      });
    }

    testWidgets('"Go to city" flies once, without a standstill on the way ($label)', (tester) async {
      final c = await open(tester);
      final city = c.read(gameStateProvider).buildings.first;
      final map = c.read(gameMapControllerProvider)!;
      map.jumpToPosition!(const Position(x: 2, y: 2));
      await frames(tester);
      c.read(gameControllerProvider).jumpToFirstCity();
      final steps = <double>[];
      var last = map.screenOf!(city.position)!;
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        final now = map.screenOf!(city.position)!;
        steps.add((now - last).distance);
        last = now;
      }
      final moving = steps.skipWhile((s) => s < 0.01).toList();
      final end = moving.lastIndexWhere((s) => s >= 0.01);
      expect(moving, isNotEmpty);
      // (the eased flight starts and ends with tiny steps; a standstill in its middle would be a second movement)
      expect(moving.sublist(3, end - 3).every((s) => s > 0.3), isTrue, reason: '$moving');
      expectFree(tester, c, city.position);
      await close(tester);
    });

    for (final (name, key) in const [('next unit', LogicalKeyboardKey.space), ('next need', LogicalKeyboardKey.keyN)]) {
      testWidgets('"$name" flies once, without a standstill on the way ($label)', (tester) async {
        final c = await open(tester);
        final farmer = await farmerAt(tester, c);
        final map = c.read(gameMapControllerProvider)!;
        map.jumpToPosition!(const Position(x: 2, y: 2));
        await frames(tester);
        final steps = <double>[];
        var last = map.screenOf!(farmer.position)!;
        await tester.sendKeyEvent(key);
        for (var i = 0; i < 60; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          final now = map.screenOf!(farmer.position)!;
          steps.add((now - last).distance);
          last = now;
        }
        final moving = steps.skipWhile((s) => s < 0.01).toList();
        final end = moving.lastIndexWhere((s) => s >= 0.01);
        expect(end, greaterThan(6), reason: '$moving');
        expect(moving.sublist(3, end - 3).every((s) => s > 0.3), isTrue, reason: '$moving');
        expect(c.read(selectionProvider).unitId, farmer.id);
        await frames(tester);
        // (on the small screen the sheet of a need is so tall that there is room for the tile only)
        expectFree(tester, c, farmer.position, figure: key != LogicalKeyboardKey.keyN);
        await close(tester);
      });
    }

    for (final (name, key) in const [('next unit', LogicalKeyboardKey.space), ('next need', LogicalKeyboardKey.keyN)]) {
      testWidgets('"$name" again with the same unit keeps it free and still ($label)', (tester) async {
        final c = await open(tester);
        final farmer = await farmerAt(tester, c);
        await tester.sendKeyEvent(key);
        await frames(tester);
        final map = c.read(gameMapControllerProvider)!;
        final place = map.screenOf!(farmer.position)!;
        for (var i = 0; i < 2; i++) {
          await tester.sendKeyEvent(key);
          for (var f = 0; f < 40; f++) {
            await tester.pump(const Duration(milliseconds: 16));
            expect((map.screenOf!(farmer.position)! - place).distance, lessThan(2), reason: 'it stands free: no move');
          }
        }
        expectFree(tester, c, farmer.position, figure: key != LogicalKeyboardKey.keyN);
        await close(tester);
      });
    }

    testWidgets('a move of the player is not taken back, a free figure does not move ($label)', (tester) async {
      final c = await open(tester);
      final city = c.read(gameStateProvider).buildings.first;
      c.read(gameControllerProvider).selectBuilding(city.id);
      await frames(tester);
      final map = c.read(gameMapControllerProvider)!;
      final before = map.screenOf!(city.position)!;
      await frames(tester);
      expect(map.screenOf!(city.position), before);
      map.panBy!(Offset(0, size.height));
      await frames(tester);
      expect(map.screenOf!(city.position)!.dy, greaterThan(size.height * 0.7));
      await close(tester);
    });

    testWidgets('a tap while the map moves only stops it ($label)', (tester) async {
      final c = await open(tester);
      final city = c.read(gameStateProvider).buildings.first;
      c.read(gameMapControllerProvider)!.jumpToPosition!(const Position(x: 2, y: 2));
      await frames(tester);
      final map = c.read(gameMapControllerProvider)!;
      final away = map.screenOf!(city.position)!;
      c.read(gameControllerProvider).selectBuilding(city.id);
      // Until the map is under way.
      for (var i = 0; i < 40 && (map.screenOf!(city.position)! - away).distance < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final mid = map.screenOf!(city.position)!;
      expect((mid - away).distance, greaterThan(20), reason: 'the map moves');
      // (a spot of the map: beside the panels, under the top bar)
      await tester.tapAt(size.height > size.width ? Offset(size.width * 0.75, size.height * 0.3) : const Offset(260, 90));
      await tester.pump(const Duration(milliseconds: 16));
      final stopped = map.screenOf!(city.position)!;
      await frames(tester, 3);
      expect(c.read(selectionProvider).buildingId, city.id, reason: 'the tap selected nothing else');
      expect((map.screenOf!(city.position)! - stopped).distance, lessThan(2), reason: 'it stays where the tap stopped it');
      await close(tester);
    });
  }
}
