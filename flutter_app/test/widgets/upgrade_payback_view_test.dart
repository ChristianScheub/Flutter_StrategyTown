// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/action_panel_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/building_info.dart';
import 'package:flutter_city_frontend/widgets/auto_upgrade_sheet.dart';
import 'package:flutter_city_frontend/widgets/unified_action_panel.dart';
import 'package:flutter_city_frontend/services/auto_upgrade/auto_upgrade_provider.dart';
import 'package:flutter_city_frontend/services/auto_upgrade/auto_upgrade_runner.dart';
import 'package:flutter_city_frontend/services/auto_upgrade/auto_upgrade_settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

Building producer(BuildingType type, int level) {
  const at = Position(x: 2, y: 2);
  Building b = switch (type) {
    BuildingType.farm => Farm.create(at, ownerID: 'player'),
    BuildingType.lumberCamp => LumberCamp.create(at, ownerID: 'player'),
    _ => Mine.create(at, ownerID: 'player'),
  };
  while (b.level < level) {
    b = b.upgrade();
  }
  return b.copyWith(id: 'b');
}

GameState stateWith(Building b) {
  final s = world(testMap(), const [], buildings: [b]);
  return s.updatePlayerResources('player',
      ResourcesCollection(resources: {for (final t in ResourceType.values) t: Resource(type: t, amount: 5000000)}));
}

Future<void> pumpInfo(WidgetTester tester, GameState s, Building b) => tester.pumpWidget(MaterialApp(
      home: Scaffold(backgroundColor: Colors.black, body: BuildingInfo(state: s, building: b)),
    ));

void main() {
  group('3D building info', () {
    testWidgets('farm level 6: real gain and "pays back in 6 rounds", good', (tester) async {
      final b = producer(BuildingType.farm, 6);
      await pumpInfo(tester, stateWith(b), b);
      expect(find.byKey(const ValueKey('upgradePayback')), findsOneWidget);
      expect(find.text('Upgrade: +22 food per round'), findsOneWidget);
      expect(find.text('pays back in 6 rounds · good'), findsOneWidget);
    });

    testWidgets('a mine says both resources; level 10 is "ok", a farm of level 20 "slow"', (tester) async {
      final m = producer(BuildingType.mine, 10);
      await pumpInfo(tester, stateWith(m), m);
      expect(find.textContaining('stone'), findsWidgets);
      expect(find.textContaining('iron per round'), findsOneWidget);
      expect(find.textContaining('· ok'), findsOneWidget);
      final f = producer(BuildingType.farm, 20);
      await pumpInfo(tester, stateWith(f), f);
      expect(find.textContaining('· slow'), findsOneWidget);
    });

    testWidgets('a narrow screen: the two chips of a mine go under the text', (tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final m = producer(BuildingType.mine, 12);
      await pumpInfo(tester, stateWith(m), m);
      final role = tester.getRect(find.text('Brings stone and iron every round'));
      expect(tester.getRect(find.byKey(const ValueKey('yield-stone'))).top, greaterThan(role.bottom - 1));
      expect(find.byKey(const ValueKey('yield-iron')), findsOneWidget);
      expect(find.textContaining('pays back in 20 rounds'), findsOneWidget);
    });

    testWidgets('lumber camp level 1', (tester) async {
      final l = producer(BuildingType.lumberCamp, 1);
      await pumpInfo(tester, stateWith(l), l);
      expect(find.text('Upgrade: +5 wood per round'), findsOneWidget);
      expect(find.text('pays back in 11 rounds · ok'), findsOneWidget);
    });

    testWidgets('barracks and others: no payback line', (tester) async {
      final k = Building.create(BuildingType.barracks, const Position(x: 2, y: 2), ownerID: 'player').copyWith(id: 'b');
      await pumpInfo(tester, stateWith(k), k);
      expect(find.byKey(const ValueKey('upgradePayback')), findsNothing);
      expect(find.textContaining('pays back'), findsNothing);
    });
  });

  test('the upgrade tile of the 3D panel says when it pays back; barracks keep their words', () {
    List<PanelAction> acts(Building b) {
      final s = stateWith(b);
      final sel = Selection(buildingId: b.id);
      final panel = ActionPanel3D(
        gameState: s,
        selection: ResolvedSelection(sel, s),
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
      return ActionPanel3D.actionsFor(s, ResolvedSelection(sel, s), panel);
    }

    expect(acts(producer(BuildingType.farm, 6)).firstWhere((a) => a.id == 'upgrade').label, 'Lv 7 · back in 6 rounds');
    expect(acts(producer(BuildingType.mine, 1)).firstWhere((a) => a.id == 'upgrade').label, 'Lv 2 · back in 8 rounds');
    final k = Building.create(BuildingType.barracks, const Position(x: 2, y: 2), ownerID: 'player').copyWith(id: 'b');
    expect(acts(k).firstWhere((a) => a.id == 'upgrade').label, startsWith('Lv 2: Training'));
  });

  testWidgets('2D panel: next production from the building itself, and the payback lines', (tester) async {
    final f = producer(BuildingType.farm, 10);
    final s = stateWith(f);
    void none() {}
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: ActionPanel(
            gameState: s,
            selection: ResolvedSelection(Selection(buildingId: f.id), s),
            onFoundCity: none,
            onBuildingSelect: (_) {},
            onUnitSelect: (_) {},
            onBuild: (_) {},
            onTrain: (_) {},
            onHarvest: none,
            onClearSelection: none,
            onBuildFarm: none,
            onBuildLumberCamp: none,
            onBuildMine: none,
            onBuildBarracks: none,
            onBuildDefensiveTower: none,
            onBuildWall: none,
            onUpgradeBuilding: none,
            onRepairWall: none,
            onBuildSpecial: (_) {},
            onStartResearch: (_) {},
            onLayMine: none,
            onBuildOnWater: (_, __) {},
            onExchange: (_, __, ___, ____) {},
            onJumpToFirstSettler: none,
          ),
        ),
      ),
    ));
    expect(find.textContaining('Next upgrade: +20% production (158 / turn)'), findsOneWidget);
    expect(find.text('Upgrade: +26 food per round'), findsOneWidget);
    expect(find.text('pays back in 16 rounds · ok'), findsOneWidget);
  });

  group('the auto-upgrade sheet', () {
    testWidgets('switches, limits and caps change the settings; targets are 44 px', (tester) async {
      final state = stateWith(producer(BuildingType.mine, 6));
      final runner = AutoUpgradeRunner(read: () => state, dispatch: (c) => executeCommand(state, c));
      tester.view.physicalSize = const Size(390, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [autoUpgradeProvider.overrideWith((ref) => runner)],
        child: const MaterialApp(home: Scaffold(body: AutoUpgradeSheet())),
      ));
      expect(runner.settings, AutoUpgradeSettings.off);
      await tester.tap(find.byKey(const ValueKey('autoUpgrade-mine')));
      await tester.pump();
      expect(runner.settings.types, {BuildingType.mine});
      await tester.tap(find.byKey(const ValueKey('autoUpgradePayback-45')));
      await tester.tap(find.byKey(const ValueKey('autoUpgradeCap-5')));
      await tester.pump();
      expect(runner.settings.maxPayback, 45);
      expect(runner.settings.perRound, 5);
      for (final n in AutoUpgradeSettings.paybackChoices) {
        expect(tester.getSize(find.byKey(ValueKey('autoUpgradePayback-$n'))).height, greaterThanOrEqualTo(44));
      }
      for (final n in AutoUpgradeSettings.perRoundChoices) {
        final size = tester.getSize(find.byKey(ValueKey('autoUpgradeCap-$n')));
        expect(size.height, greaterThanOrEqualTo(44));
        expect(size.width, greaterThanOrEqualTo(44));
      }
      expect(tester.getSize(find.byKey(const ValueKey('autoUpgrade-farm'))).height, greaterThanOrEqualTo(44));
      await tester.ensureVisible(find.byKey(const ValueKey('hudHelp')));
      await tester.tap(find.byKey(const ValueKey('hudHelp')));
      await tester.pumpAndSettle();
      expect(find.textContaining('quarter of every resource'), findsOneWidget);
    });
  });
}
