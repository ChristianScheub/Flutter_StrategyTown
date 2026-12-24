// The selection stands in one bar at the bottom of the game screen; the attack card, "Info" and the figures come only
// when asked for, and everything closes again. Upright (also 360 wide with large text) and sideways: no overflow, the
// bar of the game stays, nothing lies on something else.
import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auto_harvest/test_world.dart';

const soldierAt = Position(x: 11, y: 12);
const foeAt = Position(x: 12, y: 12);
const barracksAt = Position(x: 13, y: 9);

void main() {
  GameState start({int foes = 1}) => world(
    testMap(size: 24),
    [
      unitAt(UnitType.soldierTroop, soldierAt.x, soldierAt.y, id: 'a'),
      unitAt(UnitType.soldierTroop, foeAt.x, foeAt.y, owner: 'ai_player', id: 'foe'),
      if (foes > 1) unitAt(UnitType.soldierTroop, soldierAt.x, soldierAt.y + 1, owner: 'ai_player', id: 'foe2'),
    ],
    buildings: [
      Building.create(BuildingType.cityCenter, const Position(x: 10, y: 10), ownerID: 'player'),
      Building.create(BuildingType.barracks, barracksAt, ownerID: 'player').copyWith(id: 'barracks'),
    ],
    war: true,
  ).copyWith(cameraPosition: soldierAt);

  Future<void> frames(WidgetTester tester, [int n = 10]) async {
    for (var i = 0; i < n; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  const card = ValueKey('combatVerdict'), chip = ValueKey('verdictChip'), bar = ValueKey('selectionBar');

  for (final (label, size, scale) in const [
    ('upright 390x800', Size(390, 800), 1.0),
    ('narrow 360x740, large text', Size(360, 740), 1.3),
    ('sideways 800x330', Size(800, 330), 1.0),
    ('sideways 800x330, large text', Size(800, 330), 1.3),
  ]) {
    Future<ProviderContainer> open(WidgetTester tester, {int foes = 1}) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      SharedPreferences.setMockInitialValues({
        'setting_coach_slot': true,
        'setting_coach_rank': true,
        'setting_coach_victory': true,
        'setting_era_coach_seen': true,
      });
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(gameStateProvider.notifier).loadGameState(start(foes: foes));
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(theme: AppTheme.lightTheme, home: const GameScreen()),
        ),
      );
      await frames(tester, 20);
      for (var i = 0; i < 3 && find.text('Understood').evaluate().isNotEmpty; i++) {
        await tester.tap(find.text('Understood').first);
        await frames(tester, 5);
      }
      return c;
    }

    Future<void> done(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 12));
      debugDefaultTargetPlatformOverride = null;
    }

    Future<void> tap(WidgetTester tester, Key key) async {
      await tester.tap(find.byKey(key));
      await frames(tester, 6);
    }

    /// The bar stands over the bar of the game, and the card (if open) over the bar, below the resources.
    void expectStacked(WidgetTester tester) {
      expect(tester.takeException(), isNull);
      final own = tester.getRect(find.byKey(bar));
      expect(own.bottom, lessThanOrEqualTo(tester.getRect(find.byKey(const ValueKey('hudBar'))).top));
      expect(own.left, greaterThanOrEqualTo(0));
      expect(own.right, lessThanOrEqualTo(size.width));
      if (find.byKey(card).evaluate().isNotEmpty) {
        final shown = tester.getRect(find.byKey(card));
        expect(shown.bottom, lessThanOrEqualTo(own.top));
        expect(shown.top, greaterThanOrEqualTo(48));
      }
    }

    testWidgets('a fighter: one bar, the card on request, everything closes ($label)', (tester) async {
      final c = await open(tester);
      c.read(gameControllerProvider).selectUnit('a');
      await frames(tester);
      expect(find.byKey(card), findsNothing);
      expect(find.byKey(const ValueKey('attackButton')), findsNothing);
      expect(tester.getSize(find.byKey(chip)).height, greaterThanOrEqualTo(44));
      expectStacked(tester);

      await tap(tester, chip);
      await frames(tester, 10);
      expect(find.byKey(card), findsOneWidget);
      // Neither the unit nor its target lies under the card.
      final map = c.read(gameMapControllerProvider)!;
      for (final tile in [soldierAt, foeAt]) {
        expect(tester.getRect(find.byKey(card)).inflate(12).contains(map.screenOf!(tile)!), isFalse, reason: '$tile');
      }
      expect(tester.getSize(find.byKey(const ValueKey('attackButton'))).height, greaterThanOrEqualTo(44));
      expectStacked(tester);
      // The close button is in a corner of the card, not on "Attack".
      final close = tester.getRect(find.byKey(const ValueKey('verdictClose')));
      expect(close.overlaps(tester.getRect(find.byKey(const ValueKey('attackButton')))), isFalse);
      await tap(tester, const ValueKey('verdictClose'));
      expect(find.byKey(card), findsNothing);

      // Esc closes the card first, then the selection.
      await tap(tester, chip);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await frames(tester);
      expect(find.byKey(card), findsNothing);
      expect(c.read(resolvedSelectionProvider).selectedUnitId, 'a');

      await tap(tester, const ValueKey('info'));
      expect(find.byKey(const ValueKey('infoPanel')), findsOneWidget);
      expectStacked(tester);
      await tap(tester, const ValueKey('info'));
      expect(find.byKey(const ValueKey('infoPanel')), findsNothing);

      await tap(tester, const ValueKey('barClose'));
      expect(c.read(resolvedSelectionProvider).selectedUnitId, isNull);
      expect(find.byKey(bar), findsNothing);
      await done(tester);
    });

    testWidgets('a tap on the enemy opens its card, a second one does not attack; the button does ($label)', (
      tester,
    ) async {
      final c = await open(tester);
      c.read(gameControllerProvider).selectUnit('a');
      await frames(tester);
      final map = c.read(gameMapControllerProvider)!;
      map.flyToView!(foeAt, zoom: 1, lift: size.height * 0.1);
      await frames(tester, 5);
      await tester.tapAt(map.screenOf!(foeAt)!);
      await frames(tester, 8);
      expect(find.byKey(card), findsOneWidget);
      expect(c.read(resolvedSelectionProvider).selectedUnitId, 'a');
      expectStacked(tester);

      final before = GameState.unitById(c.read(gameStateProvider).units, 'foe')!.currentHealth;
      map.flyToView!(foeAt, zoom: 1, lift: size.height * 0.3);
      await frames(tester, 8);
      await tester.tapAt(map.screenOf!(foeAt)!);
      await frames(tester, 8);
      expect(GameState.unitById(c.read(gameStateProvider).units, 'foe')!.currentHealth, before);
      expect(find.byKey(card), findsOneWidget);
      await tap(tester, const ValueKey('attackButton'));
      expect(GameState.unitById(c.read(gameStateProvider).units, 'foe')!.currentHealth, lessThan(before));
      expect(find.byKey(const ValueKey('attackOutcome')), findsOneWidget);
      expect(find.textContaining('Attacked: Soldier Troop'), findsOneWidget);
      expectStacked(tester);
      // With the outcome line there, "Info" still fits.
      await tap(tester, const ValueKey('info'));
      expectStacked(tester);
      await done(tester);
    });

    testWidgets('under way with an upgrade to buy, the name and a whole tile still have room ($label)', (tester) async {
      final c = await open(tester);
      final s = c.read(gameStateProvider);
      c
          .read(gameStateProvider.notifier)
          .updateState(
            s.copyWith(
              units: [
                ...s.units,
                unitAt(UnitType.rider, 9, 13, id: 'r'),
                unitAt(UnitType.soldierTroop, 10, 14, owner: 'ai_player', id: 'foe3'),
              ],
              buildings: [
                ...s.buildings,
                Building.create(BuildingType.barracks, const Position(x: 9, y: 13), ownerID: 'player'),
              ],
              research: {
                ...s.research,
                'player': const PlayerResearch(completed: {'horseback_riding', 'cavalry_tactics'}),
              },
            ),
          );
      c.read(autoHarvestProvider).setTravel('r', const Position(x: 3, y: 3));
      c.read(gameControllerProvider).selectUnit('r');
      await frames(tester);
      await tester.pump(const Duration(seconds: 12));
      await frames(tester, 3);
      expect(find.byKey(const ValueKey('travel-stop')), findsOneWidget);
      expect(tester.getSize(find.byKey(const ValueKey('barName'))).width, greaterThan(60));
      // (very flat and on its barracks: the tiles wait for "Actions", see flat_tile_strip_test.dart)
      if (size.height <= 360) await tap(tester, const ValueKey('panelFold'));
      final tile = find.byKey(const ValueKey('action:upgradeUnit'));
      expect(tile.hitTestable(), findsOneWidget);
      expectStacked(tester);
      await done(tester);
    });

    testWidgets('a building: its tiles and its bar; folding leaves the bar ($label)', (tester) async {
      final c = await open(tester);
      c.read(gameControllerProvider).selectBuilding('barracks');
      await frames(tester);
      // (the first tile: the test font is twice as wide as the app's, so fewer fit beside each other here)
      final tile = find.byKey(const ValueKey('action:train:archer'));
      expect(tile.hitTestable(), findsOneWidget);
      // The whole tile is on the screen, over the bar of the game.
      expect(tester.getRect(tile).bottom, lessThanOrEqualTo(tester.getRect(find.byKey(const ValueKey('hudBar'))).top));
      expectStacked(tester);
      await tap(tester, const ValueKey('panelFold'));
      expect(tile, findsNothing);
      await tap(tester, const ValueKey('panelFold'));
      expect(tile, findsOneWidget);
      await done(tester);
    });

    testWidgets('two targets: the chip says so and the card chooses ($label)', (tester) async {
      final c = await open(tester, foes: 2);
      c.read(gameControllerProvider).selectUnit('a');
      await frames(tester);
      expect(find.descendant(of: find.byKey(chip), matching: find.text('2 targets')), findsOneWidget);
      await tap(tester, chip);
      expect(find.byKey(const ValueKey('targetMenu')), findsOneWidget);
      expectStacked(tester);
      await done(tester);
    });
  }
}
