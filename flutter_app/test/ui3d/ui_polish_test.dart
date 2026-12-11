// ignore: deprecated_member_use
import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/action_panel_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/diplomacy_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/edge_fade.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_hud_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/tile_strip_3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

void main() {
  group('per round', () {
    test('food is income less what the units eat; wood from the camps; unchanged types left out', () {
      final s = world(testMap(tiles: [forest(6, 6, 30)]), [unitAt(UnitType.knight, 2, 2, id: 'k')], buildings: [
        Farm.create(const Position(x: 4, y: 4), ownerID: 'player'),
        LumberCamp.create(const Position(x: 6, y: 6), ownerID: 'player'),
      ]);
      final d = ResourceChipFormat.perRound(s, 'player');
      expect(d[ResourceType.food], UpkeepRules.foodIncome(s, 'player') - UpkeepRules.upkeepOf(s, 'player'));
      expect(d[ResourceType.wood], greaterThan(0));
      expect(d.containsKey(ResourceType.iron), isFalse);
    });
  });

  group('rank', () {
    test('a tie shares the better place', () {
      expect(ResourceChipFormat.rank(const [MapEntry('a', 100), MapEntry('me', 100)], 'me', short: true),
          '#1 · tied');
      expect(ResourceChipFormat.rank(const [MapEntry('a', 100), MapEntry('me', 100)], 'me'), '#1 of 2 · tied');
      expect(ResourceChipFormat.rank(const [MapEntry('a', 120), MapEntry('me', 100), MapEntry('b', 90)], 'me'),
          '#2 of 3');
      expect(ResourceChipFormat.rank(const [MapEntry('a', 1)], 'me'), isNull);
    });
  });

  group('keyboard shortcuts', () {
    testWidgets('only on a screen with a keyboard', (tester) async {
      String? label;
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      await tester.pumpWidget(MaterialApp(home: Builder(builder: (c) {
        label = HudStyle.withKey(c, 'Close', 'Esc');
        return const SizedBox();
      })));
      expect(label, 'Close (Esc)');
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await tester.pumpWidget(MaterialApp(home: Builder(builder: (c) {
        label = HudStyle.withKey(c, 'Close', 'Esc');
        return const Text('x');
      })));
      expect(label, 'Close');
      debugDefaultTargetPlatformOverride = null;
    });
  });

  group('grey build buttons', () {
    ActionPanel3D panel(GameState s) => ActionPanel3D(
          gameState: s,
          selection: ResolvedSelection(Selection.none, s),
          details: const SizedBox(),
          onFoundCity: () {},
          onHarvest: () {},
          onBuild: (_) {},
          onTrain: (_) {},
          onUpgrade: () {},
          onRepairWall: () {},
          onLayMine: () {},
          onClose: () {},
        );
    List<PanelAction> actions(GameState s, String id) =>
        ActionPanel3D.actionsFor(s, ResolvedSelection(Selection(unitId: id), s), panel(s));

    test('a lumberjack on grass learns it needs a forest; on a forest no hint', () {
      final s = world(testMap(tiles: [forest(6, 6, 30)]), [
        unitAt(UnitType.lumberjack, 2, 2, id: 'l'),
        unitAt(UnitType.lumberjack, 6, 6, id: 'f'),
      ]);
      expect(ActionPanel3D.buildHint(actions(s, 'l')), 'Lumber camps need a forest. Use Send to… to walk there and build.');
      expect(ActionPanel3D.buildHint(actions(s, 'f')), isNull);
    });

    test('a settler on a resource learns where a city can stand', () {
      final s = world(testMap(tiles: [food(3, 3, 20)]), [unitAt(UnitType.settler, 3, 3, id: 's')]);
      expect(ActionPanel3D.buildHint(actions(s, 's')), startsWith('Cities need free grassland without resources.'));
    });

    testWidgets('the hint stands next to the grey button', (tester) async {
      // A farmer in a forest: no farm there.
      final s = world(testMap(tiles: [forest(2, 2, 30)]), [unitAt(UnitType.farmer, 2, 2, id: 'fa')]);
      tester.view.physicalSize = const Size(900, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Align(
                  alignment: Alignment.bottomCenter,
                  child: ActionPanel3D(
                    gameState: s,
                    selection: ResolvedSelection(const Selection(unitId: 'fa'), s),
                    details: const SizedBox(),
                    onFoundCity: () {},
                    onHarvest: () {},
                    onBuild: (_) {},
                    onTrain: (_) {},
                    onUpgrade: () {},
                    onRepairWall: () {},
                    onLayMine: () {},
                    onClose: () {},
                  )))));
      expect(find.byKey(const ValueKey('buildHint')), findsOneWidget);
      expect(find.textContaining('Farms need free grassland.'), findsOneWidget);
    });
  });

  group('first city', () {
    test('the hint shows over the only city while there are no units, not after', () {
      final city = Building.create(BuildingType.cityCenter, const Position(x: 5, y: 5), ownerID: 'player');
      var s = world(testMap(), const [], buildings: [city]);
      s = s.copyWith(units: s.units.where((u) => u.ownerID != 'player').toList());
      expect(firstCityHint(s, ResolvedSelection(Selection(buildingId: city.id), s)), isNotNull);
      final withFarmer = s.copyWith(units: [...s.units, unitAt(UnitType.farmer, 5, 5, id: 'fa')]);
      expect(firstCityHint(withFarmer, ResolvedSelection(Selection(buildingId: city.id), withFarmer)), isNull);
    });
  });

  testWidgets('the diplomatic status is a pill without a frame', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Diplomacy3D.statusPill(DiplomaticStatus.peace))));
    final box = tester.widget<Container>(find.byKey(const ValueKey('status-peace')));
    expect((box.decoration as BoxDecoration).border, isNull);
    expect(find.text(DiplomaticStatus.peace.label), findsOneWidget);
  });

  testWidgets('a row with more to the right fades out with a chevron that scrolls on', (tester) async {
    tester.view.physicalSize = const Size(300, 200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late ScrollController ctl;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SizedBox(
                height: 60,
                child: EdgeFadeRow(builder: (c) {
                  ctl = c;
                  return ListView(
                      controller: c,
                      scrollDirection: Axis.horizontal,
                      children: [for (var i = 0; i < 10; i++) const SizedBox(width: 90, height: 50)]);
                })))));
    await tester.pump();
    expect(find.byKey(const ValueKey('edgeFadeMore')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('edgeFadeMore')));
    await tester.pumpAndSettle();
    expect(ctl.offset, greaterThan(0));
    // Tapping on to the end: it stays at the end (it used to jump back to
    // the start when the chevron went away).
    for (var i = 0; i < 10 && find.byKey(const ValueKey('edgeFadeMore')).evaluate().isNotEmpty; i++) {
      await tester.tap(find.byKey(const ValueKey('edgeFadeMore')));
      await tester.pumpAndSettle();
    }
    expect(ctl.offset, ctl.position.maxScrollExtent);
    expect(ctl.offset, greaterThan(0));
  });
}
