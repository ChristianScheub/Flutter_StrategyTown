// The rally point on the real game screen: set by taps, and kept through the real saving and loading.
import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_save.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
import 'package:flutter_city_frontend/services/rally/rally_provider.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auto_harvest/test_world.dart';

const cityAt = Position(x: 10, y: 10);
const barracksAt = Position(x: 12, y: 10);
const goal = Position(x: 14, y: 12);

void main() {
  GameState start() {
    var s = world(testMap(size: 24), [], buildings: [
      Building.create(BuildingType.cityCenter, cityAt, ownerID: 'player'),
      Building.create(BuildingType.barracks, barracksAt, ownerID: 'player'),
    ]);
    s = s.updatePlayerResources(
        'player', ResourcesCollection(resources: {for (final t in ResourceType.values) t: Resource(type: t, amount: 100000)}));
    return s.copyWith(cameraPosition: barracksAt);
  }

  Future<void> frames(WidgetTester tester, [int n = 20]) async {
    for (var i = 0; i < n; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  for (final (label, size, scale) in const [('phone', Size(390, 800), 1.0), ('narrow, large text', Size(360, 740), 1.3)]) {
    testWidgets('set by taps, a trained unit sets off, and both survive saving and loading ($label)', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(gameStateProvider.notifier).loadGameState(start());
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(theme: AppTheme.lightTheme, home: const GameScreen()),
      ));
      await frames(tester);
      for (var i = 0; i < 3 && find.text('Understood').evaluate().isNotEmpty; i++) {
        await tester.tap(find.text('Understood').first);
        await frames(tester, 5);
      }
      final state = c.read(gameStateProvider);
      final barracks = state.getBuildingAt(barracksAt)!.id;
      c.read(gameControllerProvider).selectBuilding(barracks);
      await frames(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('rallySet')));
      await tester.tap(find.byKey(const ValueKey('rallySet')));
      await frames(tester, 5);
      expect(find.byKey(const ValueKey('rallyPickCard')), findsOneWidget);
      expect(tester.widget<FilledButton>(find.byKey(const ValueKey('rallySetHere'))).onPressed, isNull);

      final map = c.read(gameMapControllerProvider)!;
      map.flyToView!(goal, zoom: 1, lift: 120);
      await frames(tester, 5);
      await tester.tapAt(map.screenOf!(goal)!);
      await frames(tester, 5);
      expect(c.read(rallyPickProvider)?.at, goal);
      // A tile with a troop of the player takes the point as well.
      c.read(rallyPickProvider.notifier).state = RallyPick(barracks);
      final with2 = c.read(gameStateProvider);
      c.read(gameStateProvider.notifier).updateState(with2.copyWith(units: [
        ...with2.units,
        unitAt(UnitType.archer, goal.x, goal.y, id: 'one'),
        unitAt(UnitType.archer, goal.x, goal.y, id: 'two'),
      ]));
      await frames(tester, 8);
      await tester.tapAt(map.screenOf!(goal)!);
      await frames(tester, 5);
      expect(c.read(rallyPickProvider)?.at, goal);
      c.read(gameStateProvider.notifier).updateState(with2);
      await frames(tester, 5);
      await tester.tap(find.byKey(const ValueKey('rallySetHere')));
      await frames(tester, 5);
      expect(c.read(rallyProvider).pointOf(barracks), goal);
      // "Undo" takes the point away again; set once more.
      await tester.tap(find.text('Undo'));
      await frames(tester, 5);
      expect(c.read(rallyProvider).pointOf(barracks), isNull);
      c.read(rallyProvider).set(barracks, goal);
      await frames(tester, 5);
      // With a point the button opens what can be done with it.
      await tester.ensureVisible(find.byKey(const ValueKey('rallyOpen')));
      await tester.tap(find.byKey(const ValueKey('rallyOpen')));
      await frames(tester, 8);
      expect(find.byKey(const ValueKey('rallyMove')), findsOneWidget);
      expect(find.byKey(const ValueKey('rallyRemove')), findsOneWidget);
      Navigator.of(tester.element(find.byKey(const ValueKey('rallyMenu')))).pop();
      await frames(tester, 8);
      // The units to train and their price are in view on the card without scrolling.
      final price = find.descendant(of: find.byKey(const ValueKey('action:train:soldierTroop')), matching: find.byType(Text));
      expect(price, findsWidgets);
      // (the card scrolls only when it does not fit: here the whole tile is on it)
      final tile = tester.getRect(find.byKey(const ValueKey('action:train:soldierTroop')));
      final card = tester.getRect(find.ancestor(of: find.byKey(const ValueKey('rallyOpen')), matching: find.byType(Scrollable)).first);
      expect(tile.bottom, lessThanOrEqualTo(card.bottom + 0.5));
      expect(find.byKey(const ValueKey('action:train:soldierTroop')).hitTestable(), findsOneWidget);

      expect(c.read(gameControllerProvider).trainUnit(UnitType.soldierTroop, barracks), isTrue);
      await frames(tester);
      final unit = c.read(gameStateProvider).units.firstWhere((u) => u.type == UnitType.soldierTroop);
      final harvest = c.read(autoHarvestProvider);
      expect(harvest.onRally(unit.id), isTrue);
      // (a second one that has arrived: it waits, with no order)
      for (var i = 0; i < 10 && !harvest.isWaitingAtRally(unit.id); i++) {
        c.read(gameControllerProvider).endTurn();
        await frames(tester, 10);
      }
      expect(harvest.isWaitingAtRally(unit.id), isTrue);
      expect(tester.takeException(), isNull);

      // The real way of a save: the game screen saves, the list loads.
      await tester.runAsync(() => SaveGameService.saveGame(c.read(gameStateProvider), name: 'rally'));
      final key = (await tester.runAsync(SaveGameService.getSaveList))!.first['key'] as String;
      c.read(rallyProvider).clearAll();
      harvest.clearAll();
      final loaded = await tester.runAsync(() => SaveGameService.loadGame(key));
      c.read(gameStateProvider.notifier).loadGameState(loaded!);
      await frames(tester);
      expect(c.read(rallyProvider).pointOf(barracks), goal);
      expect(harvest.isWaitingAtRally(unit.id), isTrue);

      // With fog of war the save keeps the waiting units of a player who is not at the screen.
      c.read(gameStateProvider.notifier).setFogOfWar(true);
      c.read(gameStateProvider.notifier).updateState(c.read(gameStateProvider).copyWith(currentPlayerId: 'ai_player'));
      await frames(tester);
      expect((AutoHarvestSave.areaToSave['rally']!() as Map?)?['waiting'], contains(unit.id));

      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    });
  }
}
