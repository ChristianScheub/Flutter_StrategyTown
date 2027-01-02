@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auto_harvest/test_world.dart';
import 'shot_tools.dart';

const _enabled = bool.fromEnvironment('SCREENSHOTS');

/// Tiles that stay where they are after they have done something: before and after the tap, in German.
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
  setUpAll(loadFonts);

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
    tester.platformDispatcher.localesTestValue = [const Locale('de')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(shootable(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppTexts.delegates,
          supportedLocales: AppTexts.locales,
          theme: AppTheme.lightTheme,
          home: const GameScreen()),
    )));
    await frames(tester, 20);
    for (var i = 0; i < 3 && find.text('Verstanden').evaluate().isNotEmpty; i++) {
      await tester.tap(find.text('Verstanden').first);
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

  // Upright before and after the tap; sideways and on a small phone only after it.
  for (final (suffix, size, text) in const [
    ('', Size(390, 844), 1.0),
    ('-13', Size(390, 844), 1.3),
    ('-844', Size(844, 390), 1.0),
    ('-844-13', Size(844, 390), 1.3),
    ('-800', Size(800, 330), 1.0),
    ('-800-13', Size(800, 330), 1.3),
    ('-360-20', Size(360, 640), 2.0),
  ]) {
    final both = size.width == 390;
    Future<void> pair(WidgetTester tester, String name, String id) async {
      await scrollTo(tester, id);
      if (both) await shoot(tester, 'second-tap-$name$suffix-before', ratio: 2);
      await tester.tap(tile(id));
      await frames(tester);
      await shoot(tester, 'second-tap-$name$suffix-after', ratio: 2);
      await done(tester);
    }

    testWidgets('repair$suffix', (tester) async {
      await open(tester,
          buildings: [city(), building(BuildingType.barracks, damage: 5)], selectBuilding: 'x', text: text, size: size);
      await pair(tester, 'repair', 'repair');
    }, skip: !_enabled);
    testWidgets('airfield$suffix', (tester) async {
      await open(tester,
          buildings: [city(), building(BuildingType.airfield)],
          units: [for (var i = 0; i < 7; i++) unitAt(UnitType.fighter, at.x, at.y, id: 'f$i')],
          selectBuilding: 'x',
          text: text,
          size: size);
      if (row.evaluate().isEmpty) {
        await tester.tap(find.byKey(const ValueKey('panelFold')));
        await frames(tester);
      }
      await pair(tester, 'airfield', 'train:stealthFighter');
    }, skip: !_enabled);
    testWidgets('architect$suffix', (tester) async {
      await open(tester, units: [unitAt(UnitType.architect, at.x, at.y, id: 'u')], selectUnit: 'u', text: text, size: size);
      if (row.evaluate().isEmpty) {
        await tester.tap(find.byKey(const ValueKey('panelFold')));
        await frames(tester);
      }
      await pair(tester, 'architect', 'build:wall');
    }, skip: !_enabled);
    if (both) {
      testWidgets('harvest$suffix', (tester) async {
        await open(tester,
            units: [unitAt(UnitType.farmer, at.x, at.y, id: 'u')],
            tiles: [food(at.x, at.y, 5)],
            selectUnit: 'u',
            text: text,
            size: size);
        await pair(tester, 'harvest', 'harvest');
      }, skip: !_enabled);
    }
  }
}
