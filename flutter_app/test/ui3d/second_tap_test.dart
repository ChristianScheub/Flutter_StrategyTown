// A quick second tap on a tile of the panel must not do something else: a tile that did something stays where it is, and
// after the game has chosen something else the same spot takes no tap for a moment.
import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auto_harvest/test_world.dart';
import '../screenshots/shot_tools.dart' show loadFonts;

const at = Position(x: 13, y: 9);

/// Drops the overflow of the "Self-repair" switch at twice the text size (it is there without this change, too).
void dropSwitchOverflow(WidgetTester tester) {
  final e = tester.takeException();
  if (e != null && !'$e'.contains('overflowed') && !'$e'.contains('Multiple exceptions')) throw e as Object;
}

Future<void> frames(WidgetTester tester, [int n = 10]) async {
  for (var i = 0; i < n; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await tester.pump(const Duration(milliseconds: 100));
    if (tester.platformDispatcher.textScaleFactor > 1.5) dropSwitchOverflow(tester);
  }
}

Building city() =>
    Building.create(BuildingType.cityCenter, const Position(x: 10, y: 10), ownerID: 'player').copyWith(id: 'city');

Building building(BuildingType type, {int damage = 0, Position pos = at, String id = 'x'}) {
  final b = Building.create(type, pos, ownerID: 'player').copyWith(id: id);
  return b.copyWith(currentHealth: b.maxHealth - damage);
}

void main() {
  setUpAll(loadFonts); // (the real widths of the words)

  Future<ProviderContainer> open(WidgetTester tester,
      {List<Building>? buildings,
      List<Unit> units = const [],
      List<Tile> tiles = const [],
      String? selectBuilding,
      String? selectUnit,
      double text = 1}) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    SharedPreferences.setMockInitialValues({
      'setting_coach_slot': true,
      'setting_coach_rank': true,
      'setting_coach_victory': true,
      'setting_era_coach_seen': true,
    });
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final state = world(testMap(size: 24, tiles: tiles), units, buildings: buildings ?? [city()]);
    final rich = {for (final r in ResourceType.values) r: 50000};
    c.read(gameStateProvider.notifier).loadGameState(state
        .updatePlayerResources('player', state.getPlayerResources('player').addMultiple(rich))
        .copyWith(cameraPosition: at, research: {
          'player': PlayerResearch(completed: {
            for (final t in TechTree.standard.technologies)
              if (!t.id.startsWith('agi')) t.id, // (that one would end the game)
          }),
        }));
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(theme: AppTheme.lightTheme, home: const GameScreen()),
    ));
    await frames(tester, 20);
    for (var i = 0; i < 3 && find.text('Understood').evaluate().isNotEmpty; i++) {
      await tester.tap(find.text('Understood').first);
      await frames(tester, 5);
    }
    if (selectBuilding != null) c.read(gameControllerProvider).selectBuilding(selectBuilding);
    if (selectUnit != null) c.read(gameControllerProvider).selectUnit(selectUnit);
    await frames(tester);
    return c;
  }

  Future<void> done(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 12));
    debugDefaultTargetPlatformOverride = null;
  }

  final row = find.byKey(const ValueKey('actionTiles'));
  Finder tile(String id) => find.byKey(ValueKey('action:$id'));

  Future<void> scrollTo(WidgetTester tester, String id) async {
    final scroll = find.descendant(of: row, matching: find.byType(Scrollable)).first;
    tester.state<ScrollableState>(scroll).position.jumpTo(0);
    await frames(tester, 2);
    await tester.scrollUntilVisible(tile(id), 60, scrollable: scroll);
    await frames(tester, 3);
    await Scrollable.ensureVisible(tester.element(tile(id)), alignment: 0.5);
    await frames(tester, 5);
  }

  /// Quick taps on one spot near the upper left of [on], as many as [times].
  Future<Offset> tapQuickly(WidgetTester tester, Finder on, {int times = 10}) async {
    final finger = tester.getRect(on).topLeft + const Offset(14, 14);
    for (var i = 0; i < times; i++) {
      await tester.tapAt(finger);
      await tester.pump(const Duration(milliseconds: 100));
      if (tester.platformDispatcher.textScaleFactor > 1.5) dropSwitchOverflow(tester);
    }
    await frames(tester);
    return finger;
  }

  int trained(ProviderContainer c) =>
      c.read(gameStateProvider).units.where((u) => u.ownerID == 'player').length;
  Building buildingOf(ProviderContainer c, String id) => c.read(gameStateProvider).buildings.firstWhere((b) => b.id == id);

  /// The tiles in view and where they are.
  Map<Key, Rect> layout(WidgetTester tester) => {
        for (final e in find
            .descendant(
                of: row,
                matching: find.byWidgetPredicate(
                    (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('action:')))
            .evaluate())
          e.widget.key!: tester.getRect(find.byKey(e.widget.key!)),
      };

  for (final text in [1.0, 2.0]) {
    testWidgets('a repaired building keeps its grey tile: no paid upgrade by a second tap (text $text)', (tester) async {
      final c = await open(tester,
          buildings: [city(), building(BuildingType.barracks, damage: 5)], selectBuilding: 'x', text: text);
      await scrollTo(tester, 'repair');
      final before = tester.getRect(tile('repair'));
      await tapQuickly(tester, tile('repair'));
      expect(buildingOf(c, 'x').currentHealth, buildingOf(c, 'x').maxHealth, reason: 'repaired');
      expect(buildingOf(c, 'x').level, 1, reason: 'no upgrade');
      expect(c.read(gameStateProvider).autoRepair, isNot(contains('x')));
      expect(tester.getRect(tile('repair')), before);
      await done(tester);
    });
  }

  testWidgets('a repaired farm: the second tap does not switch self-repair on', (tester) async {
    final c = await open(tester, buildings: [city(), building(BuildingType.farm, damage: 5)], selectBuilding: 'x');
    await tapQuickly(tester, tile('repair'));
    expect(c.read(gameStateProvider).autoRepair, isEmpty);
    await done(tester);
  });

  for (final text in [1.0, 2.0]) {
    testWidgets('a city upgraded until it needs people: the tiles keep their place (text $text)', (tester) async {
      final c = await open(tester, selectBuilding: 'city', text: text);
      await scrollTo(tester, 'upgrade');
      final before = layout(tester);
      await tester.tap(tile('upgrade'));
      await frames(tester);
      expect(buildingOf(c, 'city').level, 2);
      for (final e in before.entries) {
        expect(tester.getRect(find.byKey(e.key)).left, e.value.left, reason: '${e.key}');
        expect(tester.getRect(find.byKey(e.key)).width, e.value.width, reason: '${e.key}');
      }
      await done(tester);
    });
  }

  for (final text in [1.0, 1.3, 2.0]) {
    testWidgets('the airfield fills up: the tiles keep their place, and no other aircraft is bought (text $text)',
        (tester) async {
      final c = await open(tester,
          buildings: [city(), building(BuildingType.airfield)],
          units: [for (var i = 0; i < 6; i++) unitAt(UnitType.fighter, at.x, at.y, id: 'f$i')],
          selectBuilding: 'x',
          text: text);
      await tester.tap(find.byKey(const ValueKey('panelFold')));
      await frames(tester);
      await scrollTo(tester, 'train:stealthFighter');
      final before = layout(tester);
      final had = trained(c);
      await tapQuickly(tester, tile('train:stealthFighter'), times: 12);
      expect(trained(c) - had, 2, reason: 'the two free places');
      expect(find.descendant(of: row, matching: find.textContaining(RegExp('Airfield full|Full'))), findsWidgets);
      for (final e in before.entries) {
        expect(tester.getRect(find.byKey(e.key)).left, e.value.left, reason: '${e.key}');
        expect(tester.getRect(find.byKey(e.key)).width, e.value.width, reason: '${e.key}');
      }
      await done(tester);
    });
  }

  testWidgets('a harvested field keeps its tile: the farmer is not used up for a farm', (tester) async {
    final c = await open(tester,
        units: [unitAt(UnitType.farmer, at.x, at.y, id: 'u')], tiles: [food(at.x, at.y, 5)], selectUnit: 'u');
    await tapQuickly(tester, tile('harvest'));
    expect(c.read(gameStateProvider).units.map((u) => u.id), contains('u'));
    expect(c.read(gameStateProvider).buildings, hasLength(1));
    await done(tester);
  });

  for (final text in [1.0, 1.3, 2.0]) {
    testWidgets('an architect builds: the other build tiles stay where they are (text $text)', (tester) async {
      await open(tester, units: [unitAt(UnitType.architect, at.x, at.y, id: 'u')], selectUnit: 'u', text: text);
      await scrollTo(tester, 'build:wall');
      final before = layout(tester);
      await tester.tap(tile('build:wall'));
      await frames(tester);
      for (final e in before.entries) {
        expect(tester.getRect(find.byKey(e.key)).left, e.value.left, reason: '${e.key}');
        expect(tester.getRect(find.byKey(e.key)).width, e.value.width, reason: '${e.key}');
      }
      await done(tester);
    });
  }

  testWidgets('"Found city": the same spot trains nobody until the finger pauses', (tester) async {
    final c = await open(tester, units: [unitAt(UnitType.settler, at.x, at.y, id: 'u')], selectUnit: 'u', buildings: []);
    final had = trained(c);
    final finger = await tapQuickly(tester, tile('city'));
    expect(c.read(gameStateProvider).buildings, hasLength(1));
    expect(trained(c), had - 1, reason: 'the settler became the city, nobody was trained');
    // (the first tile of the new city lies under the finger)
    await tester.tapAt(finger);
    await frames(tester);
    expect(trained(c), had, reason: 'after a pause the tile takes the tap');
    await done(tester);
  });

  testWidgets('after "Found city" a tap elsewhere is not held back', (tester) async {
    final c = await open(tester, units: [unitAt(UnitType.settler, at.x, at.y, id: 'u')], selectUnit: 'u', buildings: []);
    await tester.tap(tile('city'));
    await tester.pump(const Duration(milliseconds: 50));
    final had = trained(c);
    await tester.tap(tile('train:farmer'));
    await frames(tester);
    expect(trained(c), had + 1);
    await done(tester);
  });

  testWidgets('a unit used up by a building: the same spot does nothing on what shows up under it', (tester) async {
    final c = await open(tester,
        units: [unitAt(UnitType.farmer, at.x, at.y, id: 'u')], tiles: [food(at.x, at.y, 5)], selectUnit: 'u');
    await tapQuickly(tester, tile('build:farm'));
    expect(c.read(selectionProvider), Selection.none);
    await done(tester);
  });
}
