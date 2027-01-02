// A quick second tap on a tile of the panel must not do something else: a tile that did something stays where it is, and
// after the game has chosen something else the same spot takes no tap for a moment.
import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/semantics.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auto_harvest/test_world.dart';
import '../screenshots/shot_tools.dart' show loadFonts;

const at = Position(x: 13, y: 9);

Future<void> frames(WidgetTester tester, [int n = 10]) async {
  for (var i = 0; i < n; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await tester.pump(const Duration(milliseconds: 100));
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
      double text = 1,
      Size size = const Size(390, 844)}) async {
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
    tester.view.physicalSize = size;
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

  // What must not be held back --------------------------------------------

  testWidgets('"Next turn" tapped again and again ends a round each time, also with a unit selected', (tester) async {
    final c = await open(tester, units: [unitAt(UnitType.archer, at.x, at.y, id: 'u')], selectUnit: 'u');
    final next = tester.getCenter(find.textContaining('Round 3'));
    for (var i = 0; i < 3; i++) {
      final turn = c.read(gameStateProvider).turn;
      await tester.tapAt(next);
      await frames(tester, 3); // (quicker than a resting spot lets go)
      expect(c.read(gameStateProvider).turn, turn + 1, reason: 'tap ${i + 1}');
    }
    await done(tester);
  });

  testWidgets('a spot rests at most a second and a half, however fast the player taps on', (tester) async {
    final c = await open(tester, units: [unitAt(UnitType.settler, at.x, at.y, id: 'u')], selectUnit: 'u', buildings: []);
    final finger = tester.getRect(tile('city')).topLeft + const Offset(14, 14);
    await tester.tapAt(finger);
    final had = trained(c);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tapAt(finger);
    }
    expect(trained(c), had, reason: 'still resting after 1.2 s');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tapAt(finger);
    await frames(tester);
    expect(trained(c), had + 1);
    await done(tester);
  });

  testWidgets('a resting mouse does not keep the spot', (tester) async {
    final c = await open(tester, units: [unitAt(UnitType.settler, at.x, at.y, id: 'u')], selectUnit: 'u', buildings: []);
    final finger = tester.getRect(tile('city')).topLeft + const Offset(14, 14);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: finger);
    await mouse.down(finger);
    await mouse.up();
    final had = trained(c);
    await frames(tester, 8);
    await mouse.down(finger);
    await mouse.up();
    await frames(tester);
    expect(trained(c), had + 1);
    await mouse.removePointer();
    await done(tester);
  });

  testWidgets('a screen reader is never held back', (tester) async {
    final semantics = tester.ensureSemantics();
    final c = await open(tester, units: [unitAt(UnitType.settler, at.x, at.y, id: 'u')], selectUnit: 'u', buildings: []);
    await tester.tap(tile('city'));
    await tester.pump(const Duration(milliseconds: 50));
    final had = trained(c);
    final node = tester.getSemantics(tile('train:farmer'));
    node.owner!.performAction(node.id, SemanticsAction.tap);
    await frames(tester);
    expect(trained(c), had + 1);
    semantics.dispose();
    await done(tester);
  });

  testWidgets('"Add all": a second tap does not reach what lies behind the button', (tester) async {
    await open(tester,
        units: [unitAt(UnitType.archer, at.x, at.y, id: 'a'), unitAt(UnitType.knight, at.x + 1, at.y, id: 'b')],
        selectUnit: 'a');
    await tapQuickly(tester, find.byKey(const ValueKey('addAll')), times: 5);
    expect(find.byKey(const ValueKey('gatherTitle')), findsOneWidget);
    await done(tester);
  });

  testWidgets('chips over the row (360 x 640, text 2.0): a second tap does not select the new unit', (tester) async {
    final c = await open(tester,
        buildings: [city(), building(BuildingType.barracks)], selectBuilding: 'x', text: 2, size: const Size(360, 640));
    final unit = layout(tester).keys.map((k) => (k as ValueKey<String>).value).firstWhere((k) => k.startsWith('action:train:'));
    final rect = tester.getRect(find.byKey(ValueKey(unit)));
    for (var i = 0; i < 6; i++) {
      await tester.tapAt(Offset(rect.center.dx.clamp(20, 340), rect.top + 10));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await frames(tester);
    expect(c.read(selectionProvider).buildingId, 'x');
    await done(tester);
  });

  testWidgets('opened anew, the tiles are in their own order again', (tester) async {
    final c = await open(tester, buildings: [city(), building(BuildingType.farm, damage: 5)], selectBuilding: 'x');
    await tester.tap(tile('repair'));
    await frames(tester);
    expect(tile('repair'), findsOneWidget);
    c.read(gameControllerProvider).clearSelection();
    await frames(tester);
    c.read(gameControllerProvider).selectBuilding('x');
    await frames(tester);
    expect(tile('repair'), findsNothing);
    await done(tester);
  });

  testWidgets('a small phone with large text (360 x 640, 2.0): grey tiles do not make the row higher', (tester) async {
    await open(tester,
        units: [unitAt(UnitType.architect, at.x, at.y, id: 'u')], selectUnit: 'u', text: 2, size: const Size(360, 640));
    await scrollTo(tester, 'build:wall');
    final before = tester.getRect(row);
    await tester.tap(tile('build:wall'));
    await frames(tester);
    expect(tester.getRect(row).height, before.height);
    await done(tester);
  });

  testWidgets('a reason with no room is a mark that screen readers read as the whole reason', (tester) async {
    await open(tester,
        units: [unitAt(UnitType.architect, at.x, at.y, id: 'u')], selectUnit: 'u', text: 2, size: const Size(360, 640));
    await scrollTo(tester, 'build:wall');
    await tester.tap(tile('build:wall'));
    await frames(tester);
    final mark = find.descendant(of: row, matching: find.byIcon(Icons.block));
    expect(mark, findsWidgets);
    expect(tester.widget<Icon>(mark.first).semanticLabel, isNotEmpty);
    await done(tester);
  });

  testWidgets('a quick tap on the tile beside counts, also close to the edge', (tester) async {
    final c = await open(tester, buildings: [city(), building(BuildingType.barracks)], selectBuilding: 'x');
    final tiles = layout(tester).entries.where((e) => '${e.key}'.contains('train:')).map((e) => e.value).toList()
      ..sort((a, b) => a.left.compareTo(b.left));
    final had = trained(c);
    await tester.tapAt(Offset(tiles[0].right - 14, tiles[0].center.dy));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tapAt(Offset(tiles[1].left + 14, tiles[1].center.dy));
    await frames(tester);
    expect(trained(c), had + 2);
    await done(tester);
  });

  testWidgets('sideways: a second tap on "Attack" does not reach the map behind the card', (tester) async {
    final c = await open(tester,
        size: const Size(844, 390),
        units: [
          unitAt(UnitType.knight, at.x, at.y, id: 'u'),
          unitAt(UnitType.archer, at.x + 1, at.y, id: 'e', owner: 'ai_player'),
        ]);
    final state = c.read(gameStateProvider);
    c.read(gameStateProvider.notifier).updateState(state.copyWith(
        diplomacy: state.diplomacy.withRelation('player', 'ai_player', const Relation(DiplomaticStatus.war, since: 1))));
    c.read(gameControllerProvider).selectUnit('u');
    await frames(tester);
    await tester.tap(find.byKey(const ValueKey('verdictChip')));
    await frames(tester);
    final button = tester.getCenter(find.byKey(const ValueKey('attackButton')));
    for (var i = 0; i < 6; i++) {
      await tester.tapAt(button);
      await tester.pump(const Duration(milliseconds: 150));
    }
    await frames(tester);
    expect(c.read(selectionProvider).unitId, 'u');
    await done(tester);
  });

  /// A barracks drawn low on the map, where its panel opens over it; nothing is selected. The spot to tap it.
  Future<(ProviderContainer, Offset)> barracksLow(WidgetTester tester) async {
    final c = await open(tester);
    const spot = Offset(70, 600);
    await tester.tapAt(spot);
    await frames(tester);
    final under = c.read(selectionProvider).tile!;
    c.read(gameControllerProvider).clearSelection();
    final state = c.read(gameStateProvider);
    c.read(gameStateProvider.notifier).updateState(
        state.copyWith(buildings: [city(), building(BuildingType.barracks, pos: under)]));
    await frames(tester, 20);
    return (c, spot);
  }

  testWidgets('a double tap on a building low on the map trains nobody and keeps it selected', (tester) async {
    final (c, spot) = await barracksLow(tester);
    final had = trained(c);
    for (var i = 0; i < 3; i++) {
      await tester.tapAt(spot);
      await tester.pump(const Duration(milliseconds: 110));
    }
    await frames(tester);
    expect(c.read(selectionProvider).buildingId, 'x');
    expect(trained(c), had);
    await done(tester);
  });

  testWidgets('after a tap on the map the spot takes its tile again after 400 ms, however often tapped', (tester) async {
    final (c, spot) = await barracksLow(tester);
    final had = trained(c);
    await tester.tapAt(spot);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tapAt(spot);
    await tester.pump(const Duration(milliseconds: 200));
    expect(trained(c), had);
    await tester.tapAt(spot);
    await frames(tester);
    expect(trained(c), had + 1);
    await done(tester);
  });

  testWidgets('after a tap on the map a tap at another place counts at once', (tester) async {
    final (c, spot) = await barracksLow(tester);
    final had = trained(c);
    await tester.tapAt(spot);
    await tester.pump(const Duration(milliseconds: 100));
    final other = layout(tester).entries.where((e) => '${e.key}'.contains('train:')).map((e) => e.value).firstWhere(
        (r) => (r.center - spot).distance > 100 && r.left > 0 && r.right < 390);
    await tester.tapAt(other.center);
    await frames(tester);
    expect(trained(c), had + 1);
    await done(tester);
  });

  testWidgets('a double tap on several units of one kind does not reach the panel that opens', (tester) async {
    final c = await open(tester);
    // (the panel of the two opens with its close button here)
    const spot = Offset(365, 730);
    await tester.tapAt(spot);
    await frames(tester);
    final under = c.read(selectionProvider).tile!;
    c.read(gameControllerProvider).clearSelection();
    final state = c.read(gameStateProvider);
    c.read(gameStateProvider.notifier).updateState(state.copyWith(units: [
      ...state.units,
      unitAt(UnitType.archer, under.x, under.y, id: 'a'),
      unitAt(UnitType.archer, under.x, under.y, id: 'b'),
    ]));
    await frames(tester, 20);
    await tester.tapAt(spot);
    await tester.pump(const Duration(milliseconds: 150));
    expect(c.read(selectionProvider).unitId, isNotNull);
    await tester.tapAt(spot);
    await frames(tester);
    expect(c.read(selectionProvider).unitId, isNotNull, reason: 'the second tap did not close the panel');
    await done(tester);
  });

  testWidgets('"Found city" tapped near its edge: a finger that drifts beside it trains nobody', (tester) async {
    final c = await open(tester, units: [unitAt(UnitType.settler, at.x, at.y, id: 'u')], selectUnit: 'u', buildings: []);
    final button = tester.getRect(tile('city'));
    await tester.tapAt(Offset(button.right - 10, button.center.dy));
    await tester.pump(const Duration(milliseconds: 120));
    final had = trained(c);
    await tester.tapAt(Offset(button.right + 10, button.center.dy));
    await frames(tester);
    expect(trained(c), had);
    await done(tester);
  });
}
